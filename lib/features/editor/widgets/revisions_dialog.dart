import 'package:flutter/material.dart';
import '../../../core/utilities/date_formatter.dart';
import '../../notes/models/note_revision_model.dart';
import '../../notes/repositories/notes_repository.dart';

/// Modal dialog displaying revision snapshots and allowing restoration.
class RevisionsDialog extends StatefulWidget {
  final String noteId;
  final ValueChanged<NoteRevisionModel> onRestore;

  const RevisionsDialog({
    super.key,
    required this.noteId,
    required this.onRestore,
  });

  @override
  State<RevisionsDialog> createState() => _RevisionsDialogState();
}

class _RevisionsDialogState extends State<RevisionsDialog> {
  final NotesRepository _repository = NotesRepository();
  List<NoteRevisionModel> _revisions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRevisions();
  }

  Future<void> _loadRevisions() async {
    final list = await _repository.getRevisions(widget.noteId);
    if (mounted) {
      setState(() {
        _revisions = list;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.history_rounded),
          SizedBox(width: 8),
          Text('Version History'),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 380,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _revisions.isEmpty
            ? const Center(child: Text('No revision snapshots recorded yet.'))
            : ListView.separated(
                itemCount: _revisions.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final rev = _revisions[index];
                  return ListTile(
                    title: Text(
                      rev.title.isEmpty ? 'Untitled' : rev.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(DateFormatter.formatFullDate(rev.createdAt)),
                        const SizedBox(height: 4),
                        Text(
                          rev.content,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    trailing: OutlinedButton(
                      onPressed: () {
                        widget.onRestore(rev);
                        Navigator.of(context).pop();
                      },
                      child: const Text('Restore'),
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
