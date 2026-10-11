import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/storage/attachment_storage.dart';
import '../../../core/storage/preferences_service.dart';
import '../models/note_model.dart';
import '../models/checklist_item_model.dart';
import '../models/tag_model.dart';
import '../models/note_revision_model.dart';
import '../models/attachment_model.dart';

/// Repository handling Note CRUD, soft deletion, trash recovery,
/// FTS5 search, revision histories, and bidirectional link mapping.
class NotesRepository {
  final AppDatabase _dbManager;
  final AttachmentStorage _attachmentStorage;

  NotesRepository({
    AppDatabase? dbManager,
    AttachmentStorage? attachmentStorage,
  }) : _dbManager = dbManager ?? AppDatabase.instance,
       _attachmentStorage = attachmentStorage ?? AttachmentStorage.instance;

  Future<Database> get _db => _dbManager.database;

  /// Fetches notes based on filters and sorting criteria.
  Future<List<NoteModel>> getNotes({
    String? folderId,
    String? tagId,
    bool? isPinned,
    bool isArchived = false,
    bool isTrashed = false,
    bool? isVault,
    NoteSortBy sortBy = NoteSortBy.updatedAt,
    SortOrder sortOrder = SortOrder.descending,
    int? limit,
    int? offset,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];

    // Status filters
    whereClauses.add('n.is_trashed = ?');
    whereArgs.add(isTrashed ? 1 : 0);

    if (!isTrashed) {
      whereClauses.add('n.is_archived = ?');
      whereArgs.add(isArchived ? 1 : 0);
    }

    if (isPinned != null) {
      whereClauses.add('n.is_pinned = ?');
      whereArgs.add(isPinned ? 1 : 0);
    }

    if (isVault != null) {
      whereClauses.add('n.is_vault = ?');
      whereArgs.add(isVault ? 1 : 0);
    }

    if (folderId != null) {
      whereClauses.add('n.folder_id = ?');
      whereArgs.add(folderId);
    }

    String sortCol;
    switch (sortBy) {
      case NoteSortBy.createdAt:
        sortCol = 'n.created_at';
        break;
      case NoteSortBy.title:
        sortCol = 'n.title COLLATE NOCASE';
        break;
      case NoteSortBy.updatedAt:
        sortCol = 'n.updated_at';
        break;
    }
    final orderDir = sortOrder == SortOrder.ascending ? 'ASC' : 'DESC';
    final orderBy = 'n.is_pinned DESC, $sortCol $orderDir';

    String query;
    if (tagId != null) {
      query =
          '''
        SELECT n.* FROM ${Tables.notes} n
        INNER JOIN ${Tables.noteTags} nt ON n.id = nt.note_id
        WHERE nt.tag_id = ? AND ${whereClauses.join(' AND ')}
        ORDER BY $orderBy
      ''';
      whereArgs.insert(0, tagId);
    } else {
      query =
          '''
        SELECT n.* FROM ${Tables.notes} n
        WHERE ${whereClauses.join(' AND ')}
        ORDER BY $orderBy
      ''';
    }

    if (limit != null) {
      query += ' LIMIT $limit';
      if (offset != null) {
        query += ' OFFSET $offset';
      }
    }

    final rows = await db.rawQuery(query, whereArgs);
    final notes = <NoteModel>[];
    for (final r in rows) {
      final noteId = r['id'] as String;
      final tags = await _getTagsForNote(db, noteId);
      final checklists = await _getChecklistsForNote(db, noteId);
      final attachments = await _getAttachmentsForNote(db, noteId);
      notes.add(
        NoteModel.fromMap(
          r,
          tags: tags,
          checklistItems: checklists,
          attachments: attachments,
        ),
      );
    }
    return notes;
  }

