import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../db/database_helper.dart';
import 'notification_service.dart';

class BackupResult {
  final bool success;
  final bool cancelled;
  final String message;

  const BackupResult({
    required this.success,
    this.cancelled = false,
    required this.message,
  });
}

class BackupService {
  static const _channel = MethodChannel('com.example.med_tracker/backup');
  static const _sqliteHeader = 'SQLite format 3\x00';

  /// Exports a consistent snapshot of `med_tracker.db` via Android's SAF save dialog.
  static Future<BackupResult> exportBackup() async {
    File? tempSnapshot;
    try {
      final dbHelper = DatabaseHelper.instance;
      // Ensure DB exists and flush any WAL/journal by closing cleanly before copying.
      await dbHelper.database;
      await dbHelper.closeDatabase();

      final dbPath = await dbHelper.getDatabaseFilePath();
      final dbFile = File(dbPath);
      if (!await dbFile.exists()) {
        return const BackupResult(
          success: false,
          message: 'No database found to back up.',
        );
      }

      final tempDir = await getTemporaryDirectory();
      final now = DateTime.now();
      final dateStamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final suggestedName = 'jcares_backup_$dateStamp.db';

      tempSnapshot = File('${tempDir.path}/export_snapshot.db');
      if (await tempSnapshot.exists()) {
        await tempSnapshot.delete();
      }
      await dbFile.copy(tempSnapshot.path);

      // Reopen DB immediately so normal app usage continues smoothly.
      await dbHelper.database;

      final saved = await _channel.invokeMethod<bool>('exportDatabase', {
        'sourcePath': tempSnapshot.path,
        'suggestedName': suggestedName,
      });

      if (saved == true) {
        return BackupResult(
          success: true,
          message: 'Backup saved ($suggestedName).',
        );
      }
      return const BackupResult(
        success: false,
        cancelled: true,
        message: 'Backup cancelled.',
      );
    } on PlatformException catch (e) {
      return BackupResult(
        success: false,
        message: 'Backup failed: ${e.message ?? e.code}',
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'Backup failed: $e',
      );
    } finally {
      try {
        if (tempSnapshot != null && await tempSnapshot.exists()) {
          await tempSnapshot.delete();
        }
      } catch (_) {}
    }
  }

  /// Imports a previously exported `.db` backup file, validates it, replaces the
  /// local database safely (with rollback on error), and reschedules all alarms.
  static Future<BackupResult> importBackup() async {
    File? tempImport;
    File? safetyBackup;
    try {
      final tempDir = await getTemporaryDirectory();
      tempImport = File('${tempDir.path}/import_candidate.db');
      if (await tempImport.exists()) {
        await tempImport.delete();
      }

      final picked = await _channel.invokeMethod<bool>('importDatabase', {
        'destPath': tempImport.path,
      });

      if (picked != true) {
        return const BackupResult(
          success: false,
          cancelled: true,
          message: 'Restore cancelled.',
        );
      }

      // 1. Validate SQLite file header
      if (!await _isValidSqliteFile(tempImport)) {
        return const BackupResult(
          success: false,
          message: 'Selected file is not a valid JCares backup (.db).',
        );
      }

      // 2. Validate that it contains JCares tables
      final isValidSchema = await _hasExpectedTables(tempImport.path);
      if (!isValidSchema) {
        return const BackupResult(
          success: false,
          message: 'This database file does not contain JCares records.',
        );
      }

      // 3. Close live DB and create a rollback copy
      final dbHelper = DatabaseHelper.instance;
      final dbPath = await dbHelper.getDatabaseFilePath();
      await dbHelper.closeDatabase();

      final liveFile = File(dbPath);
      safetyBackup = File('$dbPath.bak');
      if (await safetyBackup.exists()) {
        await safetyBackup.delete();
      }
      if (await liveFile.exists()) {
        await liveFile.copy(safetyBackup.path);
      }

      // 4. Replace database and remove any stale WAL/SHM/journal sidecar files
      try {
        for (final suffix in const ['-wal', '-shm', '-journal']) {
          final sidecar = File('$dbPath$suffix');
          if (await sidecar.exists()) {
            await sidecar.delete();
          }
        }
        await tempImport.copy(dbPath);

        // 5. Reopen DB (runs _onUpgrade automatically if backup is from an older version)
        await dbHelper.database;
      } catch (e) {
        // Rollback to previous DB if anything fails
        await dbHelper.closeDatabase();
        if (await safetyBackup.exists()) {
          await safetyBackup.copy(dbPath);
          await dbHelper.database;
        }
        return BackupResult(
          success: false,
          message: 'Restore failed and was rolled back: $e',
        );
      }

      // 6. Clean up safety backup and reschedule alarms
      if (await safetyBackup.exists()) {
        await safetyBackup.delete();
      }
      await NotificationService.rescheduleAll();

      return const BackupResult(
        success: true,
        message: 'Backup restored! All records and alarms have been updated.',
      );
    } on PlatformException catch (e) {
      return BackupResult(
        success: false,
        message: 'Restore failed: ${e.message ?? e.code}',
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'Restore failed: $e',
      );
    } finally {
      try {
        if (tempImport != null && await tempImport.exists()) {
          await tempImport.delete();
        }
      } catch (_) {}
    }
  }

  static Future<bool> _isValidSqliteFile(File file) async {
    if (!await file.exists()) return false;
    final length = await file.length();
    if (length < 100) return false;
    final raf = await file.open();
    try {
      final bytes = await raf.read(16);
      if (bytes.length < 16) return false;
      return String.fromCharCodes(bytes) == _sqliteHeader;
    } finally {
      await raf.close();
    }
  }

  static Future<bool> _hasExpectedTables(String path) async {
    Database? db;
    try {
      db = await openReadOnlyDatabase(path);
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('medications', 'logs')",
      );
      return tables.length >= 2;
    } catch (_) {
      return false;
    } finally {
      await db?.close();
    }
  }
}
