import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../features/notes/models/note_model.dart';
import '../../features/notes/repositories/notes_repository.dart';

/// Quick Scratchpad Sheet — a lightweight, low-friction bottom sheet (inspired by Google Keep
/// and Apple Notes Quick Note) for capturing fleeting thoughts, tasks, and ideas in seconds.
class QuickScratchpadSheet extends StatefulWidget {
  final String? initialFolderId;
  final VoidCallback? onNoteSaved;

  const QuickScratchpadSheet({
    super.key,
    this.initialFolderId,
    this.onNoteSaved,
  });

  static Future<NoteModel?> show(
    BuildContext context, {
    String? folderId,
    VoidCallback? onNoteSaved,
  }) {
    return showModalBottomSheet<NoteModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => QuickScratchpadSheet(
        initialFolderId: folderId,
        onNoteSaved: onNoteSaved,
      ),
    );
  }

  @override
  State<QuickScratchpadSheet> createState() => _QuickScratchpadSheetState();
}

class _QuickScratchpadSheetState extends State<QuickScratchpadSheet> {
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final NotesRepository _notesRepo = NotesRepository();
  bool _isSaving = false;
  bool _isPinned = false;
  bool _isChecklist = false;

  @override
  void dispose() {
    _contentController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    final text = _contentController.text.trim();
    var title = _titleController.text.trim();

    if (text.isEmpty && title.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _isSaving = true);

    if (title.isEmpty) {
      // Auto-title from the first line like Apple Notes and Bear
      final firstLine = text.split('\n').first.trim();
      title = firstLine.length > 40
          ? '${firstLine.substring(0, 40)}...'
          : firstLine;
    }

    final now = DateTime.now();
    final note = NoteModel(
      id: const Uuid().v4(),
      title: title,
      content: text,
      isPinned: _isPinned,
      isChecklist: _isChecklist,
      folderId: widget.initialFolderId,
      createdAt: now,
      updatedAt: now,
    );

    await _notesRepo.createNote(note);

    if (mounted) {
      widget.onNoteSaved?.call();
      Navigator.of(context).pop(note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(40),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Grab bar indicator
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant.withAlpha(80),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Header Row: Title & Action Chips
            Row(
              children: [
                Icon(
                  Icons.edit_note_rounded,
                  color: theme.colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  'Quick Scratchpad',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _isPinned ? 'Pinned' : 'Pin to top',
                  icon: Icon(
                    _isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    color: _isPinned ? theme.colorScheme.primary : null,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _isPinned = !_isPinned),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _isChecklist ? 'Checklist Mode' : 'Standard Note',
                  icon: Icon(
                    _isChecklist
                        ? Icons.checklist_rounded
                        : Icons.format_list_bulleted_rounded,
                    color: _isChecklist ? theme.colorScheme.primary : null,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _isChecklist = !_isChecklist),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Optional Note Title
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: 'Title (optional)',
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant.withAlpha(140),
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),

            // Content input field
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: TextField(
                controller: _contentController,
                autofocus: true,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'Jot down an idea, task, or paste something...',
                  hintStyle: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant.withAlpha(130),
                  ),
                  border: InputBorder.none,
                ),
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
            ),
            const SizedBox(height: 16),

            // Action row: Discard and Save
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _isSaving ? null : _saveNote,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Save Note'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
