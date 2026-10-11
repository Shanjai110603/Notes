/// Hierarchical folder model supporting nested sub-folders.
class FolderModel {
  final String id;
  final String name;
  final String? parentId;
  final String? color;
  final String? icon;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int noteCount;

  const FolderModel({
    required this.id,
    required this.name,
    this.parentId,
    this.color,
    this.icon,
    required this.createdAt,
    required this.updatedAt,
    this.noteCount = 0,
  });

  FolderModel copyWith({
    String? id,
    String? name,
    String? parentId,
    String? color,
    String? icon,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? noteCount,
  }) {
    return FolderModel(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      noteCount: noteCount ?? this.noteCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'parent_id': parentId,
      'color': color,
      'icon': icon,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory FolderModel.fromMap(Map<String, dynamic> map, {int noteCount = 0}) {
    return FolderModel(
      id: map['id'] as String,
      name: map['name'] as String,
      parentId: map['parent_id'] as String?,
      color: map['color'] as String?,
      icon: map['icon'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      noteCount: noteCount,
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory FolderModel.fromJson(Map<String, dynamic> json) =>
      FolderModel.fromMap(json);
}
