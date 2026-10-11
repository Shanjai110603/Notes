import 'package:flutter/material.dart';

/// Represents a parsed heading within a document for table-of-contents navigation.
class OutlineHeading {
  final String title;
  final int level; // 1 = H1, 2 = H2, 3 = H3, etc.
  final int offset;

  const OutlineHeading({
    required this.title,
    required this.level,
    required this.offset,
  });
}

/// Helper to parse headings (#, ##, ###) from markdown text without leaking raw syntax symbols.
List<OutlineHeading> parseOutlineHeadings(String text) {
  final headings = <OutlineHeading>[];
  if (text.isEmpty) return headings;

  final lines = text.split(RegExp(r'\r?\n'));
  int currentOffset = 0;

  for (final rawLine in lines) {
    final trimmed = rawLine.trim();
    final match = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);

    if (match != null) {
      final level = match.group(1)!.length;
      final rawTitle = match.group(2)!.trim();
      // Remove any inline markdown formatting like bold/italic for a pure visual title
      final cleanTitle = rawTitle.replaceAll(RegExp(r'[\*_~`=]'), '').trim();

      if (cleanTitle.isNotEmpty) {
        headings.add(
          OutlineHeading(
            title: cleanTitle,
            level: level,
            offset: currentOffset,
          ),
        );
      }
    }
    // Length of the original line plus the newline character
    currentOffset += rawLine.length + 1;
  }

  return headings;
}

/// Modal bottom sheet displaying the document's interactive visual outline hierarchy
/// with collapsible/foldable subsections and jump-to-section navigation.
class DocumentOutlineSheet extends StatefulWidget {
  final String content;
  final ValueChanged<OutlineHeading> onHeadingSelected;

  const DocumentOutlineSheet({
    super.key,
    required this.content,
    required this.onHeadingSelected,
  });

  @override
  State<DocumentOutlineSheet> createState() => _DocumentOutlineSheetState();
}

class _DocumentOutlineSheetState extends State<DocumentOutlineSheet> {
  final Set<int> _collapsedIndices = {};

  bool _isItemVisible(List<OutlineHeading> headings, int index) {
    // Check if any ancestor parent heading covering this item is collapsed
    for (int i = index - 1; i >= 0; i--) {
      final prev = headings[i];
      if (prev.level < headings[index].level) {
        if (_collapsedIndices.contains(i)) {
          return false;
        }
      }
    }
    return true;
  }

  bool _hasChildren(List<OutlineHeading> headings, int index) {
    if (index >= headings.length - 1) return false;
    return headings[index + 1].level > headings[index].level;
  }

  void _toggleCollapse(int index) {
    setState(() {
      if (_collapsedIndices.contains(index)) {
        _collapsedIndices.remove(index);
      } else {
        _collapsedIndices.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headings = parseOutlineHeadings(widget.content);

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.70,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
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
            const SizedBox(height: 12),

            // Header Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.toc_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Document Outline',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          headings.isEmpty
                              ? 'No headings detected'
                              : '${headings.length} ${headings.length == 1 ? 'section' : 'sections'} • Tap chevron to fold',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (headings.isNotEmpty && _collapsedIndices.isNotEmpty)
                    TextButton(
                      onPressed: () =>
                          setState(() => _collapsedIndices.clear()),
                      child: const Text('Expand All'),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(),

            // Headings List or Empty State
            if (headings.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.format_list_bulleted_rounded,
                      size: 44,
                      color: theme.colorScheme.outline.withAlpha(120),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No Headings Found',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Select Title, Heading, or Subheading from the editor style menu to build an interactive collapsible document outline.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: headings.length,
                  separatorBuilder: (context, index) {
                    if (!_isItemVisible(headings, index)) {
                      return const SizedBox.shrink();
                    }
                    return const Divider(height: 1, indent: 56);
                  },
                  itemBuilder: (context, index) {
                    if (!_isItemVisible(headings, index)) {
                      return const SizedBox.shrink();
                    }
                    final h = headings[index];
                    final hasKids = _hasChildren(headings, index);
                    final isCollapsed = _collapsedIndices.contains(index);
                    return _buildHeadingTile(
                      context: context,
                      theme: theme,
                      heading: h,
                      hasChildren: hasKids,
                      isCollapsed: isCollapsed,
                      onToggleCollapse: () => _toggleCollapse(index),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeadingTile({
    required BuildContext context,
    required ThemeData theme,
    required OutlineHeading heading,
    required bool hasChildren,
    required bool isCollapsed,
    required VoidCallback onToggleCollapse,
  }) {
    // Indentation based on heading level
    final double indent = switch (heading.level) {
      1 => 0,
      2 => 18,
      _ => 36,
    };

    final badgeLabel = switch (heading.level) {
      1 => 'H1',
      2 => 'H2',
      _ => 'H3',
    };

    final titleStyle = switch (heading.level) {
      1 => theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.bold,
        color: theme.colorScheme.onSurface,
      ),
      2 => theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.onSurface,
      ),
      _ => theme.textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.normal,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    };

    return InkWell(
      onTap: () {
        Navigator.pop(context);
        widget.onHeadingSelected(heading);
      },
      child: Padding(
        padding: EdgeInsets.only(
          left: 14.0 + indent,
          right: 14.0,
          top: 8.0,
          bottom: 8.0,
        ),
        child: Row(
          children: [
            // Collapse/Expand chevron if this heading has child subheadings
            if (hasChildren)
              GestureDetector(
                onTap: onToggleCollapse,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: AnimatedRotation(
                    turns: isCollapsed ? -0.25 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              )
            else
              const SizedBox(width: 26),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: heading.level == 1
                    ? theme.colorScheme.primaryContainer
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badgeLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: heading.level == 1
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                heading.title,
                style: titleStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 13,
              color: theme.colorScheme.outline.withAlpha(120),
            ),
          ],
        ),
      ),
    );
  }
}
