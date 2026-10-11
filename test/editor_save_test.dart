import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:project_notes/core/database/app_database.dart';
import 'package:project_notes/core/database/database_migrations.dart';
import 'package:project_notes/core/database/tables.dart';
import 'package:project_notes/core/storage/preferences_service.dart';
import 'package:project_notes/features/editor/screens/note_editor_screen.dart';
import 'package:project_notes/features/notes/models/note_model.dart';
import 'package:project_notes/features/notes/repositories/notes_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Note Editor Autosave & Data Loss Prevention Tests (P0-5)', () {
    late Database testDb;
    late AppDatabase appDb;
    late NotesRepository notesRepo;

    setUp(() async {
      PreferencesService.instance.initForTest();
      FlutterSecureStorage.setMockInitialValues({});
      testDb = await openDatabase(
        inMemoryDatabasePath,
        version: Tables.currentVersion,
        onConfigure: (db) async =>
            await db.execute('PRAGMA foreign_keys = ON;'),
        onCreate: DatabaseMigrations.onCreate,
      );
      appDb = AppDatabase.forTest(testDb);
      AppDatabase.setTestInstance(appDb);
      notesRepo = NotesRepository(dbManager: appDb);
    });

    tearDown(() async {
      await testDb.close();
      AppDatabase.resetInstance();
    });

    testWidgets(
      'Clear an existing note and wait: never deletes existing note',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final existingNote = NoteModel(
          id: 'existing-note-1',
          title: 'Original Title',
          content: 'Original Content that user might clear.',
          createdAt: now,
          updatedAt: now,
        );
        await tester.runAsync(() async {
          await notesRepo.createNote(existingNote);
        });

        NoteModel? noteInDb;
        await tester.runAsync(() async {
          noteInDb = await notesRepo.getNoteById('existing-note-1');
        });
        expect(noteInDb, isNotNull);

        await tester.pumpWidget(
          MaterialApp(home: NoteEditorScreen(initialNote: existingNote)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Clear title and content
        final titleField = find.byType(TextField).first;
        await tester.tap(titleField);
        await tester.enterText(titleField, '');
        await tester.pump();

        final contentField = find.byType(TextField).last;
        await tester.tap(contentField);
        await tester.enterText(contentField, '');
        await tester.pump();

        // Wait past autosave debounce (800ms)
        await tester.pump(const Duration(milliseconds: 1000));
        await tester.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 200));
        });
        await tester.pump();

        // The note MUST STILL exist in database, not permanently deleted!
        await tester.runAsync(() async {
          noteInDb = await notesRepo.getNoteById('existing-note-1');
        });
        expect(noteInDb, isNotNull);
        expect(noteInDb!.id, equals('existing-note-1'));
      },
    );

    testWidgets(
      'Type then press back immediately: waits for in-flight save before popping',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NoteEditorScreen(),
                      ),
                    );
                  },
                  child: const Text('Open Editor'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Open new note
        await tester.tap(find.text('Open Editor'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Type title and content
        final titleField = find.byType(TextField).first;
        await tester.enterText(titleField, 'Fast Saved Note');
        await tester.pump();

        final contentField = find.byType(TextField).last;
        await tester.enterText(contentField, 'Immediate back press content');
        await tester.pump();

        // Immediately tap back button
        final backButton = find.byTooltip('Save & Back');
        expect(backButton, findsOneWidget);
        await tester.tap(backButton);
        await tester.pump();
        await tester.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();

        // Verify route popped back
        expect(find.text('Open Editor'), findsOneWidget);

        // Verify the note was persisted
        List<NoteModel>? notes;
        await tester.runAsync(() async {
          notes = await notesRepo.getNotes();
        });
        expect(notes?.any((n) => n.title == 'Fast Saved Note'), isTrue);
      },
    );

    testWidgets('Background the app mid-edit: flushes and saves dirty draft', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: NoteEditorScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Type title
      final titleField = find.byType(TextField).first;
      await tester.enterText(titleField, 'Mid Edit Draft');
      await tester.pump();

      final contentField = find.byType(TextField).last;
      await tester.enterText(
        contentField,
        'Backgrounded before debounce finished.',
      );
      await tester.pump();

      // Trigger app pause lifecycle
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();

      // Verify note was flushed and saved to DB
      List<NoteModel>? notes;
      await tester.runAsync(() async {
        notes = await notesRepo.getNotes();
      });
      expect(notes?.any((n) => n.title == 'Mid Edit Draft'), isTrue);
      final saved = notes!.firstWhere((n) => n.title == 'Mid Edit Draft');
      expect(saved.content, contains('Backgrounded before debounce finished.'));
    });
  });
}
