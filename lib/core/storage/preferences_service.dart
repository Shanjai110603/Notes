import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum NoteViewMode { grid, list }

enum NoteSortBy { updatedAt, createdAt, title }

enum SortOrder { ascending, descending }

/// Local JSON-file-backed preferences service (completely offline, zero cloud).
class PreferencesService {
  static final PreferencesService instance = PreferencesService._internal();
  PreferencesService._internal();

  Map<String, dynamic> _cache = {};
  bool _initialized = false;
  File? _file;

  /// In-memory initialization for unit/widget tests.
  void initForTest([Map<String, dynamic>? initialCache]) {
    _cache = initialCache != null
        ? Map<String, dynamic>.from(initialCache)
        : {};
    _initialized = true;
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      final dir = await _getStorageDir();
      _file = File(p.join(dir.path, 'app_preferences.json'));
      if (await _file!.exists()) {
        final content = await _file!.readAsString();
        _cache = Map<String, dynamic>.from(jsonDecode(content));
      }
    } catch (_) {
      _cache = {};
    }
    _initialized = true;
  }

  Future<Directory> _getStorageDir() async {
    if (Platform.isAndroid || Platform.isIOS) {
      return await getApplicationDocumentsDirectory();
    }
    return await getApplicationSupportDirectory().catchError((_) async {
      return Directory.systemTemp;
    });
  }

  Future<void> _save() async {
    if (_file != null) {
      await _file!.writeAsString(jsonEncode(_cache));
    }
  }

  // Theme mode
  String get themeMode => (_cache['theme_mode'] as String?) ?? 'system';
  Future<void> setThemeMode(String mode) async {
    _cache['theme_mode'] = mode;
    await _save();
  }

  // Privacy Screen in Recents (Android FLAG_SECURE)
  bool get isPrivacyScreenEnabled =>
      (_cache['privacy_screen_enabled'] as bool?) ?? false;
  Future<void> setPrivacyScreenEnabled(bool enabled) async {
    _cache['privacy_screen_enabled'] = enabled;
    await _save();
  }

  // View mode
  NoteViewMode get viewMode {
    final v = _cache['view_mode'] as String?;
    return v == 'list' ? NoteViewMode.list : NoteViewMode.grid;
  }

  Future<void> setViewMode(NoteViewMode mode) async {
    _cache['view_mode'] = mode == NoteViewMode.list ? 'list' : 'grid';
    await _save();
  }

  // Sorting
  NoteSortBy get sortBy {
    final s = _cache['sort_by'] as String?;
    switch (s) {
      case 'created_at':
        return NoteSortBy.createdAt;
      case 'title':
        return NoteSortBy.title;
      default:
        return NoteSortBy.updatedAt;
    }
  }

  Future<void> setSortBy(NoteSortBy sort) async {
    _cache['sort_by'] = sort == NoteSortBy.createdAt
        ? 'created_at'
        : sort == NoteSortBy.title
        ? 'title'
        : 'updated_at';
    await _save();
  }

  SortOrder get sortOrder {
    final o = _cache['sort_order'] as String?;
    return o == 'asc' ? SortOrder.ascending : SortOrder.descending;
  }

  Future<void> setSortOrder(SortOrder order) async {
    _cache['sort_order'] = order == SortOrder.ascending ? 'asc' : 'desc';
    await _save();
  }

  // First launch onboarding
  bool get hasSeenOnboarding => (_cache['seen_onboarding'] as bool?) ?? false;
  Future<void> setSeenOnboarding(bool seen) async {
    _cache['seen_onboarding'] = seen;
    await _save();
  }

  // Recent searches
  List<String> get recentSearches {
    final list = _cache['recent_searches'] as List<dynamic>?;
    return list?.map((e) => e.toString()).toList() ?? [];
  }

  Future<void> addRecentSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final current = recentSearches;
    current.remove(trimmed);
    current.insert(0, trimmed);
    if (current.length > 10) {
      current.removeRange(10, current.length);
    }
    _cache['recent_searches'] = current;
    await _save();
  }

  Future<void> clearRecentSearches() async {
    _cache['recent_searches'] = [];
    await _save();
  }
}
