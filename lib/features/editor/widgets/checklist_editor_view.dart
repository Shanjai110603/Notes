import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../notes/models/checklist_item_model.dart';

/// Interactive checklist editor supporting adding, toggling, editing, and reordering items.
class ChecklistEditorView extends StatefulWidget {
  final List<ChecklistItemModel> items;
  final ValueChanged<List<ChecklistItemModel>> onChanged;

  const ChecklistEditorView({
    super.key,
    required this.items,
    required this.onChanged,
  });

  @override
  State<ChecklistEditorView> createState() => _ChecklistEditorViewState();
}

class _ChecklistEditorViewState extends State<ChecklistEditorView> {
  final TextEditingController _addItemController = TextEditingController();
  final FocusNode _addItemFocus = FocusNode();

  void _addItem() {
    final text = _addItemController.text.trim();
    if (text.isEmpty) return;

    final newItem = ChecklistItemModel(
      id: const Uuid().v4(),
      noteId: '',
      title: text,
      isCompleted: false,
      sortOrder: widget.items.length,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<ChecklistItemModel>.from(widget.items)..add(newItem);
    widget.onChanged(updated);
    _addItemController.clear();
    _addItemFocus.requestFocus();
  }

  void _toggleItem(int index) {
    final updated = List<ChecklistItemModel>.from(widget.items);
    final current = updated[index];
    updated[index] = current.copyWith(
      isCompleted: !current.isCompleted,
      updatedAt: DateTime.now(),
    );
    widget.onChanged(updated);
  }

  void _updateItemTitle(int index, String newTitle) {
    final updated = List<ChecklistItemModel>.from(widget.items);
    updated[index] = updated[index].copyWith(
      title: newTitle,
      updatedAt: DateTime.now(),
    );
    widget.onChanged(updated);
  }

  void _deleteItem(int index) {
    final updated = List<ChecklistItemModel>.from(widget.items)
      ..removeAt(index);
    widget.onChanged(updated);
  }

  @override
  void dispose() {
    _addItemController.dispose();
    _addItemFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.items.length;
    final completed = widget.items.where((i) => i.isCompleted).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Task Progress Bar Header
        if (total > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$completed of $total tasks completed',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${total == 0 ? 0 : ((completed / total) * 100).toInt()}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : (completed / total),
                    backgroundColor: theme.colorScheme.outline.withAlpha(40),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary,
                    ),
                    minHeight: 5,
                  ),
                ),
              ],
            ),
          ),

        // 2. Add New Task Input Field
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.colorScheme.outline.withAlpha(60),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(
                  Icons.add_task_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _addItemController,
                    focusNode: _addItemFocus,
                    decoration: const InputDecoration(
                      hintText: 'Add a new checklist task...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addItem(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_upward_rounded),
                  tooltip: 'Add Task',
                  color: theme.colorScheme.primary,
                  onPressed: _addItem,
                ),
              ],
            ),
          ),
        ),

        // 3. Interactive Reorderable Checklist Items
        if (widget.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No checklist items yet.\nType above to add your first task.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant.withAlpha(160),
                ),
              ),
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.items.length,
            onReorder: (oldIndex, newIndex) {
              final updated = List<ChecklistItemModel>.from(widget.items);
              if (oldIndex < newIndex) {
                newIndex -= 1;
              }
              final item = updated.removeAt(oldIndex);
              updated.insert(newIndex, item);
              widget.onChanged(updated);
            },
            itemBuilder: (context, index) {
              final item = widget.items[index];
              return Container(
                key: ValueKey(item.id),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: item.isCompleted
                      ? theme.colorScheme.surfaceContainerHighest.withAlpha(40)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _toggleItem(index),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        item.isCompleted
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 24,
                        color: item.isCompleted
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline,
                      ),
                    ),
                  ),
                  title: TextFormField(
                    key: ValueKey('title_${item.id}'),
                    initialValue: item.title,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      decoration: item.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                      color: item.isCompleted
                          ? theme.colorScheme.onSurface.withAlpha(110)
                          : theme.colorScheme.onSurface,
                    ),
                    onChanged: (val) => _updateItemTitle(index, val),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        tooltip: 'Delete Task',
                        color: theme.colorScheme.onSurfaceVariant.withAlpha(
                          150,
                        ),
                        onPressed: () => _deleteItem(index),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            Icons.drag_indicator_rounded,
                            size: 20,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
