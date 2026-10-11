import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../core/storage/attachment_storage.dart';
import '../models/attachment_model.dart';

/// Repository managing media attachments, file storage, and database metadata.
class AttachmentsRepository {
  final AppDatabase _dbManager;
  final AttachmentStorage _storage;

  AttachmentsRepository({AppDatabase? dbManager, AttachmentStorage? storage})
    : _dbManager = dbManager ?? AppDatabase.instance,
      _storage = storage ?? AttachmentStorage.instance;

  Future<Database> get _db => _dbManager.database;

  /// Attaches a file from an external path to a note.
  Future<AttachmentModel> addAttachment({
    required String noteId,
    required String filePath,
    required String filename,
    required String mimeType,
    int? durationMs,
  }) async {
    final file = File(filePath);
    final fileSize = await file.length();
    final storedRelativePath = await _storage.saveFileFromPath(filePath);

    final attachment = AttachmentModel(
      id: const Uuid().v4(),
      noteId: noteId,
      filename: filename,
      filePath: storedRelativePath,
      fileSize: fileSize,
      mimeType: mimeType,
      durationMs: durationMs,
      createdAt: DateTime.now(),
    );

    final db = await _db;
    await db.insert(Tables.attachments, attachment.toMap());
    return attachment;
  }

  /// Removes an attachment record and deletes the underlying file from disk.
  Future<void> deleteAttachment(String id) async {
    final db = await _db;
    final rows = await db.query(
      Tables.attachments,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final att = AttachmentModel.fromMap(rows.first);
      await _storage.deleteFile(att.filePath);
      await db.delete(Tables.attachments, where: 'id = ?', whereArgs: [id]);
    }
  }

  /// Retrieves all attachments for a specific note.
  Future<List<AttachmentModel>> getAttachmentsForNote(String noteId) async {
    final db = await _db;
    final rows = await db.query(
      Tables.attachments,
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'created_at ASC',
    );
    return rows.map((r) => AttachmentModel.fromMap(r)).toList();
  }
}
