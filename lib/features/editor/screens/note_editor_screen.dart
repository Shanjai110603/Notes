import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/security/vault_service.dart';
import '../../../core/storage/attachment_storage.dart';
import '../../../core/utilities/date_formatter.dart';
import '../../../core/utilities/debounce.dart';
import '../../../core/utilities/markdown_helper.dart';
import '../../../core/utilities/visual_text_controller.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/tag_chip.dart';
import '../../notes/models/folder_model.dart';
import '../../notes/models/note_model.dart';
import '../../notes/models/attachment_model.dart';
import '../../notes/models/checklist_item_model.dart';
import '../../notes/repositories/attachments_repository.dart';
import '../../notes/repositories/folders_repository.dart';
import '../../notes/repositories/notes_repository.dart';
import '../../notes/repositories/reminders_repository.dart';
import '../../notes/repositories/tags_repository.dart';
import '../widgets/checklist_editor_view.dart';
import '../widgets/document_outline_sheet.dart';
import '../widgets/editor_toolbar.dart';
import '../widgets/note_stats_sheet.dart';
import '../widgets/revisions_dialog.dart';
import '../widgets/voice_recorder_dialog.dart';
import '../widgets/waveform_audio_player_dialog.dart';
import '../../import_export/import_export_service.dart';
import '../../import_export/pdf_export_service.dart';
import 'drawing_screen.dart';

enum SaveStatus { saved, saving, unsaved }

/// Comprehensive, distraction-free Note Editor supporting plain text,
/// rich Markdown formatting, checklists, attachments, tags, and revision history.
class NoteEditorScreen extends StatefulWidget {
  final NoteModel? initialNote;
  final String? initialFolderId;
  final VaultService? vaultService;

