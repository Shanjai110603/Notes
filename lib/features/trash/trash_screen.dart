import 'package:flutter/material.dart';
import '../../core/utilities/date_formatter.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/notes_repository.dart';

/// Screen managing soft-deleted notes, restoration, and permanent deletion.
class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  final NotesRepository _notesRepo = NotesRepository();
  List<NoteModel> _trashedNotes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTrash();
  }

  Future<void> _loadTrash() async {
    final list = await _notesRepo.getNotes(isTrashed: true);
    if (mounted) {
      setState(() {
        _trashedNotes = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _restoreNote(NoteModel note) async {
    await _notesRepo.restoreNote(note.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored "${note.title.isEmpty ? 'Untitled' : note.title}"',
          ),
        ),
      );
    }
    _loadTrash();
  }

  Future<void> _permanentlyDeleteNote(NoteModel note) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Permanently Delete?',
      message:
          'This action cannot be undone. All content and attachments will be deleted forever.',
      confirmLabel: 'Delete Forever',
      isDestructive: true,
    );

    if (confirmed) {
      await _notesRepo.permanentlyDeleteNote(note.id);
      _loadTrash();
    }
  }

  Future<void> _emptyTrash() async {
    if (_trashedNotes.isEmpty) return;

    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Empty Trash?',
      message:
          'Permanently delete all ${_trashedNotes.length} notes in trash? This cannot be undone.',
      confirmLabel: 'Empty Trash',
      isDestructive: true,
    );

    if (confirmed) {
      await _notesRepo.emptyTrash();
      _loadTrash();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trash'),
        actions: [
          if (_trashedNotes.isNotEmpty)
            TextButton.icon(
              onPressed: _emptyTrash,
              icon: Icon(
                Icons.delete_sweep_rounded,
                color: theme.colorScheme.error,
              ),
              label: Text(
                'Empty',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _trashedNotes.isEmpty
          ? const EmptyState(
              icon: Icons.delete_outline_rounded,
              title: 'Trash is Empty',
              description:
                  'Notes moved to trash will appear here before permanent deletion.',
            )
          : Column(
              children: [
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withAlpha(
                      100,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Notes in Trash are stored offline until emptied.',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _trashedNotes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final note = _trashedNotes[index];
                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: theme.colorScheme.outline.withAlpha(40),
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          title: Text(
                            note.title.isEmpty ? 'Untitled' : note.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            note.trashedAt != null
                                ? 'Deleted ${DateFormatter.formatNoteDate(note.trashedAt!)}'
                                : 'In trash',
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.restore_from_trash_rounded,
                                ),
                                tooltip: 'Restore Note',
                                onPressed: () => _restoreNote(note),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.delete_forever_rounded,
                                  color: theme.colorScheme.error,
                                ),
                                tooltip: 'Delete Forever',
                                onPressed: () => _permanentlyDeleteNote(note),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
