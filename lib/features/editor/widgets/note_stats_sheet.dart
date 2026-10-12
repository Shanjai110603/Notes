import 'package:flutter/material.dart';
import '../../notes/models/note_model.dart';
import '../../../core/utilities/date_formatter.dart';

/// Note Statistics & Reading Time bottom sheet — inspired by Obsidian, Bear, and Notion.
/// Provides live metrics on document length, word density, checklists, and reading pace.
class NoteStatsSheet extends StatelessWidget {
  final NoteModel note;
  final String currentContent;

  const NoteStatsSheet({
    super.key,
    required this.note,
    required this.currentContent,
  });

  static void show(
    BuildContext context, {
    required NoteModel note,
    required String content,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => NoteStatsSheet(note: note, currentContent: content),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = currentContent;

    // Metrics calculations
    final charCount = text.length;
    final charCountNoSpaces = text.replaceAll(RegExp(r'\s+'), '').length;
    final words = text.trim().isEmpty
        ? 0
        : text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final lines = text.isEmpty ? 0 : text.split('\n').length;
    final paragraphs = text.isEmpty
        ? 0
        : text
              .split(RegExp(r'\n{2,}'))
              .where((p) => p.trim().isNotEmpty)
              .length;

    // Reading & speaking pace
    final readingMinutes = (words / 200).ceil();
    final speakingMinutes = (words / 130).ceil();

    final totalChecks = note.checklistItems.length;
    final completedChecks = note.checklistItems
        .where((i) => i.isCompleted)
        .length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Center drag handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant.withAlpha(70),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            Row(
              children: [
                Icon(
                  Icons.analytics_outlined,
                  color: theme.colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  'Note Statistics',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Key metric tiles grid
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    theme,
                    label: 'Words',
                    value: '$words',
                    icon: Icons.text_fields_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    theme,
                    label: 'Characters',
                    value: '$charCount',
                    icon: Icons.title_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    theme,
                    label: 'Reading Time',
                    value: readingMinutes == 0
                        ? '< 1 min'
                        : '$readingMinutes min',
                    icon: Icons.timer_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Detailed Breakdown
            _buildDetailRow('Characters (no spaces)', '$charCountNoSpaces'),
            const Divider(height: 12),
            _buildDetailRow(
              'Lines / Paragraphs',
              '$lines lines • $paragraphs paragraphs',
            ),
            const Divider(height: 12),
            _buildDetailRow(
              'Speaking Time (~130 wpm)',
              speakingMinutes == 0 ? '< 1 min' : '$speakingMinutes min',
            ),
            if (totalChecks > 0) ...[
              const Divider(height: 12),
              _buildDetailRow(
                'Tasks & Checklist',
                '$completedChecks of $totalChecks completed (${(completedChecks / totalChecks * 100).round()}%)',
              ),
            ],
            const Divider(height: 12),
            _buildDetailRow(
              'Last Modified',
              DateFormatter.formatFullDate(note.updatedAt),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile(
    ThemeData theme, {
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(100),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline.withAlpha(40)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 13, color: Colors.grey)),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
