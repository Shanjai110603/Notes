import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:uuid/uuid.dart';
import '../notes/models/note_model.dart';
import '../notes/models/tag_model.dart';
import '../notes/repositories/notes_repository.dart';
import '../notes/repositories/tags_repository.dart';

enum ImportDuplicateHandling { skip, overwrite, createNew }

/// Service handling Markdown, plain text, and JSON note import/export.
class ImportExportService {
  final NotesRepository _notesRepository;
  final TagsRepository _tagsRepository;

  ImportExportService({
    NotesRepository? notesRepository,
    TagsRepository? tagsRepository,
  }) : _notesRepository = notesRepository ?? NotesRepository(),
       _tagsRepository = tagsRepository ?? TagsRepository();

  /// Converts a [NoteModel] into Markdown with YAML frontmatter.
  String noteToMarkdown(NoteModel note) {
    final buffer = StringBuffer();
    buffer.writeln('---');
    buffer.writeln('title: "${note.title.replaceAll('"', '\\"')}"');
    buffer.writeln('id: "${note.id}"');
    buffer.writeln('created: "${note.createdAt.toIso8601String()}"');
    buffer.writeln('updated: "${note.updatedAt.toIso8601String()}"');
    if (note.tags.isNotEmpty) {
      buffer.writeln(
        'tags: [${note.tags.map((t) => '"${t.name}"').join(', ')}]',
      );
    }
    if (note.isPinned) buffer.writeln('pinned: true');
    if (note.isArchived) buffer.writeln('archived: true');
    buffer.writeln('---');
    buffer.writeln();

    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      for (final item in note.checklistItems) {
        final box = item.isCompleted ? '[x]' : '[ ]';
        buffer.writeln('- $box ${item.title}');
      }
      if (note.content.isNotEmpty) {
        buffer.writeln();
        buffer.writeln(note.content);
      }
    } else {
      buffer.write(note.content);
    }

    return buffer.toString();
  }

  /// Parses Markdown content (with optional YAML frontmatter) into a [NoteModel].
  NoteModel markdownToNote(String markdownText, {String? defaultTitle}) {
    String title = defaultTitle ?? 'Imported Note';
    String content = markdownText;
    final tags = <TagModel>[];
    DateTime createdAt = DateTime.now();
    DateTime updatedAt = DateTime.now();
    bool isPinned = false;
    bool isArchived = false;

    // Check for YAML frontmatter
    final frontmatterRegex = RegExp(
      r'^---\r?\n([\s\S]*?)\r?\n---\r?\n',
      multiLine: true,
    );
    final match = frontmatterRegex.firstMatch(markdownText);

    if (match != null) {
      final yamlContent = match.group(1) ?? '';
      content = markdownText.substring(match.end).trim();

      for (final line in yamlContent.split(RegExp(r'\r?\n'))) {
        final trimmed = line.trim();
        if (trimmed.startsWith('title:')) {
          final rawVal = trimmed.substring(6).trim();
          title = rawVal.replaceAll(RegExp(r'''^["']|["']$'''), '');
        } else if (trimmed.startsWith('tags:')) {
          final tagsPart = trimmed.substring(5).trim();
          final tagNames = tagsPart
              .replaceAll(RegExp(r'''[\[\]"'\s]'''), '')
              .split(',')
              .where((t) => t.isNotEmpty);
          for (final t in tagNames) {
            tags.add(
              TagModel(
                id: const Uuid().v4(),
                name: t,
                createdAt: DateTime.now(),
              ),
            );
          }
        } else if (trimmed.startsWith('created:')) {
          final rawVal = trimmed.substring(8).trim().replaceAll('"', '');
          createdAt = DateTime.tryParse(rawVal) ?? createdAt;
        } else if (trimmed.startsWith('updated:')) {
          final rawVal = trimmed.substring(8).trim().replaceAll('"', '');
          updatedAt = DateTime.tryParse(rawVal) ?? updatedAt;
        } else if (trimmed.startsWith('pinned: true')) {
          isPinned = true;
        } else if (trimmed.startsWith('archived: true')) {
          isArchived = true;
        }
      }
    } else {
      // If no frontmatter, extract first heading as title if available
      final firstHeading = RegExp(
        r'^#\s+(.+)$',
        multiLine: true,
      ).firstMatch(content);
      if (firstHeading != null) {
        title = firstHeading.group(1)?.trim() ?? title;
      }
    }

    return NoteModel(
      id: const Uuid().v4(),
      title: title,
      content: content,
      isPinned: isPinned,
      isArchived: isArchived,
      createdAt: createdAt,
      updatedAt: updatedAt,
      tags: tags,
    );
  }

  /// Imports a file from local path (Markdown or Plain Text).
  Future<NoteModel> importNoteFromFile(
    String filePath, {
    ImportDuplicateHandling duplicateHandling =
        ImportDuplicateHandling.createNew,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('Import file does not exist', filePath);
    }

    final rawContent = await file.readAsString();
    final fileName = file.uri.pathSegments.last;
    final defaultTitle = fileName.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');

    final note = markdownToNote(rawContent, defaultTitle: defaultTitle);

    // Duplicate detection by title
    final existingMatches = await _notesRepository.getNotes();
    final duplicate = existingMatches
        .where(
          (n) =>
              n.title.toLowerCase() == note.title.toLowerCase() && !n.isTrashed,
        )
        .firstOrNull;

    if (duplicate != null) {
      if (duplicateHandling == ImportDuplicateHandling.skip) {
        return duplicate;
      } else if (duplicateHandling == ImportDuplicateHandling.overwrite) {
        final toUpdate = note.copyWith(id: duplicate.id);
        return await _notesRepository.updateNote(toUpdate);
      }
    }

    // Persist tags if any
    final resolvedTags = <TagModel>[];
    for (final t in note.tags) {
      final tag = await _tagsRepository.findOrCreateTag(t.name);
      resolvedTags.add(tag);
    }

    final noteWithTags = note.copyWith(tags: resolvedTags);
    return await _notesRepository.createNote(noteWithTags);
  }

  /// Exports multiple notes as a ZIP file containing Markdown documents.
  Future<List<int>> exportNotesToMarkdownZip(List<NoteModel> notes) async {
    final archive = Archive();
    for (final note in notes) {
      final safeTitle = note.title
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
          .trim();
      final filename =
          '${safeTitle.isEmpty ? 'Untitled' : safeTitle}_${note.id.substring(0, 8)}.md';
      final markdown = noteToMarkdown(note);
      final bytes = utf8.encode(markdown);
      archive.addFile(ArchiveFile(filename, bytes.length, bytes));
    }

    final encoder = ZipEncoder();
    return encoder.encode(archive) ?? <int>[];
  }
}
