/// Tag model for multi-dimensional categorization.
class TagModel {
  final String id;
  final String name;
  final DateTime createdAt;
  final int noteCount;

  const TagModel({
    required this.id,
    required this.name,
    required this.createdAt,
    this.noteCount = 0,
  });

  TagModel copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    int? noteCount,
  }) {
    return TagModel(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      noteCount: noteCount ?? this.noteCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory TagModel.fromMap(Map<String, dynamic> map, {int noteCount = 0}) {
    return TagModel(
      id: map['id'] as String,
      name: map['name'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      noteCount: noteCount,
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory TagModel.fromJson(Map<String, dynamic> json) =>
      TagModel.fromMap(json);
}
