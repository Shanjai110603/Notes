import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/security/vault_service.dart';
import '../editor/screens/note_editor_screen.dart';
import '../notes/models/checklist_item_model.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/notes_repository.dart';
import 'built_in_templates.dart';

/// Screen displaying pre-defined structured note templates.
class TemplatesScreen extends StatelessWidget {
  final VaultService? vaultService;

  const TemplatesScreen({super.key, this.vaultService});

  Future<void> _applyTemplate(
    BuildContext context,
    NoteTemplate template,
  ) async {
    final now = DateTime.now();
    final noteId = const Uuid().v4();

    final checklistItems = template.isChecklist
        ? template.checklistTasks.asMap().entries.map((entry) {
            return ChecklistItemModel(
              id: const Uuid().v4(),
              noteId: noteId,
              title: entry.value,
              isCompleted: false,
              sortOrder: entry.key,
              createdAt: now,
              updatedAt: now,
            );
          }).toList()
        : <ChecklistItemModel>[];

    final note = NoteModel(
      id: noteId,
      title: template.defaultTitle,
      content: template.content,
      isChecklist: template.isChecklist,
      checklistItems: checklistItems,
      createdAt: now,
      updatedAt: now,
    );

    await NotesRepository().createNote(note);

    if (context.mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) =>
              NoteEditorScreen(initialNote: note, vaultService: vaultService),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final templates = BuiltInTemplates.templates;

    return Scaffold(
      appBar: AppBar(title: const Text('Note Templates')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: templates.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final t = templates[index];
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _applyTemplate(context, t),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        t.icon,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
