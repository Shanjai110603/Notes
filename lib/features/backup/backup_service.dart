import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../../app/configuration/app_config.dart';
import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';
import '../../core/errors/app_exception.dart';
import '../../core/security/encryption_service.dart';
import '../../core/storage/attachment_storage.dart';

/// Service managing full-library backups and verified restorations with attachment preservation.
class BackupService {
  final AppDatabase _dbManager;
  final AttachmentStorage _attachmentStorage;

  BackupService({AppDatabase? dbManager, AttachmentStorage? attachmentStorage})
    : _dbManager = dbManager ?? AppDatabase.instance,
      _attachmentStorage = attachmentStorage ?? AttachmentStorage.instance;

  /// Creates a complete library backup ZIP file at the target output path.
  /// Includes structured JSON database records, SHA-256 integrity hash, optional AES-256 encryption, and attachment media files.
  Future<File> createBackup({
    String? customOutputPath,
    String? passphrase,
  }) async {
    final db = await _dbManager.database;

    // 1. Collect all database entities
    final foldersRaw = await db.query(Tables.folders);
    final notesRaw = await db.query(Tables.notes);
    final tagsRaw = await db.query(Tables.tags);
    final noteTagsRaw = await db.query(Tables.noteTags);
    final checklistsRaw = await db.query(Tables.checklistItems);
    final attachmentsRaw = await db.query(Tables.attachments);
    final linksRaw = await db.query(Tables.noteLinks);
    final remindersRaw = await db.query(Tables.reminders);

    final exportData = {
      'folders': foldersRaw,
      'notes': notesRaw,
      'tags': tagsRaw,
      'note_tags': noteTagsRaw,
      'checklist_items': checklistsRaw,
      'attachments': attachmentsRaw,
      'note_links': linksRaw,
      'reminders': remindersRaw,
    };

    final jsonString = jsonEncode(exportData);
    final bool isEncrypted = passphrase != null && passphrase.trim().isNotEmpty;
    final String exportContent;
    String? salt;
    String? iv;

    if (isEncrypted) {
      salt = EncryptionService.generateSalt();
      iv = EncryptionService.generateIv();
      final keyBytes = EncryptionService.deriveKey(passphrase.trim(), salt);
      exportContent = EncryptionService.encrypt(
        plainText: jsonString,
        keyBytes: keyBytes,
        ivBase64: iv,
      );
    } else {
      exportContent = jsonString;
    }

    final jsonBytes = utf8.encode(exportContent);
    final checksum = sha256.convert(jsonBytes).toString();

    final manifest = {
      'format_version': 1,
      'app_version': AppConfig.appVersion,
      'created_at': DateTime.now().toIso8601String(),
      'checksum_sha256': checksum,
      'is_encrypted': isEncrypted,
      if (isEncrypted) ...{'salt': salt, 'iv': iv},
      'counts': {
        'notes': notesRaw.length,
        'folders': foldersRaw.length,
        'tags': tagsRaw.length,
        'attachments': attachmentsRaw.length,
      },
    };

    final manifestBytes = utf8.encode(jsonEncode(manifest));

    // 2. Build ZIP archive
    final archive = Archive();
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );
    archive.addFile(
      ArchiveFile('database_export.json', jsonBytes.length, jsonBytes),
    );

    // 3. Add physical attachment files
    for (final attRow in attachmentsRaw) {
      final relativePath = attRow['file_path'] as String;
      final file = await _attachmentStorage.getFile(relativePath);
      if (await file.exists()) {
        final fileBytes = await file.readAsBytes();
        archive.addFile(
          ArchiveFile('attachments/$relativePath', fileBytes.length, fileBytes),
        );
      }
    }

    // 4. Encode and save ZIP
    final zipEncoder = ZipEncoder();
    final zipData = zipEncoder.encode(archive) ?? <int>[];

    final targetPath = customOutputPath ?? await _getDefaultBackupPath();
    final backupFile = File(targetPath);
    await backupFile.parent.create(recursive: true);
    await backupFile.writeAsBytes(zipData);

