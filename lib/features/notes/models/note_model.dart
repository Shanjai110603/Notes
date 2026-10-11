import 'checklist_item_model.dart';
import 'tag_model.dart';
import 'attachment_model.dart';

/// Core Note entity with support for plain text, rich text/markdown,
/// checklists, encrypted vault status, soft deletion, and pinning.
class NoteModel {
  final String id;
  final String title;
  final String content;
  final String? folderId;
  final bool isPinned;
  final bool isArchived;
  final bool isTrashed;
  final DateTime? trashedAt;
  final String colorId;
  final bool isVault;
  final String? vaultSalt;
  final String? vaultIv;
  final bool isChecklist;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined/populated data (optional)
  final List<TagModel> tags;
  final List<ChecklistItemModel> checklistItems;
  final List<AttachmentModel> attachments;

  const NoteModel({
    required this.id,
    required this.title,
    required this.content,
    this.folderId,
    this.isPinned = false,
    this.isArchived = false,
    this.isTrashed = false,
    this.trashedAt,
    this.colorId = 'default',
    this.isVault = false,
    this.vaultSalt,
    this.vaultIv,
    this.isChecklist = false,
    required this.createdAt,
    required this.updatedAt,
    this.tags = const [],
    this.checklistItems = const [],
    this.attachments = const [],
  });

  NoteModel copyWith({
    String? id,
    String? title,
    String? content,
    String? folderId,
    bool? isPinned,
    bool? isArchived,
    bool? isTrashed,
    DateTime? trashedAt,
    String? colorId,
    bool? isVault,
    String? vaultSalt,
    String? vaultIv,
    bool? isChecklist,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<TagModel>? tags,
    List<ChecklistItemModel>? checklistItems,
    List<AttachmentModel>? attachments,
  }) {
    return NoteModel(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      folderId: folderId ?? this.folderId,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      isTrashed: isTrashed ?? this.isTrashed,
      trashedAt: trashedAt ?? this.trashedAt,
      colorId: colorId ?? this.colorId,
      isVault: isVault ?? this.isVault,
      vaultSalt: vaultSalt ?? this.vaultSalt,
      vaultIv: vaultIv ?? this.vaultIv,
      isChecklist: isChecklist ?? this.isChecklist,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      tags: tags ?? this.tags,
      checklistItems: checklistItems ?? this.checklistItems,
      attachments: attachments ?? this.attachments,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'folder_id': folderId,
      'is_pinned': isPinned ? 1 : 0,
      'is_archived': isArchived ? 1 : 0,
      'is_trashed': isTrashed ? 1 : 0,
      'trashed_at': trashedAt?.millisecondsSinceEpoch,
      'color_id': colorId,
      'is_vault': isVault ? 1 : 0,
      'vault_salt': vaultSalt,
      'vault_iv': vaultIv,
      'is_checklist': isChecklist ? 1 : 0,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory NoteModel.fromMap(
    Map<String, dynamic> map, {
    List<TagModel> tags = const [],
    List<ChecklistItemModel> checklistItems = const [],
    List<AttachmentModel> attachments = const [],
  }) {
    return NoteModel(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      folderId: map['folder_id'] as String?,
      isPinned: (map['is_pinned'] as int?) == 1,
      isArchived: (map['is_archived'] as int?) == 1,
      isTrashed: (map['is_trashed'] as int?) == 1,
      trashedAt: map['trashed_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['trashed_at'] as int)
          : null,
      colorId: (map['color_id'] as String?) ?? 'default',
      isVault: (map['is_vault'] as int?) == 1,
      vaultSalt: map['vault_salt'] as String?,
      vaultIv: map['vault_iv'] as String?,
      isChecklist: (map['is_checklist'] as int?) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      tags: tags,
      checklistItems: checklistItems,
      attachments: attachments,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      ...toMap(),
      'tags': tags.map((t) => t.toJson()).toList(),
      'checklist_items': checklistItems.map((c) => c.toJson()).toList(),
      'attachments': attachments.map((a) => a.toJson()).toList(),
    };
  }

  factory NoteModel.fromJson(Map<String, dynamic> json) {
    final tags =
        (json['tags'] as List<dynamic>?)
            ?.map((e) => TagModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList() ??
        const [];
    final checklist =
        (json['checklist_items'] as List<dynamic>?)
            ?.map(
              (e) => ChecklistItemModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList() ??
        const [];
    final attachments =
        (json['attachments'] as List<dynamic>?)
            ?.map(
              (e) =>
                  AttachmentModel.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList() ??
        const [];
    return NoteModel.fromMap(
      json,
      tags: tags,
      checklistItems: checklist,
      attachments: attachments,
    );
  }
}
