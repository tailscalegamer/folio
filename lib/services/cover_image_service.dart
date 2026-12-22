import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

/// Picks a book cover image from the device gallery or camera and returns it
/// as a compact base64 data URI so it works completely offline across Android,
/// iOS, and Web — and is automatically preserved inside reusable JSON backups.
class CoverImageService {
  static final ImagePicker _picker = ImagePicker();

  static bool get supportsCamera => !kIsWeb;

  static Future<String?> pickFromGallery() => _pick(ImageSource.gallery);

  static Future<String?> pickFromCamera() => _pick(ImageSource.camera);

  static Future<String?> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 480,
        maxHeight: 720,
        imageQuality: 78,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final mime = _detectMime(file.name, file.mimeType);
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (_) {
      return null;
    }
  }

  static String _detectMime(String name, String? explicitMime) {
    if (explicitMime != null && explicitMime.startsWith('image/')) {
      return explicitMime;
    }
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