  /// Retrieves a single note by ID with all populated relationships.
  Future<NoteModel?> getNoteById(String id) async {
    final db = await _db;
    final rows = await db.query(
      Tables.notes,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final tags = await _getTagsForNote(db, id);
    final checklists = await _getChecklistsForNote(db, id);
    final attachments = await _getAttachmentsForNote(db, id);
    return NoteModel.fromMap(
      rows.first,
      tags: tags,
      checklistItems: checklists,
      attachments: attachments,
    );
  }

  /// Inserts a new note and updates FTS5 index and link references.
  Future<NoteModel> createNote(NoteModel note) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert(Tables.notes, note.toMap());

      // Insert tags associations
      for (final tag in note.tags) {
        await txn.insert(Tables.noteTags, {
          'note_id': note.id,
          'tag_id': tag.id,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      // Insert checklist items
      for (final item in note.checklistItems) {
        await txn.insert(Tables.checklistItems, item.toMap());
      }

      // Insert attachments associations if any
      for (final att in note.attachments) {
        await txn.insert(
          Tables.attachments,
          att.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      // Update FTS5 index within transaction
      await _dbManager.syncNoteToFts(
        executor: txn,
        noteId: note.id,
        title: note.title,
        content: note.content,
        isTrashed: note.isTrashed,
        isVault: note.isVault,
      );

      // Sync note links (backlinks) within transaction
      await syncNoteLinks(note.id, note.content, executor: txn);
    });

    return note;
  }

  /// Updates an existing note, saving a revision snapshot if meaningful content changed.
  Future<NoteModel> updateNote(
    NoteModel note, {
    bool saveRevisionSnapshot = true,
  }) async {
    final db = await _db;
    final updated = note.copyWith(updatedAt: DateTime.now());

    await db.transaction((txn) async {
      if (saveRevisionSnapshot && !note.isVault) {
        final existingRows = await txn.query(
          Tables.notes,
          columns: ['title', 'content'],
          where: 'id = ?',
          whereArgs: [note.id],
          limit: 1,
        );
        if (existingRows.isNotEmpty) {
          final oldTitle = existingRows.first['title'] as String? ?? '';
          final oldContent = existingRows.first['content'] as String? ?? '';
          if (oldTitle != note.title || oldContent != note.content) {
            await saveRevision(note.id, oldTitle, oldContent, executor: txn);
          }
        }
      }

      await txn.update(
        Tables.notes,
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );

      // Re-sync tags
      await txn.delete(
        Tables.noteTags,
        where: 'note_id = ?',
        whereArgs: [updated.id],
      );
      for (final tag in updated.tags) {
        await txn.insert(Tables.noteTags, {
          'note_id': updated.id,
          'tag_id': tag.id,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      // Re-sync checklist items if checklist note
      if (updated.isChecklist) {
        await txn.delete(
          Tables.checklistItems,
          where: 'note_id = ?',
          whereArgs: [updated.id],
        );
        for (final item in updated.checklistItems) {
          await txn.insert(Tables.checklistItems, item.toMap());
        }
      }

      // Sync FTS within transaction
      await _dbManager.syncNoteToFts(
        executor: txn,
        noteId: updated.id,
        title: updated.title,
        content: updated.content,
        isTrashed: updated.isTrashed,
        isVault: updated.isVault,
      );

      // Sync note links within transaction
      await syncNoteLinks(updated.id, updated.content, executor: txn);
    });

    return updated;
  }

  /// Soft deletes a note by moving it to trash.
  Future<void> softDeleteNote(String id) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      Tables.notes,
      {
        'is_trashed': 1,
        'trashed_at': now,
        'is_pinned': 0, // Unpin on trash
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    // Cancel active reminders
    try {
      await NotificationService.instance.cancelRemindersForNote(id);
    } catch (_) {}

    // Remove from active FTS index
    final note = await getNoteById(id);
    if (note != null) {
      await _dbManager.syncNoteToFts(
        noteId: note.id,
        title: note.title,
        content: note.content,
        isTrashed: true,
        isVault: note.isVault,
      );
    }
  }

  /// Restores a note from trash.
  Future<void> restoreNote(String id) async {
    final db = await _db;
    await db.update(
      Tables.notes,
      {
        'is_trashed': 0,
        'trashed_at': null,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    final note = await getNoteById(id);
    if (note != null) {
      await _dbManager.syncNoteToFts(
        noteId: note.id,
        title: note.title,
        content: note.content,
        isTrashed: false,
        isVault: note.isVault,
      );
    }
  }

  /// Permanently removes a note and physically deletes its attachments.
  Future<void> permanentlyDeleteNote(String id) async {
    final db = await _db;
    try {
      await NotificationService.instance.cancelRemindersForNote(id);
    } catch (_) {}

    // Retrieve attachments to delete files from disk
    final attachments = await _getAttachmentsForNote(db, id);
    for (final att in attachments) {
      await _attachmentStorage.deleteFile(att.filePath);
    }

    await db.transaction((txn) async {
      await txn.delete(Tables.notes, where: 'id = ?', whereArgs: [id]);
      await txn.delete(Tables.notesFts, where: 'note_id = ?', whereArgs: [id]);
      await txn.delete(Tables.reminders, where: 'note_id = ?', whereArgs: [id]);
      await txn.delete(
        Tables.noteRevisions,
        where: 'note_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        Tables.noteLinks,
        where: 'source_note_id = ? OR target_note_id = ?',
        whereArgs: [id, id],
      );
    });
  }

  /// When a note is moved into the vault:
  /// Cleans up plaintext traces: deletes revisions, removes reminders and cancels notifications,
  /// deletes attachments and files, and purges from FTS and links.
  Future<void> cleanUpForVault(String noteId) async {
    final db = await _db;
    try {
      await NotificationService.instance.cancelRemindersForNote(noteId);
    } catch (_) {}

    // Delete attachment files from storage
    final attachments = await _getAttachmentsForNote(db, noteId);
    for (final att in attachments) {
      await _attachmentStorage.deleteFile(att.filePath);
    }

    await db.transaction((txn) async {
      await txn.delete(
        Tables.reminders,
        where: 'note_id = ?',
        whereArgs: [noteId],
      );
      await txn.delete(
        Tables.noteRevisions,
        where: 'note_id = ?',
        whereArgs: [noteId],
      );
      await txn.delete(
        Tables.noteLinks,
        where: 'source_note_id = ? OR target_note_id = ?',
        whereArgs: [noteId, noteId],
      );
      await txn.delete(
        Tables.attachments,
        where: 'note_id = ?',
        whereArgs: [noteId],
      );
      await txn.delete(
        Tables.notesFts,
        where: 'note_id = ?',
        whereArgs: [noteId],
      );
    });
  }

  /// Empties all notes currently in trash.
  Future<int> emptyTrash() async {
    final db = await _db;
    final trashed = await db.query(
      Tables.notes,
      columns: ['id'],
      where: 'is_trashed = 1',
    );
    int count = 0;
    for (final row in trashed) {
      await permanentlyDeleteNote(row['id'] as String);
      count++;
    }
    return count;
  }

  /// Toggles pinned status.
  Future<void> togglePin(String id, bool isPinned) async {
    final db = await _db;
    await db.update(
      Tables.notes,
      {
        'is_pinned': isPinned ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Toggles archived status.
  Future<void> toggleArchive(String id, bool isArchived) async {
    final db = await _db;
    await db.update(
      Tables.notes,
      {
        'is_archived': isArchived ? 1 : 0,
        'is_pinned': 0, // Unpin if archiving
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Changes the assigned folder of a note.
  Future<void> changeFolder(String noteId, String? folderId) async {
    final db = await _db;
    await db.update(
      Tables.notes,
      {
        'folder_id': folderId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [noteId],
    );
  }

  /// Creates a duplicate copy of a note, including tags, checklist items, and attachments.
  Future<NoteModel> duplicateNote(String sourceNoteId) async {
    final original = await getNoteById(sourceNoteId);
    if (original == null) {
      throw ArgumentError('Source note $sourceNoteId not found.');
    }

    final newId = const Uuid().v4();
    final now = DateTime.now();
    final newTitle = original.title.isEmpty
        ? 'Untitled (Copy)'
        : '${original.title} (Copy)';

    final duplicatedChecklists = original.checklistItems.map((item) {
      return item.copyWith(
        id: const Uuid().v4(),
        noteId: newId,
        createdAt: now,
        updatedAt: now,
      );
    }).toList();

    final duplicatedAttachments = original.attachments.map((att) {
      return AttachmentModel(
        id: const Uuid().v4(),
        noteId: newId,
        filename: att.filename,
        filePath: att.filePath,
        fileSize: att.fileSize,
        mimeType: att.mimeType,
        createdAt: now,
      );
    }).toList();

    final newNote = NoteModel(
      id: newId,
      title: newTitle,
      content: original.content,
      folderId: original.folderId,
      isPinned: false,
      isArchived: false,
      isTrashed: false,
      colorId: original.colorId,
      isVault: original.isVault,
      vaultSalt: original.vaultSalt,
      vaultIv: original.vaultIv,
      isChecklist: original.isChecklist,
      createdAt: now,
      updatedAt: now,
      tags: original.tags,
      checklistItems: duplicatedChecklists,
      attachments: duplicatedAttachments,
    );

    return await createNote(newNote);
  }

  /// Detects duplicate notes sharing identical titles.
  Future<List<NoteModel>> getDuplicateNotes() async {
    final allNotes = await getNotes();
    final seenTitles = <String, NoteModel>{};
    final duplicates = <NoteModel>[];

    for (final n in allNotes) {
      final key = n.title.trim().toLowerCase();
      if (key.isNotEmpty) {
        if (seenTitles.containsKey(key)) {
          duplicates.add(n);
        } else {
          seenTitles[key] = n;
        }
      }
    }
    return duplicates;
  }

  /// Detects orphaned notes (notes with zero incoming and zero outgoing links).
  Future<List<NoteModel>> getOrphanedNotes() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT n.* FROM ${Tables.notes} n
      WHERE n.is_trashed = 0 AND n.id NOT IN (
        SELECT source_note_id FROM ${Tables.noteLinks}
        UNION
        SELECT target_note_id FROM ${Tables.noteLinks}
      )
      ORDER BY n.updated_at DESC
    ''');
    return rows.map((r) => NoteModel.fromMap(r)).toList();
  }

  /// Universal search supporting FTS5 full-text indexing with LIKE fallback.
  Future<List<NoteModel>> searchNotes(
    String query, {
    bool includeArchived = true,
    bool includeTrash = false,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final db = await _db;
    List<String> matchedNoteIds = [];

    // Attempt FTS5 query with sanitized tokens
    try {
      final sanitizedTokens = trimmed
          .replaceAll('"', '""')
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .map((t) => '"$t"*')
          .join(' ');

      if (sanitizedTokens.isNotEmpty) {
        final ftsRows = await db.rawQuery(
          'SELECT note_id FROM ${Tables.notesFts} WHERE ${Tables.notesFts} MATCH ?',
          [sanitizedTokens],
        );
        matchedNoteIds = ftsRows.map((r) => r['note_id'] as String).toList();
      }
    } catch (_) {
      // Fallback to LIKE if FTS expression failed
      matchedNoteIds = [];
    }

    // Always query database notes with LIKE fallback to catch non-indexed items
    final likePattern = '%$trimmed%';
    final sql =
        '''
      SELECT DISTINCT n.* FROM ${Tables.notes} n
      LEFT JOIN ${Tables.checklistItems} ci ON n.id = ci.note_id
      WHERE (
        n.title LIKE ? OR
        n.content LIKE ? OR
        ci.title LIKE ? ${matchedNoteIds.isNotEmpty ? 'OR n.id IN (${matchedNoteIds.map((_) => '?').join(',')})' : ''}
      )
      AND n.is_trashed = ?
      ${!includeArchived ? 'AND n.is_archived = 0' : ''}
      ORDER BY n.updated_at DESC
    ''';

    final args = <dynamic>[likePattern, likePattern, likePattern];
    if (matchedNoteIds.isNotEmpty) {
      args.addAll(matchedNoteIds);
    }
    args.add(includeTrash ? 1 : 0);

    final rows = await db.rawQuery(sql, args);
    final results = <NoteModel>[];
    for (final r in rows) {
      final id = r['id'] as String;
      final tags = await _getTagsForNote(db, id);
      final checklists = await _getChecklistsForNote(db, id);
      final attachments = await _getAttachmentsForNote(db, id);
      results.add(
        NoteModel.fromMap(
          r,
          tags: tags,
          checklistItems: checklists,
          attachments: attachments,
        ),
      );
    }
    return results;
  }

  // --- REVISION HISTORY ---
  Future<void> saveRevision(
    String noteId,
    String title,
    String content, {
    DatabaseExecutor? executor,
  }) async {
    if (title.isEmpty && content.isEmpty) return;
    final db = executor ?? await _db;
    final rev = NoteRevisionModel(
      id: const Uuid().v4(),
      noteId: noteId,
      title: title,
      content: content,
      createdAt: DateTime.now(),
    );
    await db.insert(Tables.noteRevisions, rev.toMap());

    // Prune revisions exceeding maximum limit (default 50)
    final revisions = await db.query(
      Tables.noteRevisions,
      columns: ['id'],
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'created_at DESC',
    );
    if (revisions.length > 50) {
      final excess = revisions.sublist(50);
      final batch = db.batch();
      for (final r in excess) {
        batch.delete(
          Tables.noteRevisions,
          where: 'id = ?',
          whereArgs: [r['id']],
        );
      }
      await batch.commit(noResult: true);
    }
  }

  Future<List<NoteRevisionModel>> getRevisions(String noteId) async {
    final db = await _db;
    final rows = await db.query(
      Tables.noteRevisions,
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'created_at DESC',
    );
    return rows.map((r) => NoteRevisionModel.fromMap(r)).toList();
  }

  // --- BIDIRECTIONAL NOTE LINKS & BACKLINKS ---
  /// Syncs internal links formatted as [[Title]] or [[noteId|Title]] from note text.
  Future<void> syncNoteLinks(
    String sourceNoteId,
    String content, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _db;
    await db.delete(
      Tables.noteLinks,
      where: 'source_note_id = ?',
      whereArgs: [sourceNoteId],
    );

    final linkRegex = RegExp(r'\[\[(.*?)\]\]');
    final matches = linkRegex.allMatches(content);
    if (matches.isEmpty) return;

    for (final match in matches) {
      final rawLink = match.group(1)?.trim();
      if (rawLink == null || rawLink.isEmpty) continue;

      String targetRef = rawLink;
      String? linkDisplayText;
      if (rawLink.contains('|')) {
        final parts = rawLink.split('|');
        targetRef = parts[0].trim();
        linkDisplayText = parts[1].trim();
      }

      // Check if target is a note ID or note title
      final targetNoteRows = await db.query(
        Tables.notes,
        columns: ['id', 'title'],
        where: 'id = ? OR title = ?',
        whereArgs: [targetRef, targetRef],
        limit: 1,
      );

      if (targetNoteRows.isNotEmpty) {
        final targetId = targetNoteRows.first['id'] as String;
        if (targetId != sourceNoteId) {
          await db.insert(Tables.noteLinks, {
            'id': const Uuid().v4(),
            'source_note_id': sourceNoteId,
            'target_note_id': targetId,
            'link_text':
                linkDisplayText ?? targetNoteRows.first['title'] as String,
            'created_at': DateTime.now().millisecondsSinceEpoch,
          });
        }
      }
    }
  }

  /// Retrieves notes that link TO this note (Backlinks).
  Future<List<NoteModel>> getBacklinks(String targetNoteId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT n.* FROM ${Tables.notes} n
      INNER JOIN ${Tables.noteLinks} nl ON n.id = nl.source_note_id
      WHERE nl.target_note_id = ? AND n.is_trashed = 0
      ORDER BY n.updated_at DESC
    ''',
      [targetNoteId],
    );

    return rows.map((r) => NoteModel.fromMap(r)).toList();
  }

  /// Retrieves notes linked FROM this note (Outgoing links).
  Future<List<NoteModel>> getOutgoingLinks(String sourceNoteId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT n.* FROM ${Tables.notes} n
      INNER JOIN ${Tables.noteLinks} nl ON n.id = nl.target_note_id
      WHERE nl.source_note_id = ? AND n.is_trashed = 0
      ORDER BY n.updated_at DESC
    ''',
      [sourceNoteId],
    );

    return rows.map((r) => NoteModel.fromMap(r)).toList();
  }

  /// Retrieves or creates today's Daily Note (Obsidian & Logseq style daily journaling).
  Future<NoteModel> getOrCreateDailyNote([DateTime? date]) async {
    final targetDate = date ?? DateTime.now();
    final dateStr =
        '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
    final title = 'Daily Note - $dateStr';

    final existing = await getNotes(isArchived: false, isTrashed: false);
    final match = existing.cast<NoteModel?>().firstWhere(
      (n) => n?.title.trim().toLowerCase() == title.toLowerCase(),
      orElse: () => null,
    );
    if (match != null) return match;

    final weekdayNames = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final weekday = weekdayNames[targetDate.weekday - 1];
    final content = '''# 📅 $weekday, $dateStr

## 🎯 Today's Focus & Priorities
- [ ] Top priority: 
- [ ] Secondary task: 
- [ ] Daily routine: 

## 📝 Notes & Thoughts
- 

## ✨ Daily Reflection
- What went well today? 
- Gratitude: 
''';

    final newNote = NoteModel(
      id: const Uuid().v4(),
      title: title,
      content: content,
      colorId: 'sky',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    return await createNote(newNote);
  }

  // Helpers
  Future<List<TagModel>> _getTagsForNote(Database db, String noteId) async {
    final rows = await db.rawQuery(
      '''
      SELECT t.* FROM ${Tables.tags} t
      INNER JOIN ${Tables.noteTags} nt ON t.id = nt.tag_id
      WHERE nt.note_id = ?
    ''',
      [noteId],
    );
    return rows.map((r) => TagModel.fromMap(r)).toList();
  }

  Future<List<ChecklistItemModel>> _getChecklistsForNote(
    Database db,
    String noteId,
  ) async {
    final rows = await db.query(
      Tables.checklistItems,
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map((r) => ChecklistItemModel.fromMap(r)).toList();
  }

  Future<List<AttachmentModel>> _getAttachmentsForNote(
    Database db,
    String noteId,
  ) async {
    final rows = await db.query(
      Tables.attachments,
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'created_at ASC',
    );
    return rows.map((r) => AttachmentModel.fromMap(r)).toList();
  }
}
