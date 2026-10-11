import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:project_notes/core/database/app_database.dart';
import 'package:project_notes/core/database/database_migrations.dart';
import 'package:project_notes/core/database/tables.dart';
import 'package:project_notes/core/errors/app_exception.dart';
import 'package:project_notes/core/storage/attachment_storage.dart';
import 'package:project_notes/features/backup/backup_service.dart';
import 'package:project_notes/features/notes/models/note_model.dart';
import 'package:project_notes/features/notes/repositories/notes_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('BackupService Tests', () {
    late Database sourceDb;
    late AppDatabase appDb;
    late NotesRepository notesRepo;
    late BackupService backupService;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('backup_test_');

      sourceDb = await openDatabase(
        inMemoryDatabasePath,
        version: Tables.currentVersion,
        onConfigure: (db) async =>
            await db.execute('PRAGMA foreign_keys = ON;'),
        onCreate: DatabaseMigrations.onCreate,
      );
      appDb = AppDatabase.forTest(sourceDb);
      notesRepo = NotesRepository(dbManager: appDb);
      backupService = BackupService(
        dbManager: appDb,
        attachmentStorage: AttachmentStorage.instance,
      );

      // Seed test notes
      final now = DateTime.now();
      await notesRepo.createNote(
        NoteModel(
          id: 'note-backup-1',
          title: 'Quarterly Planning',
          content: 'Target metrics and milestones for Q4 release.',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await notesRepo.createNote(
        NoteModel(
          id: 'note-backup-2',
          title: 'Zero Knowledge Security Architecture',
          content:
              'PBKDF2 key derivation and AES-256 authenticated encryption.',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    tearDown(() async {
      await sourceDb.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'Creates unencrypted backup and restores to target database',
      () async {
        final zipPath = '${tempDir.path}/plain_backup.zip';
        final backupFile = await backupService.createBackup(
          customOutputPath: zipPath,
        );

        expect(await backupFile.exists(), isTrue);
        expect(await backupService.isBackupEncrypted(zipPath), isFalse);

        // Create target DB to restore into
        final targetDb = await openDatabase(
          inMemoryDatabasePath,
          version: Tables.currentVersion,
          onConfigure: (db) async =>
              await db.execute('PRAGMA foreign_keys = ON;'),
          onCreate: DatabaseMigrations.onCreate,
        );
        final targetAppDb = AppDatabase.forTest(targetDb);
        final targetBackupService = BackupService(dbManager: targetAppDb);

        final report = await targetBackupService.restoreBackup(zipPath);
        expect(report['notes'], equals(2));

        final targetNotesRepo = NotesRepository(dbManager: targetAppDb);
        final restoredNotes = await targetNotesRepo.getNotes();
        expect(restoredNotes.length, equals(2));
        expect(restoredNotes.any((n) => n.id == 'note-backup-1'), isTrue);

        await targetDb.close();
      },
    );

    test(
      'Creates AES-256 encrypted backup and enforces passphrase protection',
      () async {
        final zipPath = '${tempDir.path}/encrypted_backup.zip';
        const masterPass = 'SuperSecurePassphrase2026!';

        final backupFile = await backupService.createBackup(
          customOutputPath: zipPath,
          passphrase: masterPass,
        );

        expect(await backupFile.exists(), isTrue);
        expect(await backupService.isBackupEncrypted(zipPath), isTrue);

        // Target DB
        final targetDb = await openDatabase(
          inMemoryDatabasePath,
          version: Tables.currentVersion,
          onConfigure: (db) async =>
              await db.execute('PRAGMA foreign_keys = ON;'),
          onCreate: DatabaseMigrations.onCreate,
        );
        final targetAppDb = AppDatabase.forTest(targetDb);
        final targetBackupService = BackupService(dbManager: targetAppDb);

        // Attempt restore with no passphrase -> should throw BackupException
        expect(
          () => targetBackupService.restoreBackup(zipPath),
          throwsA(isA<BackupException>()),
        );

        // Attempt restore with incorrect passphrase -> should throw BackupException
        expect(
          () => targetBackupService.restoreBackup(
            zipPath,
            passphrase: 'WrongPassword123!',
          ),
          throwsA(isA<BackupException>()),
        );

        // Restore with correct passphrase -> should succeed
        final report = await targetBackupService.restoreBackup(
          zipPath,
          passphrase: masterPass,
        );
        expect(report['notes'], equals(2));

        final targetNotesRepo = NotesRepository(dbManager: targetAppDb);
        final restoredNotes = await targetNotesRepo.getNotes();
        expect(restoredNotes.length, equals(2));
        expect(
          restoredNotes.any((n) => n.title.contains('Quarterly Planning')),
          isTrue,
        );

        await targetDb.close();
      },
    );

    test(
      'Rejects malicious archive with path traversal entry (Zip Slip)',
      () async {
        final maliciousArchive = Archive();
        final manifestContent = jsonEncode({
          'format_version': 1,
          'app_version': '1.0.0',
          'created_at': DateTime.now().toIso8601String(),
          'checksum_sha256': 'dummy',
          'is_encrypted': false,
        });
        maliciousArchive.addFile(
          ArchiveFile(
            'manifest.json',
            manifestContent.length,
            utf8.encode(manifestContent),
          ),
        );
        maliciousArchive.addFile(
          ArchiveFile(
            'attachments/../../../../evil.sh',
            10,
            utf8.encode('echo evil'),
          ),
        );
        final encodedZip = ZipEncoder().encode(maliciousArchive);

        final maliciousZipPath = '${tempDir.path}/malicious_zipslip.zip';
        await File(maliciousZipPath).writeAsBytes(encodedZip!);

        final targetDb = await openDatabase(
          inMemoryDatabasePath,
          version: Tables.currentVersion,
          onConfigure: (db) async =>
              await db.execute('PRAGMA foreign_keys = ON;'),
          onCreate: DatabaseMigrations.onCreate,
        );
        final targetAppDb = AppDatabase.forTest(targetDb);
        final targetBackupService = BackupService(dbManager: targetAppDb);

        expect(
          () => targetBackupService.restoreBackup(maliciousZipPath),
          throwsA(isA<BackupException>()),
        );

        await targetDb.close();
      },
    );
  });
}
