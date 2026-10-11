import 'package:flutter_test/flutter_test.dart';
import 'package:project_notes/features/import_export/import_export_service.dart';
import 'package:project_notes/features/notes/models/note_model.dart';
import 'package:project_notes/features/notes/models/tag_model.dart';
import 'package:project_notes/features/notes/models/checklist_item_model.dart';

void main() {
  group('Markdown Import & Export Tests', () {
    final service = ImportExportService();

    test('Converts Note to Markdown with YAML frontmatter', () {
      final now = DateTime.parse('2026-10-09T12:00:00.000Z');
      final note = NoteModel(
        id: 'test-note-id',
        title: 'Project Roadmap',
        content: 'This is the main roadmap content.\n- Item 1\n- Item 2',
        isPinned: true,
        createdAt: now,
        updatedAt: now,
        tags: [
          TagModel(id: '1', name: 'planning', createdAt: now),
          TagModel(id: '2', name: 'roadmap', createdAt: now),
        ],
      );

      final md = service.noteToMarkdown(note);
      expect(md.contains('---'), isTrue);
      expect(md.contains('title: "Project Roadmap"'), isTrue);
      expect(md.contains('tags: ["planning", "roadmap"]'), isTrue);
      expect(md.contains('pinned: true'), isTrue);
      expect(md.contains('This is the main roadmap content.'), isTrue);
    });

    test('Parses Markdown with YAML frontmatter into NoteModel', () {
      const markdown = '''---
title: "Imported System Specs"
tags: ["system", "specs"]
created: "2026-10-01T10:00:00.000Z"
updated: "2026-10-02T15:30:00.000Z"
pinned: true
---

# Architecture Overview
Detailed specification of the local-first mobile architecture.
''';

      final note = service.markdownToNote(markdown);
      expect(note.title, equals('Imported System Specs'));
      expect(note.isPinned, isTrue);
      expect(note.tags.length, equals(2));
      expect(
        note.tags.map((t) => t.name).toList(),
        containsAll(['system', 'specs']),
      );
      expect(note.content.contains('Architecture Overview'), isTrue);
    });

    test(
      'Parses Markdown without frontmatter using first heading as title',
      () {
        const markdown = '''# Meeting with Security Team
Discussed AES-256 authenticated encryption and zero-knowledge storage.
''';

        final note = service.markdownToNote(markdown);
        expect(note.title, equals('Meeting with Security Team'));
        expect(note.content.contains('Discussed AES-256'), isTrue);
      },
    );

    test('Exports checklist tasks to Markdown checkboxes', () {
      final now = DateTime.now();
      final note = NoteModel(
        id: 'chk-1',
        title: 'Sprint Tasks',
        content: 'Sprint 42 deliverables',
        isChecklist: true,
        createdAt: now,
        updatedAt: now,
        checklistItems: [
          ChecklistItemModel(
            id: 'c1',
            noteId: 'chk-1',
            title: 'Design database schema',
            isCompleted: true,
            createdAt: now,
            updatedAt: now,
          ),
          ChecklistItemModel(
            id: 'c2',
            noteId: 'chk-1',
            title: 'Implement FTS5 indexing',
            isCompleted: false,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      final md = service.noteToMarkdown(note);
      expect(md.contains('- [x] Design database schema'), isTrue);
      expect(md.contains('- [ ] Implement FTS5 indexing'), isTrue);
    });
  });
}