  const NoteEditorScreen({
    super.key,
    this.initialNote,
    this.initialFolderId,
    this.vaultService,
  });

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen>
    with WidgetsBindingObserver {
  final NotesRepository _notesRepo = NotesRepository();
  final FoldersRepository _foldersRepo = FoldersRepository();
  final TagsRepository _tagsRepo = TagsRepository();
  final AttachmentsRepository _attachmentsRepo = AttachmentsRepository();
  final AttachmentStorage _attachmentStorage = AttachmentStorage.instance;

  late final Debouncer _autosaveDebouncer;
  late final TextEditingController _titleController;
  late final VisualTextController _contentController;
  final FocusNode _contentFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  double? _lastPointerDownDx;

  late NoteModel _currentNote;
  late bool _hasBeenPersisted;
  Future<void>? _inFlightSave;
  SaveStatus _saveStatus = SaveStatus.saved;
  bool _isPreviewMode = false;
  bool _isDistractionFree = false;
  double _fontSize = 16.0;
  List<FolderModel> _folders = [];
  List<NoteModel> _backlinks = [];
  List<NoteModel> _outgoingLinks = [];

  // Undo / Redo history
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  bool _isUndoRedoAction = false;

  // Find & Replace
  bool _isFindReplaceVisible = false;
  final TextEditingController _findController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  List<int> _findMatches = [];
  int _currentMatchIdx = 0;
  bool _isExiting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _autosaveDebouncer = Debouncer(delay: const Duration(milliseconds: 800));
    _hasBeenPersisted = widget.initialNote != null;

    final note = widget.initialNote;
    if (note != null) {
      // Check if locked vault note
      if (note.isVault) {
        if (widget.vaultService == null || !widget.vaultService!.isUnlocked) {
          _currentNote = note;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Cannot open locked vault note. Unlock vault first.',
                  ),
                  backgroundColor: Colors.red,
                ),
              );
              Navigator.of(context).pop();
            }
          });
        } else {
          _currentNote = widget.vaultService!.decryptNote(note);
        }
      } else {
        _currentNote = note;
      }
    } else {
      final now = DateTime.now();
      _currentNote = NoteModel(
        id: const Uuid().v4(),
        title: '',
        content: '',
        folderId: widget.initialFolderId,
        createdAt: now,
        updatedAt: now,
      );
    }

    _titleController = TextEditingController(text: _currentNote.title);
    _contentController = VisualTextController(
      text: _currentNote.content,
      contextProvider: () => context,
      baseFontSize: _fontSize,
    );
    _undoStack.add(_currentNote.content);

    // If note is a checklist and has empty checklistItems but has content, parse it
    if (_currentNote.isChecklist &&
        _currentNote.checklistItems.isEmpty &&
        _currentNote.content.trim().isNotEmpty) {
      final parsed = _parseContentToChecklistItems(
        _currentNote.content,
        _currentNote.id,
      );
      if (parsed.isNotEmpty) {
        _currentNote = _currentNote.copyWith(checklistItems: parsed);
      }
    }

    _contentController.addListener(_onContentChanged);
    _titleController.addListener(_onTitleChanged);
    _findController.addListener(_onFindChanged);

    _loadFolders();
    _loadBacklinks();
  }

  void _onContentChanged() {
    if (_isUndoRedoAction) return;
    final text = _contentController.text;
    if (_undoStack.isEmpty || _undoStack.last != text) {
      _undoStack.add(text);
      if (_undoStack.length > 50) _undoStack.removeAt(0);
      _redoStack.clear();
    }
    _markUnsaved();
  }

  void _onTitleChanged() {
    _markUnsaved();
  }

  void _markUnsaved() {
    if (_saveStatus != SaveStatus.unsaved) {
      setState(() => _saveStatus = SaveStatus.unsaved);
    }
    _autosaveDebouncer.run(_persistChanges);
  }

  Future<void> _loadFolders() async {
    try {
      final list = await _foldersRepo.getFolders();
      if (mounted) setState(() => _folders = list);
    } catch (_) {}
  }

  Future<void> _loadBacklinks() async {
    try {
      if (!mounted) return;
      final bl = await _notesRepo.getBacklinks(_currentNote.id);
      final ol = await _notesRepo.getOutgoingLinks(_currentNote.id);
      if (mounted) {
        setState(() {
          _backlinks = bl;
          _outgoingLinks = ol;
        });
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _flushSave();
    }
  }

  Future<void> _flushSave() async {
    _autosaveDebouncer.cancel();
    if (_inFlightSave != null) {
      await _inFlightSave;
    }
    if (_saveStatus == SaveStatus.unsaved) {
      await _persistChanges();
    }
  }

  Future<void> _persistChanges() async {
    if (!mounted) return;

    if (_inFlightSave != null) {
      await _inFlightSave;
      if (!mounted) return;
    }

    final completer = Completer<void>();
    _inFlightSave = completer.future;

    try {
      setState(() => _saveStatus = SaveStatus.saving);

      var title = _titleController.text.trim();
      final content = _contentController.text;

      // Empty note guard: if title, content, checklists, and attachments are all empty
      final isEmpty =
          title.isEmpty &&
          content.trim().isEmpty &&
          _currentNote.checklistItems.isEmpty &&
          _currentNote.attachments.isEmpty;

      if (isEmpty) {
        if (!_hasBeenPersisted) {
          // Only discard a note that was never persisted
          if (mounted) {
            setState(() => _saveStatus = SaveStatus.saved);
          }
          return;
        }
        // If already persisted, do NOT delete it; update row to preserve user note identity
      }

      // Auto title derivation: if title is empty, derive from first line of content
      if (title.isEmpty && content.trim().isNotEmpty) {
        final firstLine = content.trim().split(RegExp(r'\r?\n')).first.trim();
        if (firstLine.isNotEmpty) {
          final cleanLine = firstLine
              .replaceFirst(RegExp(r'^(#+\s*|- \[[ xX]\]\s*|- |\* |> )'), '')
              .trim();
          if (cleanLine.isNotEmpty) {
            title = cleanLine.length > 50
                ? '${cleanLine.substring(0, 47)}...'
                : cleanLine;
          }
        }
      }

      var effectiveContent = content;
      if (_currentNote.isChecklist && _currentNote.checklistItems.isNotEmpty) {
        final buffer = StringBuffer();
        for (final item in _currentNote.checklistItems) {
          buffer.writeln(
            item.isCompleted ? '- [x] ${item.title}' : '- [ ] ${item.title}',
          );
        }
        effectiveContent = buffer.toString().trim();
      }

      var toSave = _currentNote.copyWith(
        title: title,
        content: effectiveContent,
        updatedAt: DateTime.now(),
      );

      // Vault correctness: never save a vault note unless encrypted!
      if (toSave.isVault) {
        if (widget.vaultService == null || !widget.vaultService!.isUnlocked) {
          // Keep draft in memory, block plaintext write!
          if (mounted) {
            setState(() => _saveStatus = SaveStatus.unsaved);
          }
          return;
        }
        toSave = widget.vaultService!.encryptNote(toSave);
      }

      if (!_hasBeenPersisted) {
        await _notesRepo.createNote(toSave);
        _hasBeenPersisted = true;
      } else {
        await _notesRepo.updateNote(toSave);
      }

      if (mounted) {
        setState(() {
          _saveStatus = SaveStatus.saved;
        });
        _loadBacklinks();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saveStatus = SaveStatus.unsaved);
      }
    } finally {
      completer.complete();
      _inFlightSave = null;
    }
  }

  Future<bool> _promptVaultUnlock() async {
    final vs = widget.vaultService;
    if (vs == null) return false;
    final passCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlock Vault to Save'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Your vault is locked. Enter your passphrase to encrypt and save this note:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passCtrl,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Vault Passphrase'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final success = await vs.unlock(passCtrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx, success);
            },
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _flushAndExit() async {
    if (_isExiting) return;
    _autosaveDebouncer.cancel();
    if (_inFlightSave != null) {
      await _inFlightSave;
    }
    if (_saveStatus == SaveStatus.unsaved) {
      if (_currentNote.isVault &&
          (widget.vaultService == null || !widget.vaultService!.isUnlocked)) {
        final unlocked = await _promptVaultUnlock();
        if (!unlocked) {
          if (mounted) {
            final discard = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Vault Locked'),
                content: const Text(
                  'Vault is locked. To prevent plaintext data leakage, changes cannot be saved without unlocking. Discard changes and exit?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Keep Editing'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Discard & Exit'),
                  ),
                ],
              ),
            );
            if (discard == true && mounted) {
              _isExiting = true;
              Navigator.of(context).pop();
            }
          }
          return;
        }
      }
      await _persistChanges();
    }
    if (_inFlightSave != null) {
      await _inFlightSave;
    }
    if (mounted) {
      _isExiting = true;
      Navigator.of(context).pop();
    }
  }

  // --- Find & Replace Logic ---
  void _toggleFindReplace() {
    setState(() {
      _isFindReplaceVisible = !_isFindReplaceVisible;
      if (_isFindReplaceVisible) {
        _onFindChanged();
      }
    });
  }

  void _onFindChanged() {
    final query = _findController.text;
    if (query.isEmpty) {
      setState(() {
        _findMatches = [];
        _currentMatchIdx = 0;
      });
      return;
    }

    final text = _contentController.text.toLowerCase();
    final q = query.toLowerCase();
    final matches = <int>[];
    int start = 0;
    while (true) {
      final idx = text.indexOf(q, start);
      if (idx == -1) break;
      matches.add(idx);
      start = idx + q.length;
    }

    setState(() {
      _findMatches = matches;
      _currentMatchIdx = matches.isNotEmpty ? 0 : 0;
      if (matches.isNotEmpty) {
        _highlightMatch(0);
      }
    });
  }

  void _highlightMatch(int matchIdx) {
    if (_findMatches.isEmpty || matchIdx >= _findMatches.length) return;
    final pos = _findMatches[matchIdx];
    final qLen = _findController.text.length;
    _contentController.selection = TextSelection(
      baseOffset: pos,
      extentOffset: pos + qLen,
    );
  }

  void _findNext() {
    if (_findMatches.isEmpty) return;
    setState(() {
      _currentMatchIdx = (_currentMatchIdx + 1) % _findMatches.length;
      _highlightMatch(_currentMatchIdx);
    });
  }

  void _findPrev() {
    if (_findMatches.isEmpty) return;
    setState(() {
      _currentMatchIdx =
          (_currentMatchIdx - 1 + _findMatches.length) % _findMatches.length;
      _highlightMatch(_currentMatchIdx);
    });
  }

  void _replaceCurrent() {
    if (_findMatches.isEmpty || _currentMatchIdx >= _findMatches.length) return;
    final pos = _findMatches[_currentMatchIdx];
    final qLen = _findController.text.length;
    final replacement = _replaceController.text;

    final original = _contentController.text;
    final updated = original.replaceRange(pos, pos + qLen, replacement);
    _contentController.text = updated;
    _markUnsaved();
    _onFindChanged();
  }

  void _replaceAll() {
    final query = _findController.text;
    if (query.isEmpty) return;
    final replacement = _replaceController.text;
    final original = _contentController.text;
    final pattern = RegExp(RegExp.escape(query), caseSensitive: false);
    final updated = original.replaceAll(pattern, replacement);
    _contentController.text = updated;
    _markUnsaved();
    _onFindChanged();
  }

  Future<void> _duplicateNote() async {
    await _persistChanges();
    try {
      final duplicate = await _notesRepo.duplicateNote(_currentNote.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Created copy "${duplicate.title}"'),
            action: SnackBarAction(
              label: 'Open Copy',
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (context) => NoteEditorScreen(
                      initialNote: duplicate,
                      vaultService: widget.vaultService,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to duplicate: $e')));
      }
    }
  }

  Future<void> _exportAsMarkdown() async {
    await _persistChanges();
    try {
      final exportService = ImportExportService();
      final markdown = exportService.noteToMarkdown(_currentNote);
      final tempDir = await getTemporaryDirectory();
      final safeTitle = _currentNote.title.isEmpty
          ? 'Untitled'
          : _currentNote.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final file = File('${tempDir.path}/$safeTitle.md');
      await file.writeAsString(markdown);

      await SharePlus.instance.share(
        ShareParams(
          text: 'Exported Note: ${_currentNote.title}',
          files: [XFile(file.path)],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    }
  }

  Future<void> _exportAsPdf() async {
    await _persistChanges();
    try {
      final pdfFile = await PdfExportService.generatePdf(_currentNote);
      await SharePlus.instance.share(
        ShareParams(
          text: 'PDF Document: ${_currentNote.title}',
          files: [XFile(pdfFile.path)],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF Export failed: $e')));
      }
    }
  }

  void _showDocumentOutline() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DocumentOutlineSheet(
        content: _contentController.text,
        onHeadingSelected: (heading) {
          final textLen = _contentController.text.length;
          final safeOffset = heading.offset.clamp(0, textLen);
          _contentController.selection = TextSelection.collapsed(
            offset: safeOffset,
          );
          _contentFocus.requestFocus();

          if (_scrollController.hasClients && textLen > 0) {
            final ratio = safeOffset / textLen;
            final target = (ratio * _scrollController.position.maxScrollExtent)
                .clamp(0.0, _scrollController.position.maxScrollExtent);
            _scrollController.animateTo(
              target,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
            );
          }
        },
      ),
    );
  }

  void _undo() {
    if (_undoStack.length > 1) {
      _isUndoRedoAction = true;
      final current = _undoStack.removeLast();
      _redoStack.add(current);
      final prev = _undoStack.last;
      _contentController.text = prev;
      _contentController.selection = TextSelection.collapsed(
        offset: prev.length,
      );
      _isUndoRedoAction = false;
      _markUnsaved();
      setState(() {});
    }
  }

  void _redo() {
    if (_redoStack.isNotEmpty) {
      _isUndoRedoAction = true;
      final next = _redoStack.removeLast();
      _undoStack.add(next);
      _contentController.text = next;
      _contentController.selection = TextSelection.collapsed(
        offset: next.length,
      );
      _isUndoRedoAction = false;
      _markUnsaved();
      setState(() {});
    }
  }

  // --- Formatting Helpers ---
  void _wrapFormat(String prefix, [String? suffix]) {
    final updated = MarkdownHelper.toggleWrap(
      _contentController.value,
      prefix,
      suffix,
    );
    _contentController.value = updated;
    _contentFocus.requestFocus();
  }

  void _prefixFormat(String linePrefix) {
    final updated = MarkdownHelper.toggleLinePrefix(
      _contentController.value,
      linePrefix,
    );
    _contentController.value = updated;
    _contentFocus.requestFocus();
  }

  void _toggleChecklistCurrentLine() {
    final toggled = _contentController.toggleChecklistAtOffset(
      _contentController.selection.baseOffset,
      force: true,
    );
    if (toggled) {
      _persistChanges();
      setState(() {});
    } else {
      _prefixFormat('- [ ] ');
    }
  }

  void _applyFormatStyle(String style) {
    switch (style) {
      case 'h1':
        _contentController.value = MarkdownHelper.setLinePrefix(
          _contentController.value,
          '# ',
        );
        break;
      case 'h2':
        _contentController.value = MarkdownHelper.setLinePrefix(
          _contentController.value,
          '## ',
        );
        break;
      case 'h3':
        _contentController.value = MarkdownHelper.setLinePrefix(
          _contentController.value,
          '### ',
        );
        break;
      case 'body':
        _contentController.value = MarkdownHelper.clearLinePrefix(
          _contentController.value,
        );
        break;
      case 'checklist':
        _toggleChecklistCurrentLine();
        break;
      case 'bullet':
        _contentController.value = MarkdownHelper.setLinePrefix(
          _contentController.value,
          '- ',
        );
        break;
      case 'numbered':
        _contentController.value = MarkdownHelper.setLinePrefix(
          _contentController.value,
          '1. ',
        );
        break;
      case 'quote':
        _contentController.value = MarkdownHelper.setLinePrefix(
          _contentController.value,
          '> ',
        );
        break;
      case 'code':
        _wrapFormat('```\n', '\n```');
        return;
    }
    _contentFocus.requestFocus();
    _markUnsaved();
  }

  void _toggleChecklistMode() {
    if (!_currentNote.isChecklist) {
      // Switch from Note Mode -> Checklist Mode
      final parsed = _parseContentToChecklistItems(
        _contentController.text,
        _currentNote.id,
      );
      setState(() {
        _currentNote = _currentNote.copyWith(
          isChecklist: true,
          checklistItems: parsed,
        );
      });
    } else {
      // Switch from Checklist Mode -> Note Mode
      final buffer = StringBuffer();
      for (final item in _currentNote.checklistItems) {
        buffer.writeln(
          item.isCompleted ? '- [x] ${item.title}' : '- [ ] ${item.title}',
        );
      }
      final newContent = buffer.toString().trim();
      _contentController.text = newContent;
      setState(() {
        _currentNote = _currentNote.copyWith(
          isChecklist: false,
          content: newContent,
        );
      });
    }
    _persistChanges();
  }

  List<ChecklistItemModel> _parseContentToChecklistItems(
    String content,
    String noteId,
  ) {
    final lines = content.split(RegExp(r'\r?\n'));
    final items = <ChecklistItemModel>[];
    final now = DateTime.now();

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('- [ ] ')) {
        items.add(
          ChecklistItemModel(
            id: const Uuid().v4(),
            noteId: noteId,
            title: line.substring(6).trim(),
            isCompleted: false,
            sortOrder: items.length,
            createdAt: now,
            updatedAt: now,
          ),
        );
      } else if (RegExp(r'^- \[[xX]\] ').hasMatch(line)) {
        items.add(
          ChecklistItemModel(
            id: const Uuid().v4(),
            noteId: noteId,
            title: line.substring(6).trim(),
            isCompleted: true,
            sortOrder: items.length,
            createdAt: now,
            updatedAt: now,
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        items.add(
          ChecklistItemModel(
            id: const Uuid().v4(),
            noteId: noteId,
            title: line.substring(2).trim(),
            isCompleted: false,
            sortOrder: items.length,
            createdAt: now,
            updatedAt: now,
          ),
        );
      } else {
        final cleanTitle = line.replaceAll(RegExp(r'^#+\s*'), '').trim();
        if (cleanTitle.isNotEmpty) {
          items.add(
            ChecklistItemModel(
              id: const Uuid().v4(),
              noteId: noteId,
              title: cleanTitle,
              isCompleted: false,
              sortOrder: items.length,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
    }
    return items;
  }

  void _insertTable() {
    final updated = MarkdownHelper.insertTable(_contentController.value);
    _contentController.value = updated;
    _contentFocus.requestFocus();
  }

  void _insertLink() {
    _showWikiLinkSelector();
  }

  void _insertTextAtCursor(
    String textToInsert, [
    int charactersToBacktrack = 0,
  ]) {
    final text = _contentController.text;
    final sel = _contentController.selection;
    int start = sel.start;
    int end = sel.end;
    if (start < 0) {
      start = text.length;
      end = text.length;
    }
    if (charactersToBacktrack > 0 && start >= charactersToBacktrack) {
      start -= charactersToBacktrack;
    }
    final newText = text.replaceRange(start, end, textToInsert);
    final newCursor = start + textToInsert.length;
    _contentController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    _contentFocus.requestFocus();
    _markUnsaved();
  }

  void _showSlashCommandsMenu([bool triggeredBySlash = false]) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '/',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(ctx).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Insert Block (Notion Style)',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _buildSlashTile(
                      ctx,
                      'Heading 1',
                      'Large section heading',
                      Icons.title,
                      () {
                        _insertTextAtCursor('# ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Heading 2',
                      'Medium subsection heading',
                      Icons.format_size,
                      () {
                        _insertTextAtCursor('## ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Heading 3',
                      'Small sub-heading',
                      Icons.text_fields,
                      () {
                        _insertTextAtCursor('### ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'To-do Checklist',
                      'Interactive checklist box',
                      Icons.check_box_outlined,
                      () {
                        _insertTextAtCursor('- [ ] ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Bullet List',
                      'Bulleted list item',
                      Icons.format_list_bulleted,
                      () {
                        _insertTextAtCursor('- ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Numbered List',
                      'Numbered ordered list',
                      Icons.format_list_numbered,
                      () {
                        _insertTextAtCursor('1. ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Callout Box',
                      'Highlighted notice box',
                      Icons.info_outline,
                      () {
                        _showCalloutPicker(triggeredBySlash);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Quote',
                      'Blockquote style indentation',
                      Icons.format_quote,
                      () {
                        _insertTextAtCursor('> ', triggeredBySlash ? 1 : 0);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Code Block',
                      'Fenced code block',
                      Icons.code,
                      () {
                        _insertTextAtCursor(
                          '```\n\n```',
                          triggeredBySlash ? 1 : 0,
                        );
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Divider Line',
                      'Visual horizontal divider',
                      Icons.horizontal_rule,
                      () {
                        _insertTextAtCursor(
                          '\n---\n\n',
                          triggeredBySlash ? 1 : 0,
                        );
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Table',
                      'Markdown grid table',
                      Icons.table_chart_outlined,
                      () {
                        _insertTextAtCursor(
                          '| Column 1 | Column 2 |\n| --- | --- |\n| Item 1 | Item 2 |\n',
                          triggeredBySlash ? 1 : 0,
                        );
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Link Note',
                      'Bidirectional note link',
                      Icons.link,
                      () {
                        _showWikiLinkSelector(triggeredBySlash);
                      },
                    ),
                    _buildSlashTile(
                      ctx,
                      'Date Stamp',
                      'Current date and time',
                      Icons.today,
                      () {
                        final now = DateTime.now();
                        final str =
                            '📅 ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} ';
                        _insertTextAtCursor(str, triggeredBySlash ? 1 : 0);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlashTile(
    BuildContext ctx,
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onSelect,
  ) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(ctx).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      dense: true,
      onTap: () {
        Navigator.pop(ctx);
        onSelect();
      },
    );
  }

  Future<void> _showWikiLinkSelector([bool triggeredByBrackets = false]) async {
    final allNotes = await _notesRepo.getNotes(
      isArchived: false,
      isTrashed: false,
    );
    final linkableNotes = allNotes
        .where((n) => n.id != _currentNote.id)
        .toList();

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          String searchFilter = '';
          final filtered = searchFilter.isEmpty
              ? linkableNotes
              : linkableNotes
                    .where(
                      (n) => n.title.toLowerCase().contains(
                        searchFilter.toLowerCase(),
                      ),
                    )
                    .toList();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.link_rounded, color: Colors.blue),
                      const SizedBox(width: 8),
                      Text(
                        'Link Another Note ([[WikiLink]])',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search notes to link...',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (val) => setSheetState(() => searchFilter = val),
                  ),
                  const SizedBox(height: 8),
                  if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'No notes found to link',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final n = filtered[i];
                          return ListTile(
                            title: Text(
                              n.title.isEmpty ? 'Untitled Note' : n.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              n.content.isEmpty
                                  ? 'Empty note'
                                  : n.content.replaceAll('\n', ' '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              final targetTitle = n.title.isEmpty
                                  ? 'Untitled'
                                  : n.title;
                              _insertTextAtCursor(
                                '[[$targetTitle]] ',
                                triggeredByBrackets ? 2 : 0,
                              );
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCalloutPicker([bool triggered = false]) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Text(
                  'Insert Callout Box',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(
                  Icons.info_outline,
                  color: AppColors.calloutNote,
                ),
                title: const Text('Note Box'),
                subtitle: const Text('> [!NOTE]'),
                onTap: () {
                  Navigator.pop(ctx);
                  _insertTextAtCursor('> [!NOTE]\n> ', triggered ? 1 : 0);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.lightbulb_outline,
                  color: AppColors.calloutTip,
                ),
                title: const Text('Tip Box'),
                subtitle: const Text('> [!TIP]'),
                onTap: () {
                  Navigator.pop(ctx);
                  _insertTextAtCursor('> [!TIP]\n> ', triggered ? 1 : 0);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.calloutWarning,
                ),
                title: const Text('Warning Box'),
                subtitle: const Text('> [!WARNING]'),
                onTap: () {
                  Navigator.pop(ctx);
                  _insertTextAtCursor('> [!WARNING]\n> ', triggered ? 1 : 0);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.priority_high_rounded,
                  color: AppColors.calloutImportant,
                ),
                title: const Text('Important Box'),
                subtitle: const Text('> [!IMPORTANT]'),
                onTap: () {
                  Navigator.pop(ctx);
                  _insertTextAtCursor('> [!IMPORTANT]\n> ', triggered ? 1 : 0);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.dangerous_outlined,
                  color: AppColors.calloutCaution,
                ),
                title: const Text('Caution Box'),
                subtitle: const Text('> [!CAUTION]'),
                onTap: () {
                  Navigator.pop(ctx);
                  _insertTextAtCursor('> [!CAUTION]\n> ', triggered ? 1 : 0);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleVaultStatus() async {
    final vs = widget.vaultService;
    if (vs == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vault service is unavailable.')),
      );
      return;
    }

    if (_currentNote.isVault) {
      final confirmed = await ConfirmDialog.show(
        context: context,
        title: 'Move Out of Vault?',
        message:
            'This note will be decrypted and stored in your standard offline library.',
        confirmLabel: 'Move to Standard Notes',
      );
      if (confirmed) {
        setState(() {
          _currentNote = _currentNote.copyWith(isVault: false);
        });
        await _persistChanges();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Note moved to standard library.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } else {
      final isConfigured = await vs.isVaultConfigured();
      if (!isConfigured) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Setup Vault First'),
            content: const Text(
              'Please setup your Protected Vault passphrase before moving notes into the vault.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      if (!vs.isUnlocked) {
        if (!mounted) return;
        final passController = TextEditingController();
        final unlocked = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Unlock Vault'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enter your vault master passphrase to encrypt this note:',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passController,
                  obscureText: true,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Vault Passphrase',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final ok = await vs.unlock(passController.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx, ok);
                },
                child: const Text('Unlock'),
              ),
            ],
          ),
        );
        if (unlocked != true) return;
      }

      await _notesRepo.cleanUpForVault(_currentNote.id);
      setState(() {
        _currentNote = _currentNote.copyWith(isVault: true, attachments: []);
      });
      await _persistChanges();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Note encrypted with AES-256 and moved to Protected Vault.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  Future<void> _openDrawingCanvas() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (context) => const DrawingScreen()),
    );

    if (result != null && mounted) {
      final file = result['file'] as File;
      final filename = result['filename'] as String;

      final attachment = await _attachmentsRepo.addAttachment(
        noteId: _currentNote.id,
        filePath: file.path,
        filename: filename,
        mimeType: 'image/png',
      );

      setState(() {
        _currentNote = _currentNote.copyWith(
          attachments: [..._currentNote.attachments, attachment],
        );
        final currentText = _contentController.text;
        _contentController.text = currentText.isEmpty
            ? '![Sketch](${file.path})'
            : '$currentText\n\n![Sketch](${file.path})';
      });
      _persistChanges();
    }
  }

  Future<void> _openVoiceRecorder() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const VoiceRecorderDialog(),
    );

    if (result != null && mounted) {
      final file = result['file'] as File;
      final filename = result['filename'] as String;
      final sec = (result['durationSeconds'] as int?) ?? 1;
      final durationMs = result['durationMs'] as int?;

      final attachment = await _attachmentsRepo.addAttachment(
        noteId: _currentNote.id,
        filePath: file.path,
        filename: filename,
        mimeType: 'audio/m4a',
        durationMs: durationMs,
      );

      setState(() {
        _currentNote = _currentNote.copyWith(
          attachments: [..._currentNote.attachments, attachment],
        );
        final currentText = _contentController.text;
        _contentController.text = currentText.isEmpty
            ? '🎙️ **Voice Memo** (${sec}s)\n'
            : '$currentText\n\n🎙️ **Voice Memo** (${sec}s)\n';
      });
      _persistChanges();
    }
  }

  Future<void> _scheduleReminder() async {
    final messenger = ScaffoldMessenger.of(context);
    final granted = await NotificationService.instance
        .requestPermissionWithRationale(context: context);
    if (!mounted) return;

    if (!granted) {
      final enabled = await NotificationService.instance
          .areNotificationsEnabled();
      if (!mounted) return;
      if (!enabled) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Notifications are disabled in device settings. Reminders may not alert.',
            ),
            duration: Duration(seconds: 4),
          ),
        );
      }
    }

    final now = DateTime.now();
    if (!mounted) return;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(hours: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
    );
    if (pickedTime == null || !mounted) return;

    final formattedTime = pickedTime.format(context);
    final scheduledDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    final remindersRepo = RemindersRepository();
    final reminder = await remindersRepo.createReminder(
      noteId: _currentNote.id,
      reminderTime: scheduledDateTime,
    );

    final noteTitle = _currentNote.isVault
        ? 'Vault Reminder'
        : (_titleController.text.trim().isNotEmpty
              ? _titleController.text.trim()
              : 'Note Reminder');
    final noteSnippet = _currentNote.isVault
        ? 'You have a protected reminder.'
        : (_contentController.text.trim().isNotEmpty
              ? _contentController.text.trim()
              : null);

    await NotificationService.instance.scheduleReminder(
      reminder: reminder,
      noteTitle: noteTitle,
      noteSnippet: noteSnippet,
    );

    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Reminder set for ${DateFormatter.formatDate(scheduledDateTime)} at $formattedTime',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showFontSizeDialog() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Editor Font Size'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              setState(() => _fontSize = 14.0);
              Navigator.pop(context);
            },
            child: const Text('Small (14pt)', style: TextStyle(fontSize: 14)),
          ),
          SimpleDialogOption(
            onPressed: () {
              setState(() => _fontSize = 16.0);
              Navigator.pop(context);
            },
            child: const Text('Regular (16pt)', style: TextStyle(fontSize: 16)),
          ),
          SimpleDialogOption(
            onPressed: () {
              setState(() => _fontSize = 18.0);
              Navigator.pop(context);
            },
            child: const Text('Medium (18pt)', style: TextStyle(fontSize: 18)),
          ),
          SimpleDialogOption(
            onPressed: () {
              setState(() => _fontSize = 22.0);
              Navigator.pop(context);
            },
            child: const Text('Large (22pt)', style: TextStyle(fontSize: 22)),
          ),
        ],
      ),
    );
  }

  // --- Attachments & Tags ---
  Future<void> _pickAttachment() async {
    final file = await FilePicker.pickFile(type: FileType.any);

    if (file != null && file.path != null) {
      final attachment = await _attachmentsRepo.addAttachment(
        noteId: _currentNote.id,
        filePath: file.path!,
        filename: file.name,
        mimeType: file.extension != null
            ? 'application/${file.extension}'
            : 'application/octet-stream',
      );

      setState(() {
        _currentNote = _currentNote.copyWith(
          attachments: [..._currentNote.attachments, attachment],
        );
      });
      _persistChanges();
    }
  }

  Future<void> _addTag() async {
    final tagController = TextEditingController();
    final allTags = await _tagsRepo.getTags();

    if (!mounted) return;
    final tagName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Tag'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: tagController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g. work, ideas, recipe',
                prefixText: '#',
              ),
              onSubmitted: (val) => Navigator.of(context).pop(val.trim()),
            ),
            if (allTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Existing tags:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: allTags
                    .where(
                      (t) => !_currentNote.tags.any((nt) => nt.name == t.name),
                    )
                    .take(6)
                    .map(
                      (t) => ActionChip(
                        label: Text('#${t.name}'),
                        onPressed: () => Navigator.of(context).pop(t.name),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(tagController.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (tagName != null && tagName.isNotEmpty) {
      final tag = await _tagsRepo.findOrCreateTag(tagName);
      if (!_currentNote.tags.any((t) => t.id == tag.id)) {
        setState(() {
          _currentNote = _currentNote.copyWith(
            tags: [..._currentNote.tags, tag],
          );
        });
        _persistChanges();
      }
    }
  }

  void _removeTag(String tagId) {
    setState(() {
      _currentNote = _currentNote.copyWith(
        tags: _currentNote.tags.where((t) => t.id != tagId).toList(),
      );
    });
    _persistChanges();
  }

  // --- Colors & Folder Assignment ---
  void _showColorPicker() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = isDark
        ? AppColors.noteColorsDark
        : AppColors.noteColorsLight;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Note Color Accent',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _currentNote = _currentNote.copyWith(
                              colorId: 'default',
                            );
                          });
                          _persistChanges();
                          Navigator.of(context).pop();
                        },
                        child: const Text('Reset to Default'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 80,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: options.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, idx) {
                        final opt = options[idx];
                        final isSelected = _currentNote.colorId == opt.id;
                        final swatchColor = opt.id == 'default'
                            ? Theme.of(context).colorScheme.surface
                            : opt.color;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () {
                                setModalState(() {});
                                setState(() {
                                  _currentNote = _currentNote.copyWith(
                                    colorId: opt.id,
                                  );
                                });
                                _persistChanges();
                              },
                              borderRadius: BorderRadius.circular(24),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: isSelected ? 48 : 44,
                                height: isSelected ? 48 : 44,
                                decoration: BoxDecoration(
                                  color: swatchColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(
                                            context,
                                          ).colorScheme.outline.withAlpha(80),
                                    width: isSelected ? 3 : 1.5,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.primary.withAlpha(60),
                                            blurRadius: 8,
                                            spreadRadius: 1,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: isSelected
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 22,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              opt.name,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showFolderSelector() {
    showModalBottomSheet(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          ListTile(
            leading: const Icon(Icons.inbox_rounded),
            title: const Text('No Folder (Root / Inbox)'),
            selected: _currentNote.folderId == null,
            onTap: () {
              setState(() {
                _currentNote = _currentNote.copyWith(folderId: null);
              });
              _persistChanges();
              Navigator.of(context).pop();
            },
          ),
          const Divider(),
          ..._folders.map(
            (f) => ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(f.name),
              selected: _currentNote.folderId == f.id,
              onTap: () {
                setState(() {
                  _currentNote = _currentNote.copyWith(folderId: f.id);
                });
                _persistChanges();
                Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    );
  }

  void _shareNote() {
    final title = _titleController.text.trim();
    final body = _contentController.text;
    final text = '${title.isNotEmpty ? '$title\n\n' : ''}$body';
    SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autosaveDebouncer.cancel();
    _titleController.dispose();
    _contentController.dispose();
    _contentFocus.dispose();
    _scrollController.dispose();
    _findController.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final noteBgColor = AppColors.getNoteColor(_currentNote.colorId, isDark);
    final hasCustomColor = noteBgColor != Colors.transparent;

    final wordCount = MarkdownHelper.countWords(_contentController.text);
    final charCount = MarkdownHelper.countCharacters(_contentController.text);

    return PopScope(
      canPop: _isExiting,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _flushAndExit();
      },
      child: Scaffold(
        backgroundColor: hasCustomColor
            ? noteBgColor
            : theme.scaffoldBackgroundColor,
        appBar: _isDistractionFree
            ? null
            : AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Save & Back',
                  onPressed: _flushAndExit,
                ),
                backgroundColor: hasCustomColor
                    ? noteBgColor
                    : theme.appBarTheme.backgroundColor,
                titleSpacing: 0,
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildSaveStatusIndicator(),
                    if (_currentNote.isVault) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.withAlpha(30),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.green.withAlpha(90)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_rounded,
                              size: 12,
                              color: Colors.green,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'VAULT',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  IconButton(
                    icon: Icon(
                      _currentNote.isChecklist
                          ? Icons.notes_rounded
                          : Icons.checklist_rtl_rounded,
                    ),
                    tooltip: _currentNote.isChecklist
                        ? 'Switch to Note'
                        : 'Checklist Mode',
                    onPressed: _toggleChecklistMode,
                  ),
                  IconButton(
                    icon: Icon(
                      _currentNote.isPinned
                          ? Icons.push_pin
                          : Icons.push_pin_outlined,
                      color: _currentNote.isPinned
                          ? theme.colorScheme.primary
                          : null,
                    ),
                    tooltip: _currentNote.isPinned ? 'Unpin' : 'Pin Note',
                    onPressed: () {
                      setState(() {
                        _currentNote = _currentNote.copyWith(
                          isPinned: !_currentNote.isPinned,
                        );
                      });
                      _persistChanges();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.palette_outlined),
                    tooltip: 'Color Accent',
                    onPressed: _showColorPicker,
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (val) {
                      switch (val) {
                        case 'preview':
                          setState(() => _isPreviewMode = !_isPreviewMode);
                          break;
                        case 'reminder':
                          _scheduleReminder();
                          break;
                        case 'outline':
                          _showDocumentOutline();
                          break;
                        case 'stats':
                          NoteStatsSheet.show(
                            context,
                            note: _currentNote,
                            content: _contentController.text,
                          );
                          break;
                        case 'find_replace':
                          _toggleFindReplace();
                          break;
                        case 'color':
                          _showColorPicker();
                          break;
                        case 'folder':
                          _showFolderSelector();
                          break;
                        case 'tag':
                          _addTag();
                          break;
                        case 'attach':
                          _pickAttachment();
                          break;
                        case 'revisions':
                          showDialog(
                            context: context,
                            builder: (context) => RevisionsDialog(
                              noteId: _currentNote.id,
                              onRestore: (rev) {
                                _titleController.text = rev.title;
                                _contentController.text = rev.content;
                                _markUnsaved();
                              },
                            ),
                          );
                          break;
                        case 'distraction_free':
                          setState(() => _isDistractionFree = true);
                          break;
                        case 'duplicate':
                          _duplicateNote();
                          break;
                        case 'export_pdf':
                          _exportAsPdf();
                          break;
                        case 'export_md':
                          _exportAsMarkdown();
                          break;
                        case 'vault_toggle':
                          _toggleVaultStatus();
                          break;
                        case 'share':
                          _shareNote();
                          break;
                        case 'delete':
                          _confirmDelete();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'preview',
                        child: Row(
                          children: [
                            Icon(
                              _isPreviewMode
                                  ? Icons.edit_note_rounded
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isPreviewMode
                                  ? 'Switch to Edit'
                                  : 'Preview Note',
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'reminder',
                        child: Row(
                          children: [
                            Icon(Icons.alarm_add_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Schedule Reminder'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'outline',
                        child: Row(
                          children: [
                            Icon(Icons.toc_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Document Outline'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'stats',
                        child: Row(
                          children: [
                            Icon(Icons.analytics_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Stats & Reading Time'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'find_replace',
                        child: Text('Find & Replace'),
                      ),
                      const PopupMenuItem(
                        value: 'duplicate',
                        child: Text('Duplicate Note'),
                      ),
                      const PopupMenuItem(
                        value: 'export_pdf',
                        child: Row(
                          children: [
                            Icon(Icons.picture_as_pdf_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Export Styled PDF (.pdf)'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'export_md',
                        child: Text('Export Markdown (.md)'),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'vault_toggle',
                        child: Row(
                          children: [
                            Icon(
                              _currentNote.isVault
                                  ? Icons.lock_open_rounded
                                  : Icons.shield_rounded,
                              size: 18,
                              color: _currentNote.isVault
                                  ? Colors.grey
                                  : Colors.green,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _currentNote.isVault
                                  ? 'Move out of Vault'
                                  : 'Move to Protected Vault',
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'color',
                        child: Text('Color Accent'),
                      ),
                      const PopupMenuItem(
                        value: 'folder',
                        child: Text('Assign Folder'),
                      ),
                      const PopupMenuItem(value: 'tag', child: Text('Add Tag')),
                      const PopupMenuItem(
                        value: 'attach',
                        child: Text('Add Attachment'),
                      ),
                      const PopupMenuItem(
                        value: 'revisions',
                        child: Text('Version History'),
                      ),
                      const PopupMenuItem(
                        value: 'distraction_free',
                        child: Text('Distraction-Free Mode'),
                      ),
                      const PopupMenuItem(
                        value: 'share',
                        child: Text('Share Note'),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Move to Trash',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        body: SafeArea(
          child: Column(
            children: [
              if (_isFindReplaceVisible) _buildFindReplaceBar(theme),
              Expanded(
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  children: [
                    // Title Input
                    TextField(
                      controller: _titleController,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Note Title',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),

                    // Metadata badges: Folder, Tags, Timestamps
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_currentNote.folderId != null) ...[
                            InputChip(
                              avatar: const Icon(
                                Icons.folder_outlined,
                                size: 14,
                              ),
                              label: Text(
                                _folders
                                    .firstWhere(
                                      (f) => f.id == _currentNote.folderId,
                                      orElse: () => FolderModel(
                                        id: '',
                                        name: 'Folder',
                                        createdAt: DateTime.now(),
                                        updatedAt: DateTime.now(),
                                      ),
                                    )
                                    .name,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onPressed: _showFolderSelector,
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                          ..._currentNote.tags.map(
                            (t) => TagChip(
                              tag: t,
                              onDelete: () => _removeTag(t.id),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 14),
                            label: const Text(
                              'Tag',
                              style: TextStyle(fontSize: 11),
                            ),
                            onPressed: _addTag,
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 20),

                    // Body Content: Checklist vs Markdown vs Text Editor
                    if (_currentNote.isChecklist) ...[
                      ChecklistEditorView(
                        items: _currentNote.checklistItems,
                        onChanged: (updated) {
                          setState(() {
                            _currentNote = _currentNote.copyWith(
                              checklistItems: updated,
                            );
                          });
                          _persistChanges();
                        },
                      ),
                      const SizedBox(height: 16),
                    ] else if (_isPreviewMode) ...[
                      MarkdownBody(
                        data: _contentController.text.isEmpty
                            ? '*No content to preview*'
                            : _contentController.text,
                        selectable: true,
                      ),
                    ] else ...[
                      Listener(
                        behavior: HitTestBehavior.translucent,
                        onPointerDown: (e) {
                          _lastPointerDownDx = e.localPosition.dx;
                        },
                        child: TextField(
                          controller: _contentController,
                          focusNode: _contentFocus,
                          maxLines: null,
                          keyboardType: TextInputType.multiline,
                          onTap: () {
                            final cursor =
                                _contentController.selection.baseOffset;
                            final toggled = _contentController
                                .toggleChecklistAtOffset(
                                  cursor,
                                  tapDx: _lastPointerDownDx,
                                );
                            if (toggled) {
                              _persistChanges();
                              setState(() {});
                            }
                          },
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontSize: _fontSize,
                            height: 1.6,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Start writing...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],

                    // Attachments Display
                    if (_currentNote.attachments.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Attachments (${_currentNote.attachments.length})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildAttachmentsList(theme),
                    ],

                    // Backlinks Section (Obsidian / Knowledge graph links)
                    if (_backlinks.isNotEmpty || _outgoingLinks.isNotEmpty) ...[
                      const SizedBox(height: 32),
                      _buildLinksSection(theme),
                    ],

                    const SizedBox(height: 60),
                  ],
                ),
              ),

              // Distraction free exit FAB
              if (_isDistractionFree)
                Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FloatingActionButton.small(
                      onPressed: () =>
                          setState(() => _isDistractionFree = false),
                      tooltip: 'Exit Distraction-Free',
                      child: const Icon(Icons.fullscreen_exit_rounded),
                    ),
                  ),
                ),

              // Bottom word count footer & Markdown Toolbar
              if (!_isDistractionFree && !_isPreviewMode) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  color: theme.colorScheme.surface,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$wordCount words • $charCount chars • ${(wordCount / 200).ceil()} min read',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Edited ${DateFormatter.formatNoteDate(_currentNote.updatedAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                EditorToolbar(
                  onFormatStyle: _applyFormatStyle,
                  onBold: () => _wrapFormat('**'),
                  onItalic: () => _wrapFormat('*'),
                  onHighlight: () => _wrapFormat('=='),
                  onStrikethrough: () => _wrapFormat('~~'),
                  onHeading: () => _prefixFormat('## '),
                  onBulletList: () => _prefixFormat('- '),
                  onChecklist: _toggleChecklistCurrentLine,
                  onQuote: () => _prefixFormat('> '),
                  onCode: () => _wrapFormat('```\n', '\n```'),
                  onTable: _insertTable,
                  onLink: _insertLink,
                  onSlashCommand: _showSlashCommandsMenu,
                  onCallout: _showCalloutPicker,
                  onDrawing: _openDrawingCanvas,
                  onAudio: _openVoiceRecorder,
                  onColor: _showColorPicker,
                  onTag: _addTag,
                  onFontSize: _showFontSizeDialog,
                  onReminder: _scheduleReminder,
                  onUndo: _undo,
                  onRedo: _redo,
                  canUndo: _undoStack.length > 1,
                  canRedo: _redoStack.isNotEmpty,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSaveStatusIndicator() {
    switch (_saveStatus) {
      case SaveStatus.saving:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Saving...',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
          ],
        );
      case SaveStatus.unsaved:
        return const Text(
          'Unsaved',
          style: TextStyle(fontSize: 13, color: Colors.amber),
        );
      case SaveStatus.saved:
        return const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 14, color: Colors.green),
            SizedBox(width: 4),
            Text('Saved', style: TextStyle(fontSize: 13, color: Colors.grey)),
          ],
        );
    }
  }

  Widget _buildAttachmentsList(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _currentNote.attachments.map((att) {
        return FutureBuilder<File>(
          future: _attachmentStorage.getFile(att.filePath),
          builder: (context, snapshot) {
            final file = snapshot.data;
            final isImg = att.isImage && file != null && file.existsSync();
            return Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  InkWell(
                    onTap: () => _openAttachmentViewer(att),
                    child: Container(
                      width: 100,
                      height: 100,
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: isImg
                          ? Image.file(file, fit: BoxFit.cover)
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  att.isPdf
                                      ? Icons.picture_as_pdf_rounded
                                      : (att.mimeType.contains('audio')
                                            ? Icons.mic_rounded
                                            : Icons.insert_drive_file_rounded),
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(height: 4),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Text(
                                    att.filename,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 9),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: InkWell(
                      onTap: () async {
                        await _attachmentsRepo.deleteAttachment(att.id);
                        setState(() {
                          _currentNote = _currentNote.copyWith(
                            attachments: _currentNote.attachments
                                .where((a) => a.id != att.id)
                                .toList(),
                          );
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      }).toList(),
    );
  }

  Widget _buildLinksSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(80),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.share_location_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Knowledge Links & Backlinks',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (_backlinks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Linked here from (${_backlinks.length}):',
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            ..._backlinks.map(
              (n) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.arrow_back_rounded, size: 16),
                title: Text(n.title.isEmpty ? 'Untitled' : n.title),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => NoteEditorScreen(
                        initialNote: n,
                        vaultService: widget.vaultService,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (_outgoingLinks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Links to other notes (${_outgoingLinks.length}):',
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            ..._outgoingLinks.map(
              (n) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.arrow_forward_rounded, size: 16),
                title: Text(n.title.isEmpty ? 'Untitled' : n.title),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => NoteEditorScreen(
                        initialNote: n,
                        vaultService: widget.vaultService,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Move to Trash?',
      message: 'This note will be moved to Trash. You can restore it anytime.',
      confirmLabel: 'Move to Trash',
      isDestructive: true,
    );
    if (confirmed) {
      await _notesRepo.softDeleteNote(_currentNote.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Widget _buildFindReplaceBar(ThemeData theme) {
    final countText = _findMatches.isEmpty
        ? (_findController.text.isEmpty ? '' : '0 matches')
        : '${_currentMatchIdx + 1} of ${_findMatches.length}';

    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _findController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Find...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixText: countText,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up),
                tooltip: 'Previous match',
                onPressed: _findMatches.isNotEmpty ? _findPrev : null,
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down),
                tooltip: 'Next match',
                onPressed: _findMatches.isNotEmpty ? _findNext : null,
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Close find',
                onPressed: () => setState(() => _isFindReplaceVisible = false),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replaceController,
                  decoration: const InputDecoration(
                    hintText: 'Replace with...',
                    prefixIcon: Icon(Icons.find_replace, size: 20),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              TextButton(
                onPressed: _findMatches.isNotEmpty ? _replaceCurrent : null,
                child: const Text('Replace'),
              ),
              TextButton(
                onPressed: _findMatches.isNotEmpty ? _replaceAll : null,
                child: const Text('All'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openAttachmentViewer(AttachmentModel att) async {
    final file = await _attachmentStorage.getFile(att.filePath);
    if (!await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Attachment file not found on disk.')),
        );
      }
      return;
    }

    if (!mounted) return;

    if (att.isImage) {
      showDialog(
        context: context,
        builder: (context) => Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: Text(att.filename),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.share_rounded),
                  tooltip: 'Share Image',
                  onPressed: () {
                    SharePlus.instance.share(
                      ShareParams(files: [XFile(file.path)]),
                    );
                  },
                ),
              ],
            ),
            body: Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.file(file),
              ),
            ),
          ),
        ),
      );
    } else if (att.mimeType.contains('audio') ||
        att.filename.endsWith('.m4a') ||
        att.filename.endsWith('.mp3') ||
        att.filename.endsWith('.wav')) {
      WaveformAudioPlayerDialog.show(
        context: context,
        attachment: att,
        file: file,
      );
    } else {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(
                att.mimeType.contains('audio') || att.filename.endsWith('.m4a')
                    ? Icons.audiotrack_rounded
                    : Icons.insert_drive_file_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  att.filename,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Size: ${(att.fileSize / 1024).toStringAsFixed(1)} KB'),
              const SizedBox(height: 4),
              Text('Type: ${att.mimeType}'),
              const SizedBox(height: 4),
              Text('Created: ${DateFormatter.formatNoteDate(att.createdAt)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                SharePlus.instance.share(
                  ShareParams(text: att.filename, files: [XFile(file.path)]),
                );
              },
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share / Export'),
            ),
          ],
        ),
      );
    }
  }
}
