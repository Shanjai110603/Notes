import 'package:flutter/material.dart';
import '../../features/notes/models/tag_model.dart';

/// Tag chip display component.
class TagChip extends StatelessWidget {
  final TagModel tag;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool isSelected;

  const TagChip({
    super.key,
    required this.tag,
    this.onTap,
    this.onDelete,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 6, bottom: 4),
      child: FilterChip(
        label: Text('#${tag.name}'),
        selected: isSelected,
        onSelected: onTap != null ? (_) => onTap!() : null,
        onDeleted: onDelete,
        visualDensity: VisualDensity.compact,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
        backgroundColor: theme.colorScheme.surfaceContainerHighest.withAlpha(
          120,
        ),
        selectedColor: theme.colorScheme.primaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isSelected
                ? theme.colorScheme.primary.withAlpha(100)
                : theme.colorScheme.outline.withAlpha(60),
            width: 0.8,
          ),
        ),
      ),
    );
  }
}
