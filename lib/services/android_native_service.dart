import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Thin bridge to native Android helpers (SAF folder read, app version, APK install)
/// via a single lightweight MethodChannel — keeps APK bloat near zero.
class AndroidNativeService {
  static const _channel = MethodChannel('com.awraqio.app/native');

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static Future<Map<String, dynamic>> getAppVersionInfo() async {
    if (!isAndroid) {
      return const {
        'versionName': '1.0.0',
        'versionCode': 1,
        'supportedAbis': <String>[],
      };
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getAppVersionInfo');
      return result ?? const {};
    } catch (_) {
      return const {};
    }
  }

  /// Grants persistable read permission for a picked SAF tree URI on Android.
  static Future<bool> persistTreePermission(String treeUri) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'persistTreePermission',
            {'uri': treeUri},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Reads `.md` files recursively from a persisted Android SAF folder URI.
  /// Returns a list of `{name, content}` maps.
  static Future<List<Map<String, String>>> readMarkdownFilesFromTree(
    String treeUri,
  ) async {
    if (!isAndroid) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'readMarkdownFilesFromTree',
        {'uri': treeUri},
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (entry) => {
              'name': (entry['name'] ?? '').toString(),
              'content': (entry['content'] ?? '').toString(),
            },
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Downloads an APK from [url] into app cache and launches Android's package installer.
  /// Returns `null` on success, or an error message string.
  static Future<String?> downloadAndInstallApk({
    required String url,
    required String fileName,
  }) async {
    if (!isAndroid) {
      return 'In-app APK installation is available on Android only.';
    }
    try {
      final result = await _channel.invokeMethod<String>(
        'downloadAndInstallApk',
        {'url': url, 'fileName': fileName},
      );
      return result;
    } on PlatformException catch (e) {
      return e.message ?? 'Could not download or launch installer.';
    } catch (e) {
      return 'Update failed: $e';
    }
  }

  /// Checks whether the app currently has permission to install unknown APKs.
  static Future<bool> canInstallPackages() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
    } catch (_) {
      return false;
    }
  }
}
