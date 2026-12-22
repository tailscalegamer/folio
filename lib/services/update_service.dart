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

  bool get hasUpdate =>
      latestBuild > installedBuild ||
      (latestBuild == installedBuild &&
          latestVersion.isNotEmpty &&
          latestVersion != installedVersion &&
          latestVersion != 'latest');
}

/// Checks GitHub Releases for newer Awraqio Android APKs using the
/// `version.json` manifest uploaded by CI alongside the split-per-ABI APKs.
class UpdateService {
  static const String _releaseApiUrl =
      'https://api.github.com/repos/tailscalegamer/folio/releases/tags/latest';
  static const String releasesPageUrl =
      'https://github.com/tailscalegamer/folio/releases/tag/latest';

  static Future<AppUpdateInfo?> checkForUpdates({http.Client? client}) async {
    final httpClient = client ?? http.Client();
    final versionInfo = await AndroidNativeService.getAppVersionInfo();
    final installedVersion =
        (versionInfo['versionName'] as String?) ?? '1.0.0';
    final installedBuild = (versionInfo['versionCode'] as int?) ?? 1;
    final abis = List<String>.from(
      (versionInfo['supportedAbis'] as List?) ?? const [],
    );

    try {
      final res = await httpClient.get(
        Uri.parse(_releaseApiUrl),
        headers: const {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final assets = (data['assets'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

      String latestVersion = (data['name'] as String?) ?? 'latest';
      int latestBuild = 0;
      final publishedAt = data['published_at'] as String?;

      // Read CI-generated version.json if present for exact build comparison.
      for (final asset in assets) {
        if (asset['name'] == 'version.json' &&
            asset['browser_download_url'] is String) {
          final vRes = await httpClient
              .get(Uri.parse(asset['browser_download_url'] as String))
              .timeout(const Duration(seconds: 8));
          if (vRes.statusCode == 200) {
            final vJson = jsonDecode(vRes.body) as Map<String, dynamic>;
            latestVersion =
                (vJson['versionName'] as String?) ?? latestVersion;
            latestBuild = (vJson['versionCode'] as int?) ?? latestBuild;
          }
          break;
        }
      }

      // Match best ABI APK (arm64-v8a first for modern phones).
      final preferArmV7 = abis.isNotEmpty &&
          !abis.contains('arm64-v8a') &&
          abis.contains('armeabi-v7a');
      final desiredName = preferArmV7
          ? 'app-armeabi-v7a-release.apk'
          : 'app-arm64-v8a-release.apk';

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

      final dlUrl = matchedAsset['browser_download_url'] as String?;
      final apkName = matchedAsset['name'] as String?;
      final sizeBytes = matchedAsset['size'] as int?;

      return AppUpdateInfo(
        installedVersion: installedVersion,
        installedBuild: installedBuild,
        latestVersion: latestVersion,
        latestBuild: latestBuild,
        releaseUrl: (data['html_url'] as String?) ?? releasesPageUrl,
        downloadUrl: dlUrl,
        apkFileName: apkName,
        publishedAt: publishedAt,
        sizeBytes: sizeBytes,
      );
    } catch (_) {
      return null;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
