import 'package:flutter/material.dart';
import '../../core/security/vault_service.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/note_card.dart';
import '../editor/screens/note_editor_screen.dart';
import '../notes/models/folder_model.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/folders_repository.dart';
import '../notes/repositories/notes_repository.dart';

/// Screen managing hierarchical folders, notebooks, and folder note browsing.
class FoldersScreen extends StatefulWidget {
  final VaultService? vaultService;
  final VoidCallback? onBack;
  final Widget? bottomNavigationBar;

  const FoldersScreen({
    super.key,
    this.vaultService,
    this.onBack,
    this.bottomNavigationBar,
  });

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> {
  final FoldersRepository _foldersRepo = FoldersRepository();
  final NotesRepository _notesRepo = NotesRepository();

  List<FolderModel> _folders = [];
  FolderModel? _selectedFolder;
  List<NoteModel> _folderNotes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFolders();
  }

  Future<void> _loadFolders() async {
    final list = await _foldersRepo.getFolders();
    if (mounted) {
      setState(() {
        _folders = list;
        _isLoading = false;
      });
      if (_selectedFolder != null) {
        _selectFolder(_selectedFolder!);
      }
    }
  }

  Future<void> _selectFolder(FolderModel folder) async {
    setState(() {
      _selectedFolder = folder;
      _isLoading = true;
    });
    final notes = await _notesRepo.getNotes(folderId: folder.id);
    if (mounted) {
      setState(() {
        _folderNotes = notes;
        _isLoading = false;
      });
    }
  }

  Future<void> _showCreateFolderDialog([FolderModel? parent]) async {
    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          parent != null ? 'New Sub-folder in ${parent.name}' : 'New Folder',
        ),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Folder name...',
            prefixIcon: Icon(Icons.folder_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(nameController.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty) {
      await _foldersRepo.createFolder(name: name, parentId: parent?.id);
      _loadFolders();
    }
  }

  Future<void> _deleteFolder(FolderModel folder) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete "${folder.name}"?',
      message:
          'Notes inside this folder will be moved to your general Inbox and will not be lost.',
      confirmLabel: 'Delete Folder',
      isDestructive: true,
    );

    if (confirmed) {
      await _foldersRepo.deleteFolder(folder.id, deleteNotesInside: false);
      if (_selectedFolder?.id == folder.id) {
        setState(() => _selectedFolder = null);
      }
      _loadFolders();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // If a folder is selected, show its notes
    if (_selectedFolder != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          setState(() => _selectedFolder = null);
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_selectedFolder!.name),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back to Folders',
              onPressed: () => setState(() => _selectedFolder = null),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.add_rounded),
                tooltip: 'New Note in Folder',
                onPressed: () {
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (context) => NoteEditorScreen(
                            initialFolderId: _selectedFolder!.id,
                            vaultService: widget.vaultService,
                          ),
                        ),
                      )
                      .then((_) => _selectFolder(_selectedFolder!));
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: 'Delete Folder',
                onPressed: () => _deleteFolder(_selectedFolder!),
              ),
            ],
          ),
          bottomNavigationBar: widget.bottomNavigationBar,
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _folderNotes.isEmpty
              ? EmptyState(
                  icon: Icons.folder_open_rounded,
                  title: 'Empty Folder',
                  description: 'No notes in this folder yet. Tap + to add one.',
                  actionLabel: 'Create Note in Folder',
                  onAction: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) => NoteEditorScreen(
                              initialFolderId: _selectedFolder!.id,
                              vaultService: widget.vaultService,
                            ),
                          ),
                        )
                        .then((_) => _selectFolder(_selectedFolder!));
                  },
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _folderNotes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final note = _folderNotes[index];
                    return NoteCard(
                      note: note,
                      onTap: () {
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (context) => NoteEditorScreen(
                                  initialNote: note,
                                  vaultService: widget.vaultService,
                                ),
                              ),
                            )
                            .then((_) => _selectFolder(_selectedFolder!));
                      },
                    );
                  },
                ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else if (widget.onBack != null) {
          widget.onBack!();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back to Notes',
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else if (widget.onBack != null) {
                widget.onBack!();
              }
            },
          ),
          title: const Text('Folders & Notebooks'),
          actions: [
            IconButton(
              icon: const Icon(Icons.create_new_folder_outlined),
              tooltip: 'New Folder',
              onPressed: () => _showCreateFolderDialog(),
            ),
          ],
        ),
        bottomNavigationBar: widget.bottomNavigationBar,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _folders.isEmpty
            ? EmptyState(
                icon: Icons.folder_outlined,
                title: 'Organize with Folders',
                description:
                    'Create nested folders and notebooks to keep your projects and thoughts structured.',
                actionLabel: 'Create First Folder',
                onAction: () => _showCreateFolderDialog(),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _folders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final folder = _folders[index];
                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: theme.colorScheme.outline.withAlpha(40),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.folder_rounded,
                          color: theme.colorScheme.primary,
                          size: 22,
                        ),
                      ),
                      title: Text(
                        folder.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onTap: () => _selectFolder(folder),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${folder.noteCount} notes',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded, size: 20),
                            onSelected: (val) {
                              if (val == 'subfolder') {
                                _showCreateFolderDialog(folder);
                              } else if (val == 'delete') {
                                _deleteFolder(folder);
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'subfolder',
                                child: Text('Add Sub-folder'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  'Delete',
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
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
      ),
    );
  }
}
