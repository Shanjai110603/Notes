import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../app/theme/app_colors.dart';
import '../../core/security/auth_service.dart';
import '../../core/security/security_service.dart';
import '../../core/security/vault_service.dart';
import '../../core/services/widget_sync_service.dart';
import '../../core/storage/preferences_service.dart';
import '../../core/utilities/date_formatter.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/note_card.dart';
import '../../core/widgets/quick_scratchpad_sheet.dart';
import '../../core/widgets/tag_chip.dart';
import '../backlinks/graph_view_screen.dart';
import '../backup/backup_restore_screen.dart';
import '../editor/screens/drawing_screen.dart';
import '../editor/screens/note_editor_screen.dart';
import '../editor/widgets/voice_recorder_dialog.dart';
import '../folders/folders_screen.dart';
import '../import_export/import_export_screen.dart';
import '../notes/models/folder_model.dart';
import '../notes/models/note_model.dart';
import '../notes/models/tag_model.dart';
import '../notes/repositories/attachments_repository.dart';
import '../notes/repositories/folders_repository.dart';
import '../notes/repositories/notes_repository.dart';
import '../notes/repositories/reminders_repository.dart';
import '../notes/repositories/tags_repository.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../templates/templates_screen.dart';
import '../trash/trash_screen.dart';
import '../vault/vault_screen.dart';

/// Main Home Dashboard Screen providing quick capture, pinned notes,
/// grid/list layouts, tags filtering, and drawer navigation.
class HomeScreen extends StatefulWidget {
  final ValueChanged<ThemeMode> onThemeChanged;
  final VaultService vaultService;
  final AuthService authService;

