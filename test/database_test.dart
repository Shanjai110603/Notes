import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:project_notes/core/database/app_database.dart';
import 'package:project_notes/core/database/database_migrations.dart';
import 'package:project_notes/core/database/tables.dart';
import 'package:project_notes/features/notes/models/note_model.dart';
import 'package:project_notes/features/notes/repositories/notes_repository.dart';
import 'package:project_notes/features/notes/repositories/folders_repository.dart';
import 'package:project_notes/features/notes/repositories/tags_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Database & Repositories Tests', () {
    late Database testDb;
    late AppDatabase appDb;
    late NotesRepository notesRepo;
    late FoldersRepository foldersRepo;
    late TagsRepository tagsRepo;

    setUp(() async {
      testDb = await openDatabase(
        inMemoryDatabasePath,
        version: Tables.currentVersion,
        onConfigure: (db) async =>
            await db.execute('PRAGMA foreign_keys = ON;'),
        onCreate: DatabaseMigrations.onCreate,
      );
      appDb = AppDatabase.forTest(testDb);
      notesRepo = NotesRepository(dbManager: appDb);
      foldersRepo = FoldersRepository(dbManager: appDb);
      tagsRepo = TagsRepository(dbManager: appDb);
    });

    tearDown(() async {
      await testDb.close();
    });

    test('Create note, read note, and update note', () async {
      final now = DateTime.now();
      final note = NoteModel(
        id: 'note-1',
        title: 'Meeting with Architecture Team',
        content:
            'Discussed offline SQLite persistence and zero-knowledge vault.',
        createdAt: now,
        updatedAt: now,
      );

      final created = await notesRepo.createNote(note);
      expect(created.id, equals('note-1'));

      final fetched = await notesRepo.getNoteById('note-1');
      expect(fetched, isNotNull);
      expect(fetched!.title, equals('Meeting with Architecture Team'));

      // Update
      final updated = await notesRepo.updateNote(
        fetched.copyWith(title: 'Updated Architecture Meeting'),
      );
      expect(updated.title, equals('Updated Architecture Meeting'));

      final refetched = await notesRepo.getNoteById('note-1');
      expect(refetched!.title, equals('Updated Architecture Meeting'));
    });

    test('Soft delete note moves to trash, restore brings it back', () async {
      final now = DateTime.now();
      final note = NoteModel(
        id: 'note-trash-test',
        title: 'Draft to delete',
        content: 'Temporary content',
        createdAt: now,
        updatedAt: now,
      );

      await notesRepo.createNote(note);

      // Verify active
      var activeNotes = await notesRepo.getNotes();
      expect(activeNotes.any((n) => n.id == 'note-trash-test'), isTrue);

      // Soft delete
      await notesRepo.softDeleteNote('note-trash-test');

      activeNotes = await notesRepo.getNotes();
      expect(activeNotes.any((n) => n.id == 'note-trash-test'), isFalse);

      var trashNotes = await notesRepo.getNotes(isTrashed: true);
      expect(trashNotes.any((n) => n.id == 'note-trash-test'), isTrue);

      // Restore
      await notesRepo.restoreNote('note-trash-test');

      activeNotes = await notesRepo.getNotes();
      expect(activeNotes.any((n) => n.id == 'note-trash-test'), isTrue);
    });

    test('FTS5 Search matches note title and content', () async {
      final now = DateTime.now();
      await notesRepo.createNote(
        NoteModel(
          id: 'search-1',
          title: 'Flutter Android Architecture',
          content: 'Zero network permissions and complete privacy.',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await notesRepo.createNote(
        NoteModel(
          id: 'search-2',
          title: 'Shopping List',
          content: 'Apples, bananas, and organic oats.',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final results1 = await notesRepo.searchNotes('Android');
      expect(results1.length, equals(1));
      expect(results1.first.id, equals('search-1'));

      final results2 = await notesRepo.searchNotes('organic');
      expect(results2.length, equals(1));
      expect(results2.first.id, equals('search-2'));
    });

    test('Folders and nested organization', () async {
      final parentFolder = await foldersRepo.createFolder(name: 'Work');
      final subFolder = await foldersRepo.createFolder(
        name: 'Q4 Goals',
        parentId: parentFolder.id,
      );

      expect(parentFolder.name, equals('Work'));
      expect(subFolder.parentId, equals(parentFolder.id));

      final allFolders = await foldersRepo.getFolders();
      expect(allFolders.length, equals(2));
    });

    test('Tags creation and note association', () async {
      final tag = await tagsRepo.findOrCreateTag('privacy');
      expect(tag.name, equals('privacy'));

      final note = NoteModel(
        id: 'note-tagged',
        title: 'Tagged Note',
        content: 'Tagged note content',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        tags: [tag],
      );

      await notesRepo.createNote(note);

      final fetched = await notesRepo.getNoteById('note-tagged');
      expect(fetched!.tags.length, equals(1));
      expect(fetched.tags.first.name, equals('privacy'));
    });

    test('Bidirectional link detection and backlinks', () async {
      final now = DateTime.now();
      await notesRepo.createNote(
        NoteModel(
          id: 'target-note',
          title: 'Project Roadmap',
          content: 'Core project specifications.',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await notesRepo.createNote(
        NoteModel(
          id: 'source-note',
          title: 'Weekly Standup',
          content: 'Reviewing [[Project Roadmap]] milestones today.',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final backlinks = await notesRepo.getBacklinks('target-note');
      expect(backlinks.length, equals(1));
      expect(backlinks.first.id, equals('source-note'));

      final outgoing = await notesRepo.getOutgoingLinks('source-note');
      expect(outgoing.length, equals(1));
      expect(outgoing.first.id, equals('target-note'));
    });

    test('Duplicate note clones content and creates distinct copy', () async {
      final now = DateTime.now();
      final original = await notesRepo.createNote(
        NoteModel(
          id: 'note-orig',
          title: 'Design Spec',
          content: 'Detailed specifications for offline notes.',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final copy = await notesRepo.duplicateNote(original.id);
      expect(copy.id, isNot(equals(original.id)));
      expect(copy.title, equals('Design Spec (Copy)'));
      expect(copy.content, equals(original.content));

      final all = await notesRepo.getNotes();
      expect(all.length, equals(2));
    });

    test('Duplicate and orphaned notes detection', () async {
      final now = DateTime.now();
      await notesRepo.createNote(
        NoteModel(
          id: 'n-dup-1',
          title: 'Weekly Sync',
          content: 'Team notes 1',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await notesRepo.createNote(
        NoteModel(
          id: 'n-dup-2',
          title: 'Weekly Sync',
          content: 'Team notes 2',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final dups = await notesRepo.getDuplicateNotes();
      expect(dups.length, equals(1));
      expect(dups.first.title, equals('Weekly Sync'));

      final orphans = await notesRepo.getOrphanedNotes();
      expect(orphans.length, equals(2));
    });

    test(
      'getOrCreateDailyNote creates daily note and retrieves existing note idempotently',
      () async {
        final now = DateTime(2026, 10, 10);
        final daily1 = await notesRepo.getOrCreateDailyNote(now);

        expect(daily1.title, equals('Daily Note - 2026-10-10'));
        expect(daily1.content, contains("## 🎯 Today's Focus & Priorities"));
        expect(daily1.content, contains("## ✨ Daily Reflection"));
        expect(daily1.colorId, equals('sky'));

        // Calling again for the same date must return the existing note without duplicating
        final daily2 = await notesRepo.getOrCreateDailyNote(now);
        expect(daily2.id, equals(daily1.id));
        expect(daily2.title, equals(daily1.title));

        final allNotes = await notesRepo.getNotes();
        final dailyNotes = allNotes
            .where((n) => n.title.contains('2026-10-10'))
            .toList();
        expect(dailyNotes.length, equals(1));
      },
    );

    test(
      'Database migration from v1 to v2 adds duration_ms and preserves data',
      () async {
        const testDbPath = 'migration_v1_to_v2_test.db';
        await databaseFactory.deleteDatabase(testDbPath);
        // 1. Create a simulated v1 database with v1 schema (without duration_ms)
        final v1Db = await openDatabase(
          testDbPath,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE attachments (
              id TEXT PRIMARY KEY,
              note_id TEXT NOT NULL,
              filename TEXT NOT NULL,
              file_path TEXT NOT NULL,
              file_size INTEGER NOT NULL,
              mime_type TEXT NOT NULL,
              created_at INTEGER NOT NULL
            );
          ''');
            await db.insert('attachments', {
              'id': 'att-v1',
              'note_id': 'note-v1',
              'filename': 'voice_memo.m4a',
              'file_path': 'attachments/voice_memo.m4a',
              'file_size': 10240,
              'mime_type': 'audio/mp4',
              'created_at': 1770000000000,
            });
          },
        );

        final beforeUpgrade = await v1Db.query(
          'attachments',
          where: 'id = ?',
          whereArgs: ['att-v1'],
        );
        expect(beforeUpgrade.first['filename'], equals('voice_memo.m4a'));
        expect(beforeUpgrade.first.containsKey('duration_ms'), isFalse);

        // 2. Perform upgrade from v1 to v2
        await DatabaseMigrations.onUpgrade(v1Db, 1, 2);

        // 3. Verify upgraded v2 table contains duration_ms and existing row is preserved
        final afterUpgrade = await v1Db.query(
          'attachments',
          where: 'id = ?',
          whereArgs: ['att-v1'],
        );
        expect(afterUpgrade.first['filename'], equals('voice_memo.m4a'));
        expect(afterUpgrade.first.containsKey('duration_ms'), isTrue);
        expect(afterUpgrade.first['duration_ms'], isNull);

        // 4. Update row with real duration
        await v1Db.update(
          'attachments',
          {'duration_ms': 45200},
          where: 'id = ?',
          whereArgs: ['att-v1'],
        );
        final updated = await v1Db.query(
          'attachments',
          where: 'id = ?',
          whereArgs: ['att-v1'],
        );
        expect(updated.first['duration_ms'], equals(45200));

        await v1Db.close();
        await databaseFactory.deleteDatabase(testDbPath);
      },
    );
  });
}
