import 'backup_file_stub.dart'
    if (dart.library.io) 'backup_file_io.dart' as impl;

class BackupFileService {
  static Future<String?> saveBackupJson(String json) => impl.saveBackupJson(json);

  static Future<String?> readBackupJson() => impl.readBackupJson();

  static Future<String?> backupFilePath() => impl.backupFilePath();
}
