import 'dart:io';
import 'package:path_provider/path_provider.dart';

const _fileName = 'folio_backup.json';

Future<File?> _backupFile() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  } catch (_) {
    return null;
  }
}

Future<String?> saveBackupJson(String json) async {
  try {
    final file = await _backupFile();
    if (file == null) return null;
    await file.writeAsString(json, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<String?> readBackupJson() async {
  try {
    final file = await _backupFile();
    if (file == null || !await file.exists()) return null;
    return await file.readAsString();
  } catch (_) {
    return null;
  }
}

Future<String?> backupFilePath() async {
  final file = await _backupFile();
  return file?.path;
}
