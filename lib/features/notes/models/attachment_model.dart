/// Attachment metadata representation stored in app-private storage.
class AttachmentModel {
  final String id;
  final String noteId;
  final String filename;
  final String filePath; // Relative to app attachments directory
  final int fileSize;
  final String mimeType;
  final int? durationMs;
  final DateTime createdAt;

  const AttachmentModel({
    required this.id,
    required this.noteId,
    required this.filename,
    required this.filePath,
    required this.fileSize,
    required this.mimeType,
    this.durationMs,
    required this.createdAt,
  });

  bool get isImage =>
      mimeType.startsWith('image/') ||
      filename.toLowerCase().endsWith('.png') ||
      filename.toLowerCase().endsWith('.jpg') ||
      filename.toLowerCase().endsWith('.jpeg') ||
      filename.toLowerCase().endsWith('.webp') ||
      filename.toLowerCase().endsWith('.gif');

  bool get isPdf =>
      mimeType == 'application/pdf' || filename.toLowerCase().endsWith('.pdf');

  bool get isAudio =>
      mimeType.startsWith('audio/') ||
      filename.toLowerCase().endsWith('.m4a') ||
      filename.toLowerCase().endsWith('.aac') ||
      filename.toLowerCase().endsWith('.mp3') ||
      filename.toLowerCase().endsWith('.wav');

  AttachmentModel copyWith({
    String? id,
    String? noteId,
    String? filename,
    String? filePath,
    int? fileSize,
    String? mimeType,
    int? durationMs,
    DateTime? createdAt,
  }) {
    return AttachmentModel(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      filename: filename ?? this.filename,
      filePath: filePath ?? this.filePath,
      fileSize: fileSize ?? this.fileSize,
      mimeType: mimeType ?? this.mimeType,
      durationMs: durationMs ?? this.durationMs,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'note_id': noteId,
      'filename': filename,
      'file_path': filePath,
      'file_size': fileSize,
      'mime_type': mimeType,
      'duration_ms': durationMs,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory AttachmentModel.fromMap(Map<String, dynamic> map) {
    return AttachmentModel(
      id: map['id'] as String,
      noteId: (map['note_id'] as String?) ?? '',
      filename: (map['filename'] as String?) ?? '',
      filePath: (map['file_path'] as String?) ?? '',
      fileSize: (map['file_size'] as int?) ?? 0,
      mimeType: (map['mime_type'] as String?) ?? 'application/octet-stream',
      durationMs: map['duration_ms'] as int?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory AttachmentModel.fromJson(Map<String, dynamic> json) =>
      AttachmentModel.fromMap(json);
}
