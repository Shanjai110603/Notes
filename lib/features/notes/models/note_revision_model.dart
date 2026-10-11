/// Version snapshot for note history and rollback recovery.
class NoteRevisionModel {
  final String id;
  final String noteId;
  final String title;
  final String content;
  final DateTime createdAt;

  const NoteRevisionModel({
    required this.id,
    required this.noteId,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'note_id': noteId,
      'title': title,
      'content': content,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory NoteRevisionModel.fromMap(Map<String, dynamic> map) {
    return NoteRevisionModel(
      id: map['id'] as String,
      noteId: (map['note_id'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory NoteRevisionModel.fromJson(Map<String, dynamic> json) =>
      NoteRevisionModel.fromMap(json);
}