    return backupFile;
  }

  /// Checks whether a backup archive is protected with a passphrase.
  Future<bool> isBackupEncrypted(String zipPath) async {
    final zipFile = File(zipPath);
    if (!await zipFile.exists()) return false;
    try {
      final zipBytes = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(zipBytes);
      final manifestFile = archive.findFile('manifest.json');
      if (manifestFile == null) return false;
      final manifestContent = utf8.decode(manifestFile.content as List<int>);
      final manifest = jsonDecode(manifestContent) as Map<String, dynamic>;
      return (manifest['is_encrypted'] as bool?) ?? false;
    } catch (_) {
      return false;
    }
  }

  static const int maxArchiveSizeBytes = 500 * 1024 * 1024; // 500 MB
  static const int maxArchiveEntries = 10000;

  void _validateArchiveEntryName(String name) {
    if (name.contains('..') ||
        name.startsWith('/') ||
        name.startsWith('\\') ||
        p.isAbsolute(name)) {
      throw BackupException(
        'Malicious archive entry rejected (path traversal prohibited): $name',
      );
    }
  }

  void _validateTableRecord(String tableName, Map<dynamic, dynamic> row) {
    if (row['id'] is! String || (row['id'] as String).isEmpty) {
      throw BackupException(
        'Invalid $tableName record: id must be a non-empty string',
      );
    }
    if (tableName == Tables.attachments) {
      final filePath = row['file_path'];
      if (filePath is! String ||
          filePath.contains('..') ||
          filePath.startsWith('/') ||
          filePath.startsWith('\\') ||
          p.isAbsolute(filePath)) {
        throw const BackupException(
          'Malicious attachment record: file_path contains path traversal or absolute path.',
        );
      }
      if (row['filename'] is! String ||
          row['mime_type'] is! String ||
          row['file_size'] is! int ||
          row['created_at'] is! int) {
        throw const BackupException('Invalid attachment record format.');
      }
    } else if (tableName == Tables.notes) {
      if (row['title'] is! String ||
          row['content'] is! String ||
          row['created_at'] is! int ||
          row['updated_at'] is! int) {
        throw const BackupException('Invalid note record format.');
      }
    }
  }

  /// Restores a library from a backup ZIP file after verifying SHA-256 integrity and optional decryption.
  Future<Map<String, int>> restoreBackup(
    String zipPath, {
    String? passphrase,
  }) async {
    final zipFile = File(zipPath);
    if (!await zipFile.exists()) {
      throw BackupException('Backup file not found at: $zipPath');
    }

    final fileLength = await zipFile.length();
    if (fileLength > maxArchiveSizeBytes) {
      throw const BackupException(
        'Backup archive exceeds maximum allowable size (500 MB).',
      );
    }

    final zipBytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(zipBytes);

    if (archive.files.length > maxArchiveEntries) {
      throw const BackupException(
        'Backup archive contains too many entries (exceeds 10,000 files).',
      );
    }

    // Validate all file entry names to prevent Zip Slip attacks
    for (final file in archive.files) {
      _validateArchiveEntryName(file.name);
    }

    // Locate manifest and data file
    final manifestFile = archive.findFile('manifest.json');
    final dataFile = archive.findFile('database_export.json');

    if (manifestFile == null || dataFile == null) {
      throw const BackupException(
        'Invalid backup archive: Missing manifest or database export file.',
      );
    }

    // Verify integrity checksum
    final manifestContent = utf8.decode(manifestFile.content as List<int>);
    final manifest = jsonDecode(manifestContent) as Map<String, dynamic>;
    final expectedChecksum = manifest['checksum_sha256'] as String;

    final dataBytes = dataFile.content as List<int>;
    final actualChecksum = sha256.convert(dataBytes).toString();

    if (actualChecksum != expectedChecksum) {
      throw const BackupException(
        'Integrity verification failed: Backup data checksum mismatch.',
      );
    }

    final isEncrypted = (manifest['is_encrypted'] as bool?) ?? false;
    final String decodedJsonString;

    if (isEncrypted) {
      if (passphrase == null || passphrase.trim().isEmpty) {
        throw const BackupException(
          'This backup is encrypted with a passphrase. Please provide the passphrase to restore.',
        );
      }
      final salt = manifest['salt'] as String?;
      final iv = manifest['iv'] as String?;
      if (salt == null || iv == null) {
        throw const BackupException(
          'Corrupted encrypted backup: Missing cryptographic salt or IV parameters.',
        );
      }
      try {
        final keyBytes = EncryptionService.deriveKey(passphrase.trim(), salt);
        final cipherJson = utf8.decode(dataBytes);
        decodedJsonString = EncryptionService.decrypt(
          cipherJson: cipherJson,
          keyBytes: keyBytes,
          ivBase64: iv,
        );
      } catch (_) {
        throw const BackupException(
          'Incorrect backup passphrase or corrupted ciphertext payload.',
        );
      }
    } else {
      decodedJsonString = utf8.decode(dataBytes);
    }

    final dataJson = jsonDecode(decodedJsonString) as Map<String, dynamic>;

    // Validate structured records
    for (final f in (dataJson['folders'] as List<dynamic>? ?? [])) {
      if (f is! Map) throw const BackupException('Invalid folder format.');
      _validateTableRecord(Tables.folders, f);
    }
    for (final n in (dataJson['notes'] as List<dynamic>? ?? [])) {
      if (n is! Map) throw const BackupException('Invalid note format.');
      _validateTableRecord(Tables.notes, n);
    }
    for (final a in (dataJson['attachments'] as List<dynamic>? ?? [])) {
      if (a is! Map) throw const BackupException('Invalid attachment format.');
      _validateTableRecord(Tables.attachments, a);
    }

    final db = await _dbManager.database;

    // Transactional restore
    await db.transaction((txn) async {
      // Restore folders
      final folders = (dataJson['folders'] as List<dynamic>?) ?? [];
      for (final f in folders) {
        await txn.insert(
          Tables.folders,
          Map<String, dynamic>.from(f as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore notes
      final notes = (dataJson['notes'] as List<dynamic>?) ?? [];
      for (final n in notes) {
        await txn.insert(
          Tables.notes,
          Map<String, dynamic>.from(n as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore tags
      final tags = (dataJson['tags'] as List<dynamic>?) ?? [];
      for (final t in tags) {
        await txn.insert(
          Tables.tags,
          Map<String, dynamic>.from(t as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore note-tag associations
      final noteTags = (dataJson['note_tags'] as List<dynamic>?) ?? [];
      for (final nt in noteTags) {
        await txn.insert(
          Tables.noteTags,
          Map<String, dynamic>.from(nt as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore checklist items
      final checklists = (dataJson['checklist_items'] as List<dynamic>?) ?? [];
      for (final c in checklists) {
        await txn.insert(
          Tables.checklistItems,
          Map<String, dynamic>.from(c as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore attachments records
      final attachments = (dataJson['attachments'] as List<dynamic>?) ?? [];
      for (final a in attachments) {
        await txn.insert(
          Tables.attachments,
          Map<String, dynamic>.from(a as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore links
      final links = (dataJson['note_links'] as List<dynamic>?) ?? [];
      for (final l in links) {
        await txn.insert(
          Tables.noteLinks,
          Map<String, dynamic>.from(l as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Restore reminders
      final reminders = (dataJson['reminders'] as List<dynamic>?) ?? [];
      for (final r in reminders) {
        await txn.insert(
          Tables.reminders,
          Map<String, dynamic>.from(r as Map),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    // Extract physical attachment files
    int restoredAttachmentsCount = 0;
    final attachmentsDir = await _attachmentStorage.attachmentsDirectory;
    final canonicalAttachmentsRoot = p.canonicalize(attachmentsDir.path);

    for (final file in archive.files) {
      if (file.name.startsWith('attachments/') && file.isFile) {
        final relativePath = file.name.substring('attachments/'.length);
        if (relativePath.isNotEmpty) {
          _validateArchiveEntryName(relativePath);
          final targetFile = await _attachmentStorage.getFile(relativePath);
          final canonicalTarget = p.canonicalize(targetFile.path);
          if (!p.isWithin(canonicalAttachmentsRoot, canonicalTarget) &&
              canonicalTarget != canonicalAttachmentsRoot) {
            throw BackupException(
              'Attachment resolves outside safe storage directory: ${file.name}',
            );
          }
          await targetFile.parent.create(recursive: true);
          await targetFile.writeAsBytes(file.content as List<int>);
          restoredAttachmentsCount++;
        }
      }
    }

    // Rebuild FTS5 search index
    await _dbManager.rebuildFtsIndex();

    final counts = (manifest['counts'] as Map<String, dynamic>?) ?? {};
    return {
      'notes': (counts['notes'] as int?) ?? 0,
      'folders': (counts['folders'] as int?) ?? 0,
      'tags': (counts['tags'] as int?) ?? 0,
      'attachments': restoredAttachmentsCount,
    };
  }

  Future<String> _getDefaultBackupPath() async {
    final Directory baseDir;
    if (Platform.isAndroid || Platform.isIOS) {
      baseDir = await getApplicationDocumentsDirectory();
    } else {
      baseDir = await getApplicationSupportDirectory().catchError((_) async {
        return Directory.systemTemp;
      });
    }
    final now = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    return p.join(baseDir.path, 'backups', 'project_notes_backup_$now.zip');
  }
}
