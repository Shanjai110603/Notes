import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'database_migrations.dart';
import 'tables.dart';

/// Database Manager with support for foreign keys, FTS5 full-text indexing,
/// and offline-first persistence.
class AppDatabase {
  static AppDatabase instance = AppDatabase._internal();
  Database? _db;

  AppDatabase._internal();

  /// Testing constructor for in-memory or custom database instances.
  AppDatabase.forTest(Database testDb) : _db = testDb;

  /// Sets custom test database instance.
  static void setTestInstance(AppDatabase testInstance) {
    instance = testInstance;
  }

  /// Resets instance back to default.
  static void resetInstance() {
    instance = AppDatabase._internal();
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase([String? dbName]) async {
    String path;
    if (dbName != null && dbName == inMemoryDatabasePath) {
      path = inMemoryDatabasePath;
    } else {
      final String directoryPath;
      if (Platform.isAndroid || Platform.isIOS) {
        final dir = await getApplicationDocumentsDirectory();
        directoryPath = dir.path;
      } else {
        // Desktop or test fallback
        final dir = await getApplicationSupportDirectory().catchError((
          _,
        ) async {
          return Directory.systemTemp;
        });
        directoryPath = dir.path;
      }
      path = p.join(directoryPath, dbName ?? 'project_notes.db');
    }

    return await openDatabase(
      path,
      version: Tables.currentVersion,
      onConfigure: (db) async {
        // Enforce foreign key constraints
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: DatabaseMigrations.onCreate,
      onUpgrade: DatabaseMigrations.onUpgrade,
    );
  }

  /// Synchronize a note's content into the SQLite FTS search index.
  /// Vault notes and trashed notes are excluded from plaintext on-disk FTS.
  Future<void> syncNoteToFts({
    DatabaseExecutor? executor,
    required String noteId,
    required String title,
    required String content,
    required bool isTrashed,
    required bool isVault,
  }) async {
    try {
      final db = executor ?? await database;
      // Remove existing FTS entry first
      await db.delete(
        Tables.notesFts,
        where: 'note_id = ?',
        whereArgs: [noteId],
      );

      // Only index non-trashed, non-vault notes
      if (!isTrashed && !isVault) {
        await db.insert(Tables.notesFts, {
          'note_id': noteId,
          'title': title,
          'content': content,
        });
      }
    } catch (_) {
      // Graceful fallback if FTS table is absent on this SQLite engine
    }
  }

  /// Rebuild the entire FTS search index from active notes.
  Future<void> rebuildFtsIndex() async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        await txn.delete(Tables.notesFts);
        final notes = await txn.query(
          Tables.notes,
          columns: ['id', 'title', 'content'],
          where: 'is_trashed = 0 AND is_vault = 0',
        );
        final batch = txn.batch();
        for (final n in notes) {
          batch.insert(Tables.notesFts, {
            'note_id': n['id'] as String,
            'title': n['title'] as String,
            'content': n['content'] as String,
          });
        }
        await batch.commit(noResult: true);
      });
    } catch (_) {
      // Graceful fallback if FTS is absent
    }
  }

  /// Closes database connection.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  /// Wipes database for testing or full reset.
  Future<void> deleteDatabaseFile([String? customPath]) async {
    await close();
    if (customPath != null) {
      await deleteDatabase(customPath);
      return;
    }
    String path;
    if (Platform.isAndroid || Platform.isIOS) {
      final dir = await getApplicationDocumentsDirectory();
      path = p.join(dir.path, 'project_notes.db');
    } else {
      final dir = await getApplicationSupportDirectory().catchError((_) async {
        return Directory.systemTemp;
      });
      path = p.join(dir.path, 'project_notes.db');
    }
    await deleteDatabase(path);
  }
}
