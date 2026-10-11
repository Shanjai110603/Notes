/// Checklist item associated with a note.
class ChecklistItemModel {
  final String id;
  final String noteId;
  final String title;
  final bool isCompleted;
  final int sortOrder;
  final DateTime? dueDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ChecklistItemModel({
    required this.id,
    required this.noteId,
    required this.title,
    this.isCompleted = false,
    this.sortOrder = 0,
    this.dueDate,
    required this.createdAt,
    required this.updatedAt,
  });

  ChecklistItemModel copyWith({
    String? id,
    String? noteId,
    String? title,
    bool? isCompleted,
    int? sortOrder,
    DateTime? dueDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChecklistItemModel(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      sortOrder: sortOrder ?? this.sortOrder,
      dueDate: dueDate ?? this.dueDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'note_id': noteId,
      'title': title,
      'is_completed': isCompleted ? 1 : 0,
      'sort_order': sortOrder,
      'due_date': dueDate?.millisecondsSinceEpoch,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory ChecklistItemModel.fromMap(Map<String, dynamic> map) {
    return ChecklistItemModel(
      id: map['id'] as String,
      noteId: (map['note_id'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      isCompleted: (map['is_completed'] as int?) == 1,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      dueDate: map['due_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['due_date'] as int)
          : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory ChecklistItemModel.fromJson(Map<String, dynamic> json) =>
      ChecklistItemModel.fromMap(json);
}
