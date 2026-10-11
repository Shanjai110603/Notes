/// Reminder metadata associated with a note.
class ReminderModel {
  final String id;
  final String noteId;
  final DateTime reminderTime;
  final bool isCompleted;
  final String repeatInterval; // 'none', 'daily', 'weekly', 'monthly'
  final DateTime createdAt;

  const ReminderModel({
    required this.id,
    required this.noteId,
    required this.reminderTime,
    this.isCompleted = false,
    this.repeatInterval = 'none',
    required this.createdAt,
  });

  ReminderModel copyWith({
    String? id,
    String? noteId,
    DateTime? reminderTime,
    bool? isCompleted,
    String? repeatInterval,
    DateTime? createdAt,
  }) {
    return ReminderModel(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      reminderTime: reminderTime ?? this.reminderTime,
      isCompleted: isCompleted ?? this.isCompleted,
      repeatInterval: repeatInterval ?? this.repeatInterval,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'note_id': noteId,
      'reminder_time': reminderTime.millisecondsSinceEpoch,
      'is_completed': isCompleted ? 1 : 0,
      'repeat_interval': repeatInterval,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory ReminderModel.fromMap(Map<String, dynamic> map) {
    return ReminderModel(
      id: map['id'] as String,
      noteId: (map['note_id'] as String?) ?? '',
      reminderTime: DateTime.fromMillisecondsSinceEpoch(
        map['reminder_time'] as int,
      ),
      isCompleted: (map['is_completed'] as int?) == 1,
      repeatInterval: (map['repeat_interval'] as String?) ?? 'none',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory ReminderModel.fromJson(Map<String, dynamic> json) =>
      ReminderModel.fromMap(json);
}
