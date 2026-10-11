import 'package:flutter/material.dart';
import '../../core/security/vault_service.dart';
import '../../core/storage/preferences_service.dart';
import '../../core/utilities/debounce.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/note_card.dart';
import '../editor/screens/note_editor_screen.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/notes_repository.dart';

/// Universal search screen querying note titles, Markdown content,
/// checklist items, and tags with instant debounced filtering.
class SearchScreen extends StatefulWidget {
  final VaultService? vaultService;

  const SearchScreen({super.key, this.vaultService});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final NotesRepository _notesRepo = NotesRepository();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  late final Debouncer _debouncer;

  List<NoteModel> _results = [];
  List<String> _recentSearches = [];
  bool _isLoading = false;
  bool _includeArchived = true;
  bool _includeTrash = false;
  String _filterType = 'all'; // 'all', 'notes', 'checklists'

  @override
  void initState() {
    super.initState();
    _debouncer = Debouncer(delay: const Duration(milliseconds: 250));
    _recentSearches = PreferencesService.instance.recentSearches;
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _results = [];
        _isLoading = false;
      });
      return;
    }

    setState(() => _isLoading = true);
    _debouncer.run(() => _performSearch(query));
  }

  Future<void> _performSearch(String query) async {
    final list = await _notesRepo.searchNotes(
      query,
      includeArchived: _includeArchived,
      includeTrash: _includeTrash,
    );

    // If Vault is unlocked, securely search decrypted vault notes in-memory
    // without leaking plaintext to disk FTS index.
    final matchingVaultNotes = <NoteModel>[];
    if (widget.vaultService != null && widget.vaultService!.isUnlocked) {
      final vaultNotes = await _notesRepo.getNotes(isVault: true);
      final qLower = query.toLowerCase();
      for (final vn in vaultNotes) {
        try {
          final decrypted = widget.vaultService!.decryptNote(vn);
          final titleMatch = decrypted.title.toLowerCase().contains(qLower);
          final contentMatch = decrypted.content.toLowerCase().contains(qLower);
          final tagMatch = decrypted.tags.any(
            (t) => t.name.toLowerCase().contains(qLower),
          );
          if (titleMatch || contentMatch || tagMatch) {
            matchingVaultNotes.add(decrypted);
          }
        } catch (_) {}
      }
    }

    final combined = [...matchingVaultNotes, ...list];

    // Apply type filter in memory
    var filtered = combined;
    if (_filterType == 'notes') {
      filtered = combined.where((n) => !n.isChecklist).toList();
    } else if (_filterType == 'checklists') {
      filtered = combined.where((n) => n.isChecklist).toList();
    }

    if (query.isNotEmpty) {
      await PreferencesService.instance.addRecentSearch(query);
      if (mounted) {
        _recentSearches = PreferencesService.instance.recentSearches;
      }
    }

    if (mounted) {
      setState(() {
        _results = filtered;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _debouncer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _searchController,
          focusNode: _searchFocus,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Search notes, tasks, tags...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _searchController.clear();
                      _searchFocus.requestFocus();
                    },
                  )
                : null,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
      body: Column(
        children: [
          // Filter Chips Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _filterType == 'all',
                  onSelected: (_) {
                    setState(() => _filterType = 'all');
                    _performSearch(_searchController.text.trim());
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Notes'),
                  selected: _filterType == 'notes',
                  onSelected: (_) {
                    setState(() => _filterType = 'notes');
                    _performSearch(_searchController.text.trim());
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Checklists'),
                  selected: _filterType == 'checklists',
                  onSelected: (_) {
                    setState(() => _filterType = 'checklists');
                    _performSearch(_searchController.text.trim());
                  },
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Include Archive'),
                  selected: _includeArchived,
                  onSelected: (val) {
                    setState(() => _includeArchived = val);
                    _performSearch(_searchController.text.trim());
                  },
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Include Trash'),
                  selected: _includeTrash,
                  onSelected: (val) {
                    setState(() => _includeTrash = val);
                    _performSearch(_searchController.text.trim());
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Search Results
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : query.isEmpty
                ? (_recentSearches.isNotEmpty
                      ? ListView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Recent Searches',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await PreferencesService.instance
                                        .clearRecentSearches();
                                    setState(() {
                                      _recentSearches = [];
                                    });
                                  },
                                  child: const Text('Clear All'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _recentSearches.map((term) {
                                return ActionChip(
                                  avatar: const Icon(
                                    Icons.history_rounded,
                                    size: 16,
                                  ),
                                  label: Text(term),
                                  onPressed: () {
                                    _searchController.text = term;
                                    _searchController.selection =
                                        TextSelection.fromPosition(
                                          TextPosition(offset: term.length),
                                        );
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        )
                      : const EmptyState(
                          icon: Icons.search_rounded,
                          title: 'Universal Local Search',
                          description:
                              'Quickly find notes, Markdown body text, checklists, and tags entirely on-device.',
                        ))
                : _results.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matching notes found',
                    description:
                        'No notes found for "$query". Try adjusting your filters or terms.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _results.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final note = _results[index];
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
                              .then((_) {
                                _performSearch(_searchController.text.trim());
                              });
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
