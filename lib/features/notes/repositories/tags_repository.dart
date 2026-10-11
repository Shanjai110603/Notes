import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../models/tag_model.dart';

/// Repository managing tags and note-tag relationships.
class TagsRepository {
  final AppDatabase _dbManager;

  TagsRepository({AppDatabase? dbManager})
    : _dbManager = dbManager ?? AppDatabase.instance;

  Future<Database> get _db => _dbManager.database;

  /// Retrieves all tags with their active note counts.
  Future<List<TagModel>> getTags() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT t.*, COUNT(nt.note_id) as note_count
      FROM ${Tables.tags} t
      LEFT JOIN ${Tables.noteTags} nt ON t.id = nt.tag_id
      LEFT JOIN ${Tables.notes} n ON nt.note_id = n.id AND n.is_trashed = 0
      GROUP BY t.id
      ORDER BY t.name COLLATE NOCASE ASC
    ''');

    return rows
        .map(
          (r) => TagModel.fromMap(r, noteCount: (r['note_count'] as int?) ?? 0),
        )
        .toList();
  }

  /// Finds existing tag or creates new tag if it does not exist.
  Future<TagModel> findOrCreateTag(String name) async {
    final sanitized = name.trim().replaceAll(RegExp(r'^#'), '');
    final db = await _db;
    final existing = await db.query(
      Tables.tags,
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [sanitized],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return TagModel.fromMap(existing.first);
    }

    final tag = TagModel(
      id: const Uuid().v4(),
      name: sanitized,
      createdAt: DateTime.now(),
    );
    await db.insert(Tables.tags, tag.toMap());
    return tag;
  }

  /// Deletes a tag and removes all note associations (via CASCADE).
  Future<void> deleteTag(String id) async {
    final db = await _db;
    await db.delete(Tables.tags, where: 'id = ?', whereArgs: [id]);
  }
}
