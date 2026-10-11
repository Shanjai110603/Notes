import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../core/utilities/date_formatter.dart';
import '../../core/utilities/markdown_helper.dart';
import '../../features/notes/models/note_model.dart';
import 'tag_chip.dart';

/// Card component blending Google Keep's colorful pastel cards,
/// Notion's typographic clarity, and Samsung Notes' One UI rounded squircles.
class NoteCard extends StatelessWidget {
  final NoteModel note;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onPinToggle;
  final VoidCallback? onArchiveToggle;
  final VoidCallback? onDelete;
  final bool isSelected;
  final bool isMultiSelectMode;

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    this.onLongPress,
    this.onPinToggle,
    this.onArchiveToggle,
    this.onDelete,
    this.isSelected = false,
    this.isMultiSelectMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final noteBgColor = AppColors.getNoteColor(note.colorId, isDark);
    final hasCustomColor = noteBgColor != Colors.transparent;

    // Determine card background and border
    final cardColor = hasCustomColor ? noteBgColor : theme.colorScheme.surface;
    final borderColor = isSelected
        ? theme.colorScheme.primary
        : (hasCustomColor
              ? Colors.transparent
              : theme.colorScheme.outline.withAlpha(45));

    return Card(
      color: cardColor,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20), // Samsung One UI squircle
        side: BorderSide(color: borderColor, width: isSelected ? 2.5 : 1.0),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Row: Vault badge, Title, and Pin / Selection indicator
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (note.isVault) ...[
                    Container(
                      padding: const EdgeInsets.all(4),
                      margin: const EdgeInsets.only(right: 6, top: 1),
                      decoration: BoxDecoration(
                        color: Colors.green.withAlpha(30),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lock_rounded,
                        size: 13,
                        color: Colors.green,
                      ),
                    ),
                  ],
                  Expanded(
                    child: Text(
                      note.title.isEmpty ? 'Untitled' : note.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: note.title.isEmpty
                            ? theme.colorScheme.onSurface.withAlpha(120)
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (isMultiSelectMode) ...[
                    const SizedBox(width: 6),
                    Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: isSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface.withAlpha(120),
                    ),
                  ] else if (onPinToggle != null) ...[
                    GestureDetector(
                      onTap: onPinToggle,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 4),
                        child: Icon(
                          note.isPinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          size: 18,
                          color: note.isPinned
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface.withAlpha(90),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),

              // Content snippet or Checklist preview
              if (note.isVault) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: theme.colorScheme.primary.withAlpha(180),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Encrypted Content',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (note.isChecklist &&
                  note.checklistItems.isNotEmpty) ...[
                _buildChecklistPreview(theme),
              ] else if (note.content.isNotEmpty) ...[
                Builder(
                  builder: (context) {
                    final cleanContent = MarkdownHelper.cleanPreviewText(
                      note.content,
                    );
                    if (cleanContent.isEmpty) return const SizedBox.shrink();
                    return Text(
                      cleanContent,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withAlpha(190),
                        height: 1.45,
                        fontSize: 13.5,
                      ),
                    );
                  },
                ),
              ],

              // Badges for Media, Voice Memo, Sketch, and Checklists
              if (!note.isVault) ...[
                const SizedBox(height: 6),
                _buildMediaAndFeatureBadges(theme),
              ],

              // Tags row
              if (note.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: note.tags
                      .take(3)
                      .map((t) => TagChip(tag: t))
                      .toList(),
                ),
              ],

              const SizedBox(height: 10),

              // Footer: Date and Attachments badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    DateFormatter.formatNoteDate(note.updatedAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant.withAlpha(140),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (note.attachments.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withAlpha(120),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.attach_file_rounded,
                            size: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${note.attachments.length}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaAndFeatureBadges(ThemeData theme) {
    final badges = <Widget>[];

    // Checklist progress badge if not in checklist mode
    if (note.checklistItems.isNotEmpty && !note.isChecklist) {
      final total = note.checklistItems.length;
      final completed = note.checklistItems.where((i) => i.isCompleted).length;
      badges.add(
        _buildPillBadge(
          icon: Icons.checklist_rounded,
          label: '$completed/$total done',
          color: theme.colorScheme.primary,
        ),
      );
    }

    // Voice memo badge
    final hasAudio =
        note.attachments.any((a) => a.mimeType.startsWith('audio/')) ||
        note.content.contains('🎙️');
    if (hasAudio) {
      badges.add(
        _buildPillBadge(
          icon: Icons.mic_rounded,
          label: 'Voice Note',
          color: Colors.red.shade400,
        ),
      );
    }

    // Sketch badge
    final hasDrawing =
        note.attachments.any(
          (a) =>
              a.filename.contains('sketch_') || a.filename.contains('drawing_'),
        ) ||
        note.content.contains('🎨');
    if (hasDrawing) {
      badges.add(
        _buildPillBadge(
          icon: Icons.brush_rounded,
          label: 'Drawing',
          color: Colors.deepPurple.shade400,
        ),
      );
    }

    // Daily Note badge
    if (note.title.startsWith('Daily Note -') ||
        note.title.startsWith('Daily Note (')) {
      badges.add(
        _buildPillBadge(
          icon: Icons.calendar_today_rounded,
          label: 'Daily Log',
          color: Colors.teal.shade400,
        ),
      );
    }

    if (badges.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(spacing: 6, runSpacing: 4, children: badges),
    );
  }

  Widget _buildPillBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(50), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistPreview(ThemeData theme) {
    final total = note.checklistItems.length;
    final completed = note.checklistItems.where((i) => i.isCompleted).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...note.checklistItems.take(3).map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(
                  item.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 15,
                  color: item.isCompleted
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface.withAlpha(120),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      decoration: item.isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      color: item.isCompleted
                          ? theme.colorScheme.onSurface.withAlpha(110)
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              '$completed of $total done',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : completed / total,
                  backgroundColor: theme.colorScheme.outline.withAlpha(30),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    theme.colorScheme.primary,
                  ),
                  minHeight: 4,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
