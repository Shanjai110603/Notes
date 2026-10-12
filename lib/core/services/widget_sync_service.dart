import 'dart:convert';
import '../security/security_service.dart';
import '../utilities/date_formatter.dart';
import '../utilities/markdown_helper.dart';
import '../../features/notes/models/note_model.dart';

/// Synchronizes non-vault note summaries with native Android home screen widgets.
class WidgetSyncService {
  /// Transforms the latest notes into a lightweight JSON payload and pushes to Android widgets.
  static Future<void> sync(List<NoteModel> notes) async {
    try {
      // Exclude vault-locked notes to maintain zero-knowledge privacy
      final syncable = notes.where((n) => !n.isVault).take(10).toList();

      final data = syncable.map((note) {
        String snippet;
        if (note.isChecklist && note.checklistItems.isNotEmpty) {
          snippet = note.checklistItems
              .take(3)
              .map((i) => '${i.isCompleted ? "☑" : "☐"} ${i.title}')
              .join(' • ');
        } else {
          snippet = MarkdownHelper.cleanPreviewText(note.content);
        }

        return {
          'id': note.id,
          'title': note.title.isEmpty ? 'Untitled Note' : note.title,
          'snippet': snippet.isEmpty ? 'No text' : snippet,
          'date': DateFormatter.formatDate(note.updatedAt),
          'isPinned': note.isPinned,
        };
      }).toList();

      final jsonStr = jsonEncode(data);
      await SecurityService.updateWidgetData(jsonStr);
    } catch (_) {
      // Silent error handler ensuring widget sync failures never impact app execution
    }
  }
}
