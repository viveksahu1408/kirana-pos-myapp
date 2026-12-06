import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class BackupService {
  // 1. Android ke Official "Save As" Dialog se seedha Downloads/Files me Save Karna
  static Future<String?> createBackup() async {
    final dbFolder = await getDatabasesPath();
    final dbPath = join(dbFolder, 'ypmart_offline.db');
    final dbFile = File(dbPath);

    if (!await dbFile.exists()) {
      throw Exception('Abhi koi data nahi hai backup karne ke liye!');
    }

    final now = DateTime.now();
    final timestamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
    final fileName = 'YPMart_Backup_$timestamp.db';

    // Database file ke bytes padho
    final bytes = await dbFile.readAsBytes();

    // Android ka System Save Dialog kholo (Seedha Downloads folder khulega)
    String? outputFile = await FilePicker.platform.saveFile(
      dialogTitle: 'Backup File Kahan Save Karein?',
      fileName: fileName,
      bytes: bytes,
    );

    return outputFile;
  }

  // 2. Purani Backup File Se Data Wapas Restore Karna
  static Future<bool> restoreBackup() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.any,
    );

    if (result != null && result.files.single.path != null) {
      final selectedFile = File(result.files.single.path!);

      if (!selectedFile.path.endsWith('.db')) {
        throw Exception('Kripya sahi .db backup file hi chunein!');
      }

      final dbFolder = await getDatabasesPath();
      final dbPath = join(dbFolder, 'ypmart_offline.db');

      await selectedFile.copy(dbPath);
      return true;
    }
    return false;
  }
}