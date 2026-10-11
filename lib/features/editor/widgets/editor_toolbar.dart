import 'package:flutter/material.dart';

/// Formatting toolbar providing quick-tap visual rich formatting insertions.
class EditorToolbar extends StatelessWidget {
  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onStrikethrough;
  final VoidCallback onHighlight;
  final VoidCallback onHeading;
  final ValueChanged<String>? onFormatStyle;
  final VoidCallback onBulletList;
  final VoidCallback onChecklist;
  final VoidCallback onQuote;
  final VoidCallback onCode;
  final VoidCallback onTable;
  final VoidCallback onLink;
  final VoidCallback onDrawing;
  final VoidCallback onAudio;
  final VoidCallback onColor;
  final VoidCallback onTag;
  final VoidCallback onFontSize;
  final VoidCallback onReminder;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback? onSlashCommand;
  final VoidCallback? onCallout;
  final bool canUndo;
  final bool canRedo;

  const EditorToolbar({
    super.key,
    required this.onBold,
    required this.onItalic,
    required this.onStrikethrough,
    required this.onHighlight,
    required this.onHeading,
    this.onFormatStyle,
    required this.onBulletList,
    required this.onChecklist,
    required this.onQuote,
    required this.onCode,
    required this.onTable,
    required this.onLink,
    required this.onDrawing,
    required this.onAudio,
    required this.onColor,
    required this.onTag,
    required this.onFontSize,
    required this.onReminder,
    required this.onUndo,
    required this.onRedo,
    this.onSlashCommand,
    this.onCallout,
    this.canUndo = false,
    this.canRedo = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withAlpha(50),
            width: 1,
          ),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          // 1. Visual Text Style Dropdown (No markdown syntax labels)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: PopupMenuButton<String>(
              tooltip: 'Text Style',
              onSelected: (val) {
                if (onFormatStyle != null) {
                  onFormatStyle!(val);
                } else if (val == 'h2') {
                  onHeading();
                } else if (val == 'checklist') {
                  onChecklist();
                } else if (val == 'bullet') {
                  onBulletList();
                } else if (val == 'quote') {
                  onQuote();
                } else if (val == 'code') {
                  onCode();
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'h1',
                  child: Row(
                    children: [
                      Icon(Icons.title_rounded, size: 20),
                      SizedBox(width: 10),
                      Text(
                        'Title',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'h2',
                  child: Row(
                    children: [
                      Icon(Icons.title_rounded, size: 18),
                      SizedBox(width: 10),
                      Text(
                        'Heading',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'h3',
                  child: Row(
                    children: [
                      Icon(Icons.title_rounded, size: 16),
                      SizedBox(width: 10),
                      Text(
                        'Subheading',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'body',
                  child: Row(
                    children: [
                      Icon(Icons.text_format_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Body Text'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'checklist',
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_box_outlined,
                        size: 18,
                        color: Colors.blue,
                      ),
                      SizedBox(width: 10),
                      Text('Checklist'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'bullet',
                  child: Row(
                    children: [
                      Icon(Icons.format_list_bulleted_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Bullet List'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'numbered',
                  child: Row(
                    children: [
                      Icon(Icons.format_list_numbered_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Numbered List'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'quote',
                  child: Row(
                    children: [
                      Icon(Icons.format_quote_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Quote Block'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'code',
                  child: Row(
                    children: [
                      Icon(Icons.code_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Code Snippet'),
                    ],
                  ),
                ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withAlpha(
                    160,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.outline.withAlpha(70),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.format_size_rounded,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Style',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_drop_down_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),

          // 2. Bold
          IconButton(
            icon: const Icon(Icons.format_bold_rounded, size: 21),
            onPressed: onBold,
            tooltip: 'Bold',
          ),

          // 3. Italic
          IconButton(
            icon: const Icon(Icons.format_italic_rounded, size: 21),
            onPressed: onItalic,
            tooltip: 'Italic',
          ),

          // 4. Strikethrough
          IconButton(
            icon: const Icon(Icons.format_strikethrough_rounded, size: 20),
            onPressed: onStrikethrough,
            tooltip: 'Strikethrough',
          ),

          // 5. Checklist Task
          IconButton(
            icon: const Icon(
              Icons.check_box_outlined,
              size: 20,
              color: Colors.blue,
            ),
            onPressed: onChecklist,
            tooltip: 'Checklist',
          ),

          // 6. Bullet List
          IconButton(
            icon: const Icon(Icons.format_list_bulleted_rounded, size: 20),
            onPressed: onBulletList,
            tooltip: 'Bullet List',
          ),

          // 7. Highlight
          IconButton(
            icon: const Icon(Icons.border_color_rounded, size: 19),
            onPressed: onHighlight,
            tooltip: 'Highlight',
          ),

          // 8. Block Commands (/)
          if (onSlashCommand != null)
            IconButton(
              icon: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '/',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              onPressed: onSlashCommand,
              tooltip: 'Block Commands',
            ),

          // 9. Callout Box
          if (onCallout != null)
            IconButton(
              icon: const Icon(Icons.info_outline_rounded, size: 20),
              onPressed: onCallout,
              tooltip: 'Callout Box',
            ),

          const VerticalDivider(width: 16, indent: 8, endIndent: 8),

          // 10. Undo / Redo
          IconButton(
            icon: const Icon(Icons.undo_rounded, size: 20),
            onPressed: canUndo ? onUndo : null,
            tooltip: 'Undo',
          ),
          IconButton(
            icon: const Icon(Icons.redo_rounded, size: 20),
            onPressed: canRedo ? onRedo : null,
            tooltip: 'Redo',
          ),

          const VerticalDivider(width: 16, indent: 8, endIndent: 8),

          // 11. Links & Tables
          IconButton(
            icon: const Icon(Icons.link_rounded, size: 20),
            onPressed: onLink,
            tooltip: 'Link Note',
          ),
          IconButton(
            icon: const Icon(Icons.table_chart_outlined, size: 20),
            onPressed: onTable,
            tooltip: 'Insert Table',
          ),

          // 12. Rich Media & Tools
          IconButton(
            icon: const Icon(
              Icons.draw_rounded,
              size: 20,
              color: Colors.deepPurple,
            ),
            onPressed: onDrawing,
            tooltip: 'Sketch & Draw',
          ),
          IconButton(
            icon: const Icon(Icons.mic_rounded, size: 20, color: Colors.red),
            onPressed: onAudio,
            tooltip: 'Record Voice Memo',
          ),
          IconButton(
            icon: const Icon(
              Icons.alarm_add_rounded,
              size: 20,
              color: Colors.amber,
            ),
            onPressed: onReminder,
            tooltip: 'Schedule Reminder',
          ),
          IconButton(
            icon: const Icon(Icons.palette_outlined, size: 20),
            onPressed: onColor,
            tooltip: 'Note Color',
          ),
          IconButton(
            icon: const Icon(Icons.text_increase_rounded, size: 20),
            onPressed: onFontSize,
            tooltip: 'Font Size',
          ),
          IconButton(
            icon: const Icon(Icons.tag_rounded, size: 20),
            onPressed: onTag,
            tooltip: 'Add Tag',
          ),
        ],
      ),
    );
  }
}
