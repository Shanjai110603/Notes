import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/notes_repository.dart';
import 'import_export_service.dart';
import 'pdf_export_service.dart';

/// Screen managing Markdown / Text file imports and collections exports.
class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  final ImportExportService _service = ImportExportService();
  final NotesRepository _notesRepo = NotesRepository();
  bool _isProcessing = false;
  String? _status;

  Future<void> _importMarkdownFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['md', 'txt', 'markdown'],
    );

    if (file == null || file.path == null) return;

    setState(() {
      _isProcessing = true;
      _status = 'Importing file...';
    });

    try {
      final note = await _service.importNoteFromFile(file.path!);
      setState(() {
        _isProcessing = false;
        _status = 'Successfully imported "${note.title}"!';
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _status = 'Import failed: $e';
      });
    }
  }

  Future<void> _exportAllAsMarkdown() async {
    setState(() {
      _isProcessing = true;
      _status = 'Generating Markdown files and compressing...';
    });

    try {
      final notes = await _notesRepo.getNotes();
      final zipBytes = await _service.exportNotesToMarkdownZip(notes);

      final tempDir = await getTemporaryDirectory();
      final targetFile = File('${tempDir.path}/notes_markdown_export.zip');
      await targetFile.writeAsBytes(zipBytes);

      setState(() {
        _isProcessing = false;
        _status = 'Export complete! ${notes.length} notes exported.';
      });

      SharePlus.instance.share(
        ShareParams(
          text: 'Project Notes Markdown Export',
          files: [XFile(targetFile.path)],
        ),
      );
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _status = 'Export failed: $e';
      });
    }
  }

  Future<void> _exportNoteAsPdf() async {
    final notes = await _notesRepo.getNotes();
    if (!mounted) return;
    if (notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No notes available to export.')),
      );
      return;
    }

    final selected = await showModalBottomSheet<NoteModel>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Select Note to Export as PDF',
                style: Theme.of(
                  ctx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: notes.length,
                itemBuilder: (ctx, i) {
                  final n = notes[i];
                  return ListTile(
                    leading: const Icon(Icons.picture_as_pdf_outlined),
                    title: Text(n.title.isEmpty ? 'Untitled Note' : n.title),
                    subtitle: Text(
                      n.content.isEmpty ? 'No text' : n.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.pop(ctx, n),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null) {
      setState(() {
        _isProcessing = true;
        _status = 'Generating PDF for "${selected.title}"...';
      });

      try {
        final pdfFile = await PdfExportService.generatePdf(selected);
        setState(() {
          _isProcessing = false;
          _status = 'PDF successfully generated for "${selected.title}"!';
        });

        await SharePlus.instance.share(
          ShareParams(
            text: 'Project Notes PDF: ${selected.title}',
            files: [XFile(pdfFile.path)],
          ),
        );
      } catch (e) {
        setState(() {
          _isProcessing = false;
          _status = 'PDF export failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Import & Export')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.file_upload_outlined,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Import Notes',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Import individual Markdown (.md) or Plain Text (.txt) notes. YAML frontmatter (tags, dates, titles) is automatically parsed.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isProcessing ? null : _importMarkdownFile,
                    icon: const Icon(Icons.file_open_rounded),
                    label: const Text('Select File to Import'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.file_download_outlined,
                        color: theme.colorScheme.secondary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Export as Markdown ZIP',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Export your library as standard Markdown files compatible with Obsidian, Logseq, and Joplin.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: _isProcessing ? null : _exportAllAsMarkdown,
                    icon: const Icon(Icons.folder_zip_rounded),
                    label: const Text('Export Library as ZIP'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.picture_as_pdf_outlined,
                        color: theme.colorScheme.tertiary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Export Note as Styled PDF',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Render clean, beautiful PDF documents formatted with custom typography, checkboxes, headings, and tags.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: _isProcessing ? null : _exportNoteAsPdf,
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Choose Note to Export as PDF'),
                  ),
                ],
              ),
            ),
          ),
          if (_isProcessing) ...[
            const SizedBox(height: 32),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_status != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_status!, style: theme.textTheme.bodyMedium),
            ),
          ],
        ],
      ),
    );
  }
}
