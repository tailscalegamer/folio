import 'dart:convert';

import 'package:http/http.dart' as http;

import 'android_native_service.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.installedVersion,
    required this.installedBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.releaseUrl,
    this.downloadUrl,
    this.apkFileName,
    this.publishedAt,
    this.sizeBytes,
    this.signedWithReleaseKey = true,
  });

  final String installedVersion;
  final int installedBuild;
  final String latestVersion;
  final int latestBuild;
  final String releaseUrl;
  final String? downloadUrl;
  final String? apkFileName;
  final String? publishedAt;
  final int? sizeBytes;
  final bool signedWithReleaseKey;

  bool get hasUpdate {
    if (latestBuild > 0 && latestBuild > installedBuild) return true;
    return UpdateService.compareSemver(latestVersion, installedVersion) > 0;
  }
}

class UpdateCheckResult {
  const UpdateCheckResult({this.info, this.error});

  final AppUpdateInfo? info;
  final String? error;
}

/// Checks GitHub Releases for newer Awraqio Android APKs using the
/// `version.json` manifest uploaded by CI alongside the split-per-ABI APKs.
class UpdateService {
  static const String _releaseApiUrl =
      'https://api.github.com/repos/tailscalegamer/folio/releases/tags/latest';
  static const String _versionJsonUrl =
      'https://github.com/tailscalegamer/folio/releases/download/latest/version.json';
  static const String releasesPageUrl =
      'https://github.com/tailscalegamer/folio/releases/tag/latest';
  static const Map<String, String> _headers = {
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'Awraqio-Android-Updater',
  };

  /// Strips Flutter's split-per-ABI prefix (`1000 * abiVersion + buildNumber`)
  /// so `arm64-v8a` build `2009` compares accurately against CI `versionCode: 9`.
  static int normalizeBuildNumber(int rawVersionCode) {
    if (rawVersionCode >= 1000) {
      final remainder = rawVersionCode % 1000;
      if (remainder > 0) return remainder;
    }
    return rawVersionCode;
  }

  /// Compares dot-separated version strings like `1.0.10` vs `1.0.9`.
  static int compareSemver(String a, String b) {
    final cleanA = a.replaceFirst(RegExp(r'^[^0-9]*'), '');
    final cleanB = b.replaceFirst(RegExp(r'^[^0-9]*'), '');
    if (cleanA.isEmpty || cleanB.isEmpty) return 0;

    final partsA = cleanA.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final partsB = cleanB.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final maxLen = partsA.length > partsB.length ? partsA.length : partsB.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < partsA.length ? partsA[i] : 0;
      final vb = i < partsB.length ? partsB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static Future<UpdateCheckResult> checkForUpdates({
    http.Client? client,
    Map<String, dynamic>? overrideVersionInfo,
  }) async {
    final httpClient = client ?? http.Client();
    final versionInfo =
        overrideVersionInfo ?? await AndroidNativeService.getAppVersionInfo();
    final installedVersion =
        (versionInfo['versionName'] as String?) ?? '1.0.0';
    final rawBuild = (versionInfo['versionCode'] as int?) ?? 1;
    final installedBuild = normalizeBuildNumber(rawBuild);
    final abis = List<String>.from(
      (versionInfo['supportedAbis'] as List?) ?? const [],
    );

    final preferArmV7 = abis.isNotEmpty &&
        !abis.contains('arm64-v8a') &&
        abis.contains('armeabi-v7a');
    final desiredName = preferArmV7
        ? 'app-armeabi-v7a-release.apk'
        : 'app-arm64-v8a-release.apk';

    try {
      // 1. Try the GitHub Releases API (gives exact file sizes & URLs).
      final res = await httpClient
          .get(Uri.parse(_releaseApiUrl), headers: _headers)
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final assets = (data['assets'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

        String latestVersion = (data['name'] as String?) ?? 'latest';
        int latestBuild = 0;
        bool signedWithReleaseKey = true;
        final publishedAt = data['published_at'] as String?;

        // Read CI-generated version.json if present for exact build comparison.
        for (final asset in assets) {
          if (asset['name'] == 'version.json' &&
              asset['browser_download_url'] is String) {
            final vRes = await httpClient
                .get(
                  Uri.parse(asset['browser_download_url'] as String),
                  headers: const {'User-Agent': 'Awraqio-Android-Updater'},
                )
                .timeout(const Duration(seconds: 8));
            if (vRes.statusCode == 200) {
              final vJson = jsonDecode(vRes.body) as Map<String, dynamic>;
              latestVersion =
                  (vJson['versionName'] as String?) ?? latestVersion;
              latestBuild = normalizeBuildNumber(
                (vJson['versionCode'] as int?) ?? latestBuild,
              );
              signedWithReleaseKey =
                  (vJson['signedWithReleaseKey'] as bool?) ?? true;
            }
            break;
          }
        }

        Map<String, dynamic>? matchedAsset;
        for (final asset in assets) {
          if (asset['name'] == desiredName) {
            matchedAsset = asset;
            break;
          }
        }
        matchedAsset ??= assets.firstWhere(
          (a) => (a['name'] as String? ?? '').endsWith('.apk'),
          orElse: () => <String, dynamic>{},
        );

        return UpdateCheckResult(
          info: AppUpdateInfo(
            installedVersion: installedVersion,
            installedBuild: installedBuild,
            latestVersion: latestVersion,
            latestBuild: latestBuild,
            releaseUrl: (data['html_url'] as String?) ?? releasesPageUrl,
            downloadUrl: matchedAsset['browser_download_url'] as String?,
            apkFileName: matchedAsset['name'] as String?,
            publishedAt: publishedAt,
            sizeBytes: matchedAsset['size'] as int?,
            signedWithReleaseKey: signedWithReleaseKey,
          ),
        );
      }

      // 2. Fallback: fetch version.json directly (avoids GitHub API rate limits).
      final directRes = await httpClient
          .get(
            Uri.parse(_versionJsonUrl),
            headers: const {'User-Agent': 'Awraqio-Android-Updater'},
          )
          .timeout(const Duration(seconds: 10));
      if (directRes.statusCode == 200) {
        final vJson = jsonDecode(directRes.body) as Map<String, dynamic>;
        final latestVersion = (vJson['versionName'] as String?) ?? 'latest';
        final latestBuild = normalizeBuildNumber(
          (vJson['versionCode'] as int?) ?? 0,
        );
        final signed = (vJson['signedWithReleaseKey'] as bool?) ?? true;
        return UpdateCheckResult(
          info: AppUpdateInfo(
            installedVersion: installedVersion,
            installedBuild: installedBuild,
            latestVersion: latestVersion,
            latestBuild: latestBuild,
            releaseUrl: releasesPageUrl,
            downloadUrl:
                'https://github.com/tailscalegamer/folio/releases/download/latest/$desiredName',
            apkFileName: desiredName,
            signedWithReleaseKey: signed,
          ),
        );
      }

      return UpdateCheckResult(
        error: 'Update check failed (HTTP ${res.statusCode}).',
      );
    } catch (e) {
      return UpdateCheckResult(
        error: 'Could not check updates: $e',
      );
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
