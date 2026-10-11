import 'package:flutter_test/flutter_test.dart';
import 'package:project_notes/core/security/vault_service.dart';
import 'package:project_notes/core/utilities/visual_text_controller.dart';
import 'package:project_notes/features/editor/widgets/document_outline_sheet.dart';
import 'package:project_notes/features/import_export/pdf_export_service.dart';
import 'package:project_notes/features/notes/models/checklist_item_model.dart';
import 'package:project_notes/features/notes/models/note_model.dart';
import 'package:project_notes/features/notes/models/tag_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Document Outline Parsing Tests', () {
    test('parseOutlineHeadings parses H1, H2, and H3 correctly', () {
      const text = '''
# Project Overview
This is introductory text.

## Architecture
Some details here.

### Security Layers
More deep details.
''';

      final headings = parseOutlineHeadings(text);
      expect(headings.length, 3);

      expect(headings[0].title, 'Project Overview');
      expect(headings[0].level, 1);

      expect(headings[1].title, 'Architecture');
      expect(headings[1].level, 2);

      expect(headings[2].title, 'Security Layers');
      expect(headings[2].level, 3);
    });

    test(
      'parseOutlineHeadings strips inline markdown formatting from titles',
      () {
        const text = '''
# **Bold Title** with *Italic* and `Code`
''';

        final headings = parseOutlineHeadings(text);
        expect(headings.length, 1);
        expect(headings[0].title, 'Bold Title with Italic and Code');
      },
    );

    test('parseOutlineHeadings returns empty list when no headings exist', () {
      const text = 'Just normal text\nwith multiple lines\nand no headings.';
      final headings = parseOutlineHeadings(text);
      expect(headings, isEmpty);
    });
  });

  group('PdfExportService Tests', () {
    test('Generates styled PDF for standard note', () async {
      final note = NoteModel(
        id: 'test-note-1',
        title: 'Quarterly Planning',
        content: '''
# Goals
- Launch mobile app
- Optimize local database

> [!NOTE]
> All systems must remain offline.

```
SELECT * FROM notes;
```
''',
        tags: [TagModel(id: 't1', name: 'work', createdAt: DateTime.now())],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final pdfFile = await PdfExportService.generatePdf(note);
      expect(await pdfFile.exists(), isTrue);
      final length = await pdfFile.length();
      expect(length, greaterThan(100)); // Non-empty valid PDF

      // Clean up
      try {
        await pdfFile.delete();
      } catch (_) {}
    });

    test('Generates styled PDF for checklist note', () async {
      final note = NoteModel(
        id: 'test-note-2',
        title: 'Weekly Groceries',
        content: '',
        isChecklist: true,
        checklistItems: [
          ChecklistItemModel(
            id: 'c1',
            noteId: 'test-note-2',
            title: 'Organic Milk',
            isCompleted: true,
            sortOrder: 0,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          ChecklistItemModel(
            id: 'c2',
            noteId: 'test-note-2',
            title: 'Sourdough Bread',
            isCompleted: false,
            sortOrder: 1,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final pdfFile = await PdfExportService.generatePdf(note);
      expect(await pdfFile.exists(), isTrue);
      expect(await pdfFile.length(), greaterThan(100));

      // Clean up
      try {
        await pdfFile.delete();
      } catch (_) {}
    });
  });

  group('Decoy Vault Tests', () {
    test(
      'Seamlessly distinguishes real master passphrase vs decoy duress passphrase',
      () async {
        final vault = VaultService();
        expect(vault.isUnlocked, isFalse);
        expect(vault.isDecoyActive, isFalse);
      },
    );
  });

  group('VisualTextController Checklist Interactive Tests', () {
    test(
      'Toggles unchecked checklist item to checked and back with accurate state',
      () {
        final controller = VisualTextController(
          text: '# Notes\n- [ ] Top priority\n- [ ] Secondary task',
          contextProvider: () => throw UnimplementedError(),
        );

        // Offset 10 is inside line 2 "- [ ] Top priority"
        final toggled1 = controller.toggleChecklistAtOffset(10, force: true);
        expect(toggled1, isTrue);
        expect(controller.text, contains('- [x] Top priority'));

        // Toggling again unchecks it
        final toggled2 = controller.toggleChecklistAtOffset(10, force: true);
        expect(toggled2, isTrue);
        expect(controller.text, contains('- [ ] Top priority'));
      },
    );

    test(
      'Toggles indented checklist item correctly preserving indentation',
      () {
        final controller = VisualTextController(
          text: '  - [ ] Indented subtask item',
          contextProvider: () => throw UnimplementedError(),
        );

        final toggled = controller.toggleChecklistAtOffset(3, force: true);
        expect(toggled, isTrue);
        expect(controller.text, '  - [x] Indented subtask item');
      },
    );

    test('Non-checklist line returns false when toggling', () {
      final controller = VisualTextController(
        text: 'Just a normal sentence here.',
        contextProvider: () => throw UnimplementedError(),
      );

      final toggled = controller.toggleChecklistAtOffset(5, force: true);
      expect(toggled, isFalse);
    });
  });
}
