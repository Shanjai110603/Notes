import 'package:sqflite/sqflite.dart';
import 'tables.dart';

/// Manages incremental SQLite schema version migrations.
class DatabaseMigrations {
  /// Execute initial schema setup.
  static Future<void> onCreate(Database db, int version) async {
    final batch = db.batch();

    // Create relational tables
    batch.execute(Tables.createFoldersTable);
    batch.execute(Tables.createNotesTable);
    batch.execute(Tables.createTagsTable);
    batch.execute(Tables.createNoteTagsTable);
    batch.execute(Tables.createChecklistItemsTable);
    batch.execute(Tables.createAttachmentsTable);
    batch.execute(Tables.createNoteRevisionsTable);
    batch.execute(Tables.createNoteLinksTable);
    batch.execute(Tables.createRemindersTable);

    // Create performance indexes
    for (final indexSql in Tables.createIndexes) {
      batch.execute(indexSql);
    }

    await batch.commit(noResult: true);

    // Create FTS virtual table outside batch with fallback
    try {
      await db.execute(Tables.createNotesFts4Table);
    } catch (_) {
      try {
        await db.execute(Tables.createNotesFts5Table);
      } catch (_) {
        // Fallback: full-text queries will gracefully use SQL LIKE
      }
    }
  }

  /// Upgrade schema incrementally across version steps.
  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    for (var v = oldVersion + 1; v <= newVersion; v++) {
      await _runMigrationStep(db, v);
    }
  }

  static Future<void> _runMigrationStep(Database db, int targetVersion) async {
    switch (targetVersion) {
      case 2:
        await _migrateToV2(db);
        break;
      default:
        break;
    }
  }

  static Future<void> _migrateToV2(Database db) async {
    // Add duration_ms column to attachments table for accurate voice memo durations
    await db.execute(
      'ALTER TABLE ${Tables.attachments} ADD COLUMN duration_ms INTEGER;',
    );
  }
}