  const HomeScreen({
    super.key,
    required this.onThemeChanged,
    required this.vaultService,
    required this.authService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final NotesRepository _notesRepo = NotesRepository();
  final FoldersRepository _foldersRepo = FoldersRepository();
  final TagsRepository _tagsRepo = TagsRepository();
  final PreferencesService _prefs = PreferencesService.instance;

  int _currentNavIndex = 0;
  List<NoteModel> _notes = [];
  List<TagModel> _tags = [];
  List<FolderModel> _folders = [];
  String? _selectedTagId;
  String? _selectedFolderId;
  bool _isLoading = true;

  bool _isMultiSelect = false;
  final Set<String> _selectedNoteIds = {};
  int _remindersCount = 0;
  String _activeCategory = 'all';

  List<NoteModel> get _categoryFilteredNotes {
    if (_activeCategory == 'pinned') {
      return _notes.where((n) => n.isPinned).toList();
    } else if (_activeCategory == 'checklists') {
      return _notes.where((n) => n.isChecklist).toList();
    } else if (_activeCategory == 'sketches') {
      return _notes
          .where(
            (n) =>
                n.content.contains('![Sketch]') ||
                n.content.contains('![Drawing]'),
          )
          .toList();
    } else if (_activeCategory == 'voice') {
      return _notes
          .where(
            (n) =>
                n.content.contains('🎙️') ||
                n.content.contains('.m4a') ||
                n.content.contains('Voice Memo'),
          )
          .toList();
    }
    return _notes;
  }

  Future<void> _togglePin(NoteModel note) async {
    await _notesRepo.togglePin(note.id, !note.isPinned);
    _loadData();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    SecurityService.addActionListener(_onDynamicAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleHomeShortcut();
    });
  }

  @override
  void dispose() {
    SecurityService.removeActionListener(_onDynamicAction);
    super.dispose();
  }

  void _onDynamicAction(String action, String? noteId) {
    if (!mounted) return;
    _dispatchAction(action, noteId);
  }

  Future<void> _handleHomeShortcut() async {
    final action = await SecurityService.getInitialAction();
    if (!mounted || action == null) return;
    final noteId = await SecurityService.getInitialNoteId();
    _dispatchAction(action, noteId);
  }

  Future<void> _dispatchAction(String action, [String? noteId]) async {
    if (action == 'new_note') {
      _openEditor();
    } else if (action == 'new_checklist') {
      _openEditor(null, true);
    } else if (action == 'new_audio') {
      _openVoiceRecorder();
    } else if (action == 'daily_note') {
      _openDailyNote();
    } else if (action == 'open_note' && noteId != null && noteId.isNotEmpty) {
      final note = await _notesRepo.getNoteById(noteId);
      if (note != null && mounted) {
        _openEditor(note);
      }
    }
  }

  Future<void> _loadData() async {
    final notes = await _notesRepo.getNotes(
      tagId: _selectedTagId,
      folderId: _selectedFolderId,
      sortBy: _prefs.sortBy,
      sortOrder: _prefs.sortOrder,
    );
    final tags = await _tagsRepo.getTags();
    final folders = await _foldersRepo.getFolders();
    final upcoming = await RemindersRepository().getUpcomingReminders();

    if (mounted) {
      setState(() {
        _notes = notes;
        _tags = tags;
        _folders = folders;
        _remindersCount = upcoming.length;
        _isLoading = false;
      });
    }

    // Keep home screen widgets refreshed with active notes
    WidgetSyncService.sync(notes);
  }

  void _openEditor([NoteModel? note, bool isChecklist = false]) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => NoteEditorScreen(
              initialNote:
                  note ??
                  (isChecklist
                      ? NoteModel(
                          id: '',
                          title: '',
                          content: '',
                          isChecklist: true,
                          folderId: _selectedFolderId,
                          createdAt: DateTime.now(),
                          updatedAt: DateTime.now(),
                        )
                      : null),
              initialFolderId: _selectedFolderId,
              vaultService: widget.vaultService,
            ),
          ),
        )
        .then((_) => _loadData());
  }

  void _enterMultiSelect(String noteId) {
    setState(() {
      _isMultiSelect = true;
      _selectedNoteIds.add(noteId);
    });
  }

  void _toggleSelectNote(String noteId) {
    setState(() {
      if (_selectedNoteIds.contains(noteId)) {
        _selectedNoteIds.remove(noteId);
        if (_selectedNoteIds.isEmpty) _isMultiSelect = false;
      } else {
        _selectedNoteIds.add(noteId);
      }
    });
  }

  void _selectAll() {
    setState(() {
      _selectedNoteIds.addAll(_notes.map((n) => n.id));
    });
  }

  void _exitMultiSelect() {
    setState(() {
      _isMultiSelect = false;
      _selectedNoteIds.clear();
    });
  }

  Future<void> _bulkTogglePin() async {
    final allPinned = _notes
        .where((n) => _selectedNoteIds.contains(n.id))
        .every((n) => n.isPinned);
    for (final id in _selectedNoteIds) {
      await _notesRepo.togglePin(id, !allPinned);
    }
    _exitMultiSelect();
    _loadData();
  }

  Future<void> _bulkArchive() async {
    for (final id in _selectedNoteIds) {
      await _notesRepo.toggleArchive(id, true);
    }
    _exitMultiSelect();
    _loadData();
  }

  Future<void> _bulkDelete() async {
    for (final id in _selectedNoteIds) {
      await _notesRepo.softDeleteNote(id);
    }
    _exitMultiSelect();
    _loadData();
  }

  void _bulkChangeColor() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = isDark
        ? AppColors.noteColorsDark
        : AppColors.noteColorsLight;
    showModalBottomSheet(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Change Color for ${_selectedNoteIds.length} Notes',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: options.map((opt) {
                return InkWell(
                  onTap: () async {
                    final nav = Navigator.of(context);
                    for (final id in _selectedNoteIds) {
                      final n = await _notesRepo.getNoteById(id);
                      if (n != null) {
                        await _notesRepo.updateNote(
                          n.copyWith(colorId: opt.id),
                        );
                      }
                    }
                    _exitMultiSelect();
                    _loadData();
                    if (mounted) nav.pop();
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: opt.id == 'default'
                          ? Theme.of(context).colorScheme.surface
                          : opt.color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.outline.withAlpha(80),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDrawingScreen() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (context) => const DrawingScreen()),
    );
    if (result != null && mounted) {
      final file = result['file'] as File;
      final filename = result['filename'] as String;
      final now = DateTime.now();

      final note = await _notesRepo.createNote(
        NoteModel(
          id: const Uuid().v4(),
          title: 'Sketch Note',
          content: '![Sketch](${file.path})',
          folderId: _selectedFolderId,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final attRepo = AttachmentsRepository();
      await attRepo.addAttachment(
        noteId: note.id,
        filePath: file.path,
        filename: filename,
        mimeType: 'image/png',
      );

      _loadData();
      _openEditor(note);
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
      final sec = result['durationSeconds'] as int;
      final now = DateTime.now();

      final note = await _notesRepo.createNote(
        NoteModel(
          id: const Uuid().v4(),
          title: 'Voice Memo (${sec}s)',
          content: '🎙️ **Voice Memo** (${sec}s)\n',
          folderId: _selectedFolderId,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final attRepo = AttachmentsRepository();
      await attRepo.addAttachment(
        noteId: note.id,
        filePath: file.path,
        filename: filename,
        mimeType: 'audio/m4a',
      );

      _loadData();
      _openEditor(note);
    }
  }

  Future<void> _openDailyNote() async {
    final note = await _notesRepo.getOrCreateDailyNote();
    _loadData();
    _openEditor(note);
  }

  void _openVault() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => VaultScreen(
              vaultService: widget.vaultService,
              authService: widget.authService,
            ),
          ),
        )
        .then((_) => _loadData());
  }

  void _openTrash() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const TrashScreen()))
        .then((_) => _loadData());
  }

  void _openTemplates() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) =>
                TemplatesScreen(vaultService: widget.vaultService),
          ),
        )
        .then((_) => _loadData());
  }

  void _openBackups() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const BackupRestoreScreen()),
        )
        .then((_) => _loadData());
  }

  void _openImportExport() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const ImportExportScreen()),
        )
        .then((_) => _loadData());
  }

  Future<void> _showRemindersSheet() async {
    final upcoming = await RemindersRepository().getUpcomingReminders();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.alarm_rounded, color: Colors.amber),
                  const SizedBox(width: 8),
                  Text(
                    'Scheduled Reminders (${upcoming.length})',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (upcoming.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No upcoming reminders scheduled.\nTap the alarm icon inside any note to set one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: upcoming.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final r = upcoming[i];
                      final dt = DateTime.fromMillisecondsSinceEpoch(
                        r['reminder_time'] as int,
                      );
                      return ListTile(
                        leading: const Icon(
                          Icons.alarm_on_rounded,
                          color: Colors.amber,
                        ),
                        title: Text(
                          r['note_title'] as String? ?? 'Untitled Note',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${DateFormatter.formatDate(dt)} at ${TimeOfDay.fromDateTime(dt).format(context)}',
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                        ),
                        onTap: () async {
                          Navigator.pop(context);
                          final note = await _notesRepo.getNoteById(
                            r['note_id'] as String,
                          );
                          if (note != null) _openEditor(note);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavigationBar() {
    return NavigationBar(
      selectedIndex: _currentNavIndex,
      onDestinationSelected: (index) {
        setState(() => _currentNavIndex = index);
      },
      destinations: const [
        NavigationDestination(icon: Icon(Icons.notes_rounded), label: 'Notes'),
        NavigationDestination(
          icon: Icon(Icons.folder_outlined),
          selectedIcon: Icon(Icons.folder_rounded),
          label: 'Folders',
        ),
        NavigationDestination(
          icon: Icon(Icons.bubble_chart_outlined),
          selectedIcon: Icon(Icons.bubble_chart_rounded),
          label: 'Graph',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings_rounded),
          label: 'Settings',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Multi-tab navigation support with back buttons and persistent navigation bar
    if (_currentNavIndex == 1) {
      return FoldersScreen(
        vaultService: widget.vaultService,
        onBack: () => setState(() => _currentNavIndex = 0),
        bottomNavigationBar: _buildNavigationBar(),
      );
    } else if (_currentNavIndex == 2) {
      return GraphViewScreen(
        vaultService: widget.vaultService,
        onBack: () => setState(() => _currentNavIndex = 0),
        bottomNavigationBar: _buildNavigationBar(),
      );
    } else if (_currentNavIndex == 3) {
      return SettingsScreen(
        onThemeChanged: widget.onThemeChanged,
        vaultService: widget.vaultService,
        authService: widget.authService,
        onBack: () => setState(() => _currentNavIndex = 0),
        bottomNavigationBar: _buildNavigationBar(),
      );
    }

    final theme = Theme.of(context);
    final isGrid = _prefs.viewMode == NoteViewMode.grid;
    final filteredNotes = _categoryFilteredNotes;
    final pinnedNotes = _activeCategory == 'pinned'
        ? filteredNotes
        : filteredNotes.where((n) => n.isPinned).toList();
    final regularNotes = _activeCategory == 'pinned'
        ? <NoteModel>[]
        : filteredNotes.where((n) => !n.isPinned).toList();

    return PopScope(
      canPop: !_isMultiSelect,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isMultiSelect) {
          _exitMultiSelect();
        }
      },
      child: Scaffold(
        appBar: _isMultiSelect
            ? AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Cancel Selection',
                  onPressed: _exitMultiSelect,
                ),
                title: Text(
                  '${_selectedNoteIds.length} selected',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.select_all_rounded),
                    tooltip: 'Select All',
                    onPressed: _selectAll,
                  ),
                  IconButton(
                    icon: const Icon(Icons.push_pin_outlined),
                    tooltip: 'Pin / Unpin',
                    onPressed: _bulkTogglePin,
                  ),
                  IconButton(
                    icon: const Icon(Icons.palette_outlined),
                    tooltip: 'Change Color',
                    onPressed: _bulkChangeColor,
                  ),
                  IconButton(
                    icon: const Icon(Icons.archive_outlined),
                    tooltip: 'Archive',
                    onPressed: _bulkArchive,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    tooltip: 'Move to Trash',
                    onPressed: _bulkDelete,
                  ),
                ],
              )
            : AppBar(
                titleSpacing: 8,
                title: InkWell(
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                SearchScreen(vaultService: widget.vaultService),
                          ),
                        )
                        .then((_) => _loadData());
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withAlpha(140),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.colorScheme.outline.withAlpha(50),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant.withAlpha(
                            180,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedFolderId != null
                                ? 'Search in ${_folders.firstWhere(
                                    (f) => f.id == _selectedFolderId,
                                    orElse: () => FolderModel(id: '', name: 'Notes', createdAt: DateTime.now(), updatedAt: DateTime.now()),
                                  ).name}...'
                                : 'Search notes, tags, checklists...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.normal,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withAlpha(180),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    icon: Icon(
                      isGrid
                          ? Icons.view_agenda_outlined
                          : Icons.grid_view_outlined,
                    ),
                    tooltip: isGrid ? 'List View' : 'Grid View',
                    onPressed: () {
                      _prefs.setViewMode(
                        isGrid ? NoteViewMode.list : NoteViewMode.grid,
                      );
                      setState(() {});
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.shield_outlined),
                    tooltip: 'Protected Vault',
                    onPressed: _openVault,
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.sort_rounded),
                    tooltip: 'Sort Notes',
                    onSelected: (val) {
                      if (val == 'updated') {
                        _prefs.setSortBy(NoteSortBy.updatedAt);
                      } else if (val == 'created') {
                        _prefs.setSortBy(NoteSortBy.createdAt);
                      } else if (val == 'title') {
                        _prefs.setSortBy(NoteSortBy.title);
                      }
                      _loadData();
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'updated',
                        child: Text('Date Modified'),
                      ),
                      const PopupMenuItem(
                        value: 'created',
                        child: Text('Date Created'),
                      ),
                      const PopupMenuItem(
                        value: 'title',
                        child: Text('Title (A-Z)'),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                ],
              ),
        drawer: _isMultiSelect ? null : _buildDrawer(theme),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadData,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  children: [
                    // Samsung One UI Ergonomic Header
                    Padding(
                      padding: const EdgeInsets.only(
                        top: 4,
                        bottom: 12,
                        left: 4,
                        right: 4,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            _selectedFolderId != null
                                ? (_folders
                                      .firstWhere(
                                        (f) => f.id == _selectedFolderId,
                                        orElse: () => FolderModel(
                                          id: '',
                                          name: 'Notes',
                                          createdAt: DateTime.now(),
                                          updatedAt: DateTime.now(),
                                        ),
                                      )
                                      .name)
                                : 'All Notes',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withAlpha(25),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_notes.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Quick capture input bar (Google Keep style)
                    _buildQuickCaptureBar(theme),
                    const SizedBox(height: 12),

                    // Category and Tags horizontal filter strip (Samsung Notes & Notion inspired)
                    _buildCategoryFilterStrip(theme),
                    const SizedBox(height: 14),

                    // Quick Access Hub (Direct shortcuts to Vault, Reminders, Templates, Backups, Export, Trash)
                    _buildQuickAccessHub(theme),
                    const SizedBox(height: 16),

                    // Pinned Notes section
                    if (pinnedNotes.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, left: 4),
                        child: Text(
                          'PINNED',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      _buildNotesGridOrList(pinnedNotes, isGrid),
                      const SizedBox(height: 20),
                      if (regularNotes.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, left: 4),
                          child: Text(
                            'OTHERS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],

                    // Regular Notes section
                    if (regularNotes.isNotEmpty) ...[
                      _buildNotesGridOrList(regularNotes, isGrid),
                    ] else if (pinnedNotes.isEmpty) ...[
                      EmptyState(
                        imageAsset: 'assets/images/empty_state.png',
                        icon: Icons.note_add_outlined,
                        title: 'Capture your thoughts',
                        description:
                            'Notes, checklists, ideas, and links you create will appear here offline.',
                        actionLabel: 'Create First Note',
                        onAction: () => _openEditor(),
                      ),
                    ],
                    const SizedBox(height: 80),
                  ],
                ),
              ),
        bottomNavigationBar: _buildNavigationBar(),
        floatingActionButton: FloatingActionButton(
          onPressed: _showCreateOptionsSheet,
          tooltip: 'Create New...',
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(Icons.edit_note_rounded, size: 28),
        ),
      ),
    );
  }

  void _showCreateOptionsSheet() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 80 : 30),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. One UI Center Drag Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withAlpha(45),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),

                  // 2. Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create Note',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Choose format for your next idea',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 3. Bento 2-Column Action Cards Grid
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final itemWidth = (constraints.maxWidth - 12) / 2;
                      final actions = [
                        _CreateOption(
                          title: 'Text Note',
                          subtitle: 'Markdown & visual text',
                          icon: Icons.notes_rounded,
                          accentColor: const Color(0xFF2196F3),
                          onTap: () {
                            Navigator.pop(context);
                            _openEditor();
                          },
                        ),
                        _CreateOption(
                          title: 'Checklist',
                          subtitle: 'Interactive tasks & to-dos',
                          icon: Icons.check_box_outlined,
                          accentColor: const Color(0xFF4CAF50),
                          onTap: () {
                            Navigator.pop(context);
                            _openEditor(null, true);
                          },
                        ),
                        _CreateOption(
                          title: 'Drawing',
                          subtitle: 'Sketch & canvas doodle',
                          icon: Icons.draw_rounded,
                          accentColor: const Color(0xFF9C27B0),
                          onTap: () {
                            Navigator.pop(context);
                            _openDrawingScreen();
                          },
                        ),
                        _CreateOption(
                          title: 'Voice Memo',
                          subtitle: 'Record offline speech',
                          icon: Icons.mic_rounded,
                          accentColor: const Color(0xFFE91E63),
                          onTap: () {
                            Navigator.pop(context);
                            _openVoiceRecorder();
                          },
                        ),
                        _CreateOption(
                          title: 'Daily Journal',
                          subtitle: 'Day plan & reflection',
                          icon: Icons.calendar_today_rounded,
                          accentColor: const Color(0xFF3F51B5),
                          onTap: () {
                            Navigator.pop(context);
                            _openDailyNote();
                          },
                        ),
                        _CreateOption(
                          title: 'Template',
                          subtitle: '10 Built-in frameworks',
                          icon: Icons.dashboard_customize_outlined,
                          accentColor: const Color(0xFFFF9800),
                          onTap: () {
                            Navigator.pop(context);
                            _openTemplates();
                          },
                        ),
                      ];

                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: actions
                            .map(
                              (opt) => SizedBox(
                                width: itemWidth,
                                child: _buildCreateOptionCard(
                                  theme,
                                  isDark,
                                  opt,
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreateOptionCard(
    ThemeData theme,
    bool isDark,
    _CreateOption opt,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          opt.onTap();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isDark
                ? opt.accentColor.withAlpha(24)
                : opt.accentColor.withAlpha(16),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark
                  ? opt.accentColor.withAlpha(60)
                  : opt.accentColor.withAlpha(45),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: opt.accentColor.withAlpha(isDark ? 50 : 35),
                  shape: BoxShape.circle,
                ),
                child: Icon(opt.icon, color: opt.accentColor, size: 20),
              ),
              const SizedBox(height: 10),
              Text(
                opt.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                opt.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.25,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickCaptureBar(ThemeData theme) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: theme.colorScheme.outline.withAlpha(60)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          QuickScratchpadSheet.show(
            context,
            folderId: _selectedFolderId,
            onNoteSaved: _loadData,
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Quick scratchpad: capture idea...',
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant.withAlpha(180),
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                tooltip: 'Full Editor',
                onPressed: () => _openEditor(),
              ),
              IconButton(
                icon: const Icon(Icons.check_box_outlined, size: 20),
                tooltip: 'New Checklist',
                onPressed: () => _openEditor(null, true),
              ),
              IconButton(
                icon: const Icon(
                  Icons.calendar_today_rounded,
                  size: 20,
                  color: Colors.indigo,
                ),
                tooltip: "Today's Daily Note",
                onPressed: _openDailyNote,
              ),
              IconButton(
                icon: const Icon(
                  Icons.draw_rounded,
                  size: 20,
                  color: Colors.deepPurple,
                ),
                tooltip: 'Sketch & Draw',
                onPressed: _openDrawingScreen,
              ),
              IconButton(
                icon: const Icon(
                  Icons.mic_rounded,
                  size: 20,
                  color: Colors.red,
                ),
                tooltip: 'Record Voice Memo',
                onPressed: _openVoiceRecorder,
              ),
              IconButton(
                icon: const Icon(Icons.dashboard_customize_outlined, size: 20),
                tooltip: 'Templates',
                onPressed: _openTemplates,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilterStrip(ThemeData theme) {
    final categories = [
      {
        'id': 'all',
        'label': 'All',
        'icon': Icons.notes_rounded,
        'count': _notes.length,
      },
      {
        'id': 'pinned',
        'label': 'Pinned',
        'icon': Icons.push_pin_rounded,
        'count': _notes.where((n) => n.isPinned).length,
      },
      {
        'id': 'checklists',
        'label': 'Checklists',
        'icon': Icons.check_box_outlined,
        'count': _notes.where((n) => n.isChecklist).length,
      },
      {
        'id': 'sketches',
        'label': 'Sketches',
        'icon': Icons.draw_rounded,
        'count': _notes
            .where(
              (n) =>
                  n.content.contains('![Sketch]') ||
                  n.content.contains('![Drawing]'),
            )
            .length,
      },
      {
        'id': 'voice',
        'label': 'Voice',
        'icon': Icons.mic_rounded,
        'count': _notes
            .where(
              (n) =>
                  n.content.contains('🎙️') ||
                  n.content.contains('.m4a') ||
                  n.content.contains('Voice Memo'),
            )
            .length,
      },
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final cat in categories) ...[
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                showCheckmark: false,
                avatar: Icon(
                  cat['icon'] as IconData,
                  size: 16,
                  color: _activeCategory == cat['id']
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      cat['label'] as String,
                      style: TextStyle(
                        fontWeight: _activeCategory == cat['id']
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${cat['count']}',
                      style: TextStyle(
                        fontSize: 11,
                        color: _activeCategory == cat['id']
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant.withAlpha(150),
                      ),
                    ),
                  ],
                ),
                selected: _activeCategory == cat['id'],
                onSelected: (_) {
                  setState(() => _activeCategory = cat['id'] as String);
                },
              ),
            ),
          ],
          if (_tags.isNotEmpty) ...[
            Container(
              height: 24,
              width: 1,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: theme.colorScheme.outline.withAlpha(50),
            ),
            ..._tags.map(
              (t) => Padding(
                padding: const EdgeInsets.only(left: 6),
                child: TagChip(
                  tag: t,
                  isSelected: _selectedTagId == t.id,
                  onTap: () {
                    setState(() {
                      _selectedTagId = _selectedTagId == t.id ? null : t.id;
                    });
                    _loadData();
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickAccessHub(ThemeData theme) {
    final hubItems = [
      _HubItem(
        title: 'Daily Note',
        subtitle: "Today's Log",
        icon: Icons.calendar_today_rounded,
        color: Colors.indigo.shade600,
        onTap: _openDailyNote,
      ),
      _HubItem(
        title: 'Vault',
        subtitle: 'Protected',
        icon: Icons.shield_rounded,
        color: Colors.blue.shade700,
        onTap: _openVault,
      ),
      _HubItem(
        title: 'Reminders',
        subtitle: _remindersCount > 0 ? '$_remindersCount Due' : 'Schedule',
        icon: Icons.alarm_rounded,
        color: Colors.amber.shade800,
        badge: _remindersCount > 0 ? '$_remindersCount' : null,
        onTap: _showRemindersSheet,
      ),
      _HubItem(
        title: 'Templates',
        subtitle: '10 Built-in',
        icon: Icons.dashboard_customize_outlined,
        color: Colors.purple.shade600,
        onTap: _openTemplates,
      ),
      _HubItem(
        title: 'Backup',
        subtitle: 'ZIP Backup',
        icon: Icons.cloud_download_outlined,
        color: Colors.teal.shade700,
        onTap: _openBackups,
      ),
      _HubItem(
        title: 'Import/Export',
        subtitle: 'Markdown',
        icon: Icons.import_export_rounded,
        color: Colors.deepPurple.shade600,
        onTap: _openImportExport,
      ),
      _HubItem(
        title: 'Trash',
        subtitle: 'Recovery',
        icon: Icons.delete_outline_rounded,
        color: Colors.red.shade700,
        onTap: _openTrash,
      ),
    ];

    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: hubItems.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final item = hubItems[i];
          return InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withAlpha(80),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: theme.colorScheme.outline.withAlpha(40),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: item.color.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, color: item.color, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (item.badge != null) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade800,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                item.badge!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        item.subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurfaceVariant.withAlpha(
                            180,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNotesGridOrList(List<NoteModel> notesList, bool isGrid) {
    if (!isGrid) {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: notesList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final note = notesList[index];
          return NoteCard(
            note: note,
            isSelected: _selectedNoteIds.contains(note.id),
            isMultiSelectMode: _isMultiSelect,
            onPinToggle: () => _togglePin(note),
            onTap: () {
              if (_isMultiSelect) {
                _toggleSelectNote(note.id);
              } else {
                _openEditor(note);
              }
            },
            onLongPress: () {
              if (_isMultiSelect) {
                _toggleSelectNote(note.id);
              } else {
                _enterMultiSelect(note.id);
              }
            },
          );
        },
      );
    }

    // 2-Column Responsive Staggered Layout
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: [
              for (int i = 0; i < notesList.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NoteCard(
                    note: notesList[i],
                    isSelected: _selectedNoteIds.contains(notesList[i].id),
                    isMultiSelectMode: _isMultiSelect,
                    onPinToggle: () => _togglePin(notesList[i]),
                    onTap: () {
                      if (_isMultiSelect) {
                        _toggleSelectNote(notesList[i].id);
                      } else {
                        _openEditor(notesList[i]);
                      }
                    },
                    onLongPress: () {
                      if (_isMultiSelect) {
                        _toggleSelectNote(notesList[i].id);
                      } else {
                        _enterMultiSelect(notesList[i].id);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: [
              for (int i = 1; i < notesList.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NoteCard(
                    note: notesList[i],
                    isSelected: _selectedNoteIds.contains(notesList[i].id),
                    isMultiSelectMode: _isMultiSelect,
                    onPinToggle: () => _togglePin(notesList[i]),
                    onTap: () {
                      if (_isMultiSelect) {
                        _toggleSelectNote(notesList[i].id);
                      } else {
                        _openEditor(notesList[i]);
                      }
                    },
                    onLongPress: () {
                      if (_isMultiSelect) {
                        _toggleSelectNote(notesList[i].id);
                      } else {
                        _enterMultiSelect(notesList[i].id);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDrawer(ThemeData theme) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Project Notes',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Private • Offline-First',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer.withAlpha(200),
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.notes_rounded),
            title: const Text('All Notes'),
            selected: _selectedFolderId == null,
            onTap: () {
              Navigator.of(context).pop();
              setState(() {
                _selectedFolderId = null;
                _selectedTagId = null;
              });
              _loadData();
            },
          ),
          ListTile(
            leading: const Icon(
              Icons.calendar_today_rounded,
              color: Colors.indigo,
            ),
            title: const Text("Today's Daily Note"),
            onTap: () {
              Navigator.of(context).pop();
              _openDailyNote();
            },
          ),
          ListTile(
            leading: const Icon(Icons.dashboard_customize_outlined),
            title: const Text('Templates'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) =>
                          TemplatesScreen(vaultService: widget.vaultService),
                    ),
                  )
                  .then((_) => _loadData());
            },
          ),
          ListTile(
            leading: const Icon(Icons.shield_rounded),
            title: const Text('Protected Vault'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) => VaultScreen(
                        vaultService: widget.vaultService,
                        authService: widget.authService,
                      ),
                    ),
                  )
                  .then((_) => _loadData());
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded),
            title: const Text('Trash'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) => const TrashScreen(),
                    ),
                  )
                  .then((_) => _loadData());
            },
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'FOLDERS',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ..._folders.map(
            (f) => ListTile(
              dense: true,
              leading: const Icon(Icons.folder_outlined, size: 20),
              title: Text(f.name),
              trailing: Text(
                '${f.noteCount}',
                style: theme.textTheme.bodySmall,
              ),
              selected: _selectedFolderId == f.id,
              onTap: () {
                Navigator.of(context).pop();
                setState(() => _selectedFolderId = f.id);
                _loadData();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HubItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? badge;
  final VoidCallback onTap;

  const _HubItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.badge,
    required this.onTap,
  });
}

class _CreateOption {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _CreateOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });
}
