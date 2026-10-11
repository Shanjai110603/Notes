import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../models/folder_model.dart';

/// Repository managing hierarchical folders and notebooks.
class FoldersRepository {
  final AppDatabase _dbManager;

  FoldersRepository({AppDatabase? dbManager})
    : _dbManager = dbManager ?? AppDatabase.instance;

  Future<Database> get _db => _dbManager.database;

  /// Retrieves all folders with count of active (non-trashed) notes.
  Future<List<FolderModel>> getFolders() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT f.*, COUNT(n.id) as note_count
      FROM ${Tables.folders} f
      LEFT JOIN ${Tables.notes} n ON f.id = n.folder_id AND n.is_trashed = 0
      GROUP BY f.id
      ORDER BY f.name COLLATE NOCASE ASC
    ''');

    return rows
        .map(
          (r) =>
              FolderModel.fromMap(r, noteCount: (r['note_count'] as int?) ?? 0),
        )
        .toList();
  }

  /// Retrieves a single folder by ID.
  Future<FolderModel?> getFolderById(String id) async {
    final db = await _db;
    final rows = await db.query(
      Tables.folders,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return FolderModel.fromMap(rows.first);
  }

  /// Creates a new folder or sub-folder.
  Future<FolderModel> createFolder({
    required String name,
    String? parentId,
    String? color,
    String? icon,
  }) async {
    final db = await _db;
    final now = DateTime.now();
    final folder = FolderModel(
      id: const Uuid().v4(),
      name: name.trim(),
      parentId: parentId,
      color: color,
      icon: icon,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert(Tables.folders, folder.toMap());
    return folder;
  }

  /// Updates an existing folder.
  Future<FolderModel> updateFolder(FolderModel folder) async {
    final db = await _db;
    final updated = folder.copyWith(updatedAt: DateTime.now());
    await db.update(
      Tables.folders,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [updated.id],
    );
    return updated;
  }

  /// Safely deletes a folder.
  /// If [deleteNotesInside] is false, notes in this folder have their folder_id set to null.
  Future<void> deleteFolder(String id, {bool deleteNotesInside = false}) async {
    final db = await _db;
    await db.transaction((txn) async {
      if (!deleteNotesInside) {
        // Move notes inside to root (folder_id = null)
        await txn.update(
          Tables.notes,
          {'folder_id': null},
          where: 'folder_id = ?',
          whereArgs: [id],
        );
      } else {
        // Soft delete notes inside
        await txn.update(
          Tables.notes,
          {
            'is_trashed': 1,
            'trashed_at': DateTime.now().millisecondsSinceEpoch,
          },
          where: 'folder_id = ?',
          whereArgs: [id],
        );
      }

      await txn.delete(Tables.folders, where: 'id = ?', whereArgs: [id]);
    });
  }
}
