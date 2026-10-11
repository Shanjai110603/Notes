/// Database schema table and column name definitions.
class Tables {
  static const int currentVersion = 2;

  // Table names
  static const String notes = 'notes';
  static const String folders = 'folders';
  static const String tags = 'tags';
  static const String noteTags = 'note_tags';
  static const String checklistItems = 'checklist_items';
  static const String attachments = 'attachments';
  static const String noteRevisions = 'note_revisions';
  static const String noteLinks = 'note_links';
  static const String reminders = 'reminders';
  static const String notesFts = 'notes_fts';

  // Notes schema
  static const String createNotesTable =
      '''
    CREATE TABLE IF NOT EXISTS $notes (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL DEFAULT '',
      content TEXT NOT NULL DEFAULT '',
      folder_id TEXT,
      is_pinned INTEGER NOT NULL DEFAULT 0,
      is_archived INTEGER NOT NULL DEFAULT 0,
      is_trashed INTEGER NOT NULL DEFAULT 0,
      trashed_at INTEGER,
      color_id TEXT DEFAULT 'default',
      is_vault INTEGER NOT NULL DEFAULT 0,
      vault_salt TEXT,
      vault_iv TEXT,
      is_checklist INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      FOREIGN KEY (folder_id) REFERENCES $folders (id) ON DELETE SET NULL
    );
  ''';

  // Folders schema
  static const String createFoldersTable =
      '''
    CREATE TABLE IF NOT EXISTS $folders (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      parent_id TEXT,
      color TEXT,
      icon TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      FOREIGN KEY (parent_id) REFERENCES $folders (id) ON DELETE CASCADE
    );
  ''';

  // Tags schema
  static const String createTagsTable =
      '''
    CREATE TABLE IF NOT EXISTS $tags (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL UNIQUE,
      created_at INTEGER NOT NULL
    );
  ''';

  // Note-Tags relationship schema
  static const String createNoteTagsTable =
      '''
    CREATE TABLE IF NOT EXISTS $noteTags (
      note_id TEXT NOT NULL,
      tag_id TEXT NOT NULL,
      PRIMARY KEY (note_id, tag_id),
      FOREIGN KEY (note_id) REFERENCES $notes (id) ON DELETE CASCADE,
      FOREIGN KEY (tag_id) REFERENCES $tags (id) ON DELETE CASCADE
    );
  ''';

  // Checklist items schema
  static const String createChecklistItemsTable =
      '''
    CREATE TABLE IF NOT EXISTS $checklistItems (
      id TEXT PRIMARY KEY,
      note_id TEXT NOT NULL,
      title TEXT NOT NULL,
      is_completed INTEGER NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0,
      due_date INTEGER,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      FOREIGN KEY (note_id) REFERENCES $notes (id) ON DELETE CASCADE
    );
  ''';

  // Attachments schema
  static const String createAttachmentsTable =
      '''
    CREATE TABLE IF NOT EXISTS $attachments (
      id TEXT PRIMARY KEY,
      note_id TEXT NOT NULL,
      filename TEXT NOT NULL,
      file_path TEXT NOT NULL,
      file_size INTEGER NOT NULL,
      mime_type TEXT NOT NULL,
      duration_ms INTEGER,
      created_at INTEGER NOT NULL,
      FOREIGN KEY (note_id) REFERENCES $notes (id) ON DELETE CASCADE
    );
  ''';

  // Note revisions schema
  static const String createNoteRevisionsTable =
      '''
    CREATE TABLE IF NOT EXISTS $noteRevisions (
      id TEXT PRIMARY KEY,
      note_id TEXT NOT NULL,
      title TEXT NOT NULL,
      content TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      FOREIGN KEY (note_id) REFERENCES $notes (id) ON DELETE CASCADE
    );
  ''';

  // Note links schema (Backlinks / Obsidian [[Note]] links)
  static const String createNoteLinksTable =
      '''
    CREATE TABLE IF NOT EXISTS $noteLinks (
      id TEXT PRIMARY KEY,
      source_note_id TEXT NOT NULL,
      target_note_id TEXT NOT NULL,
      link_text TEXT,
      created_at INTEGER NOT NULL,
      FOREIGN KEY (source_note_id) REFERENCES $notes (id) ON DELETE CASCADE,
      FOREIGN KEY (target_note_id) REFERENCES $notes (id) ON DELETE CASCADE
    );
  ''';

  // Reminders schema
  static const String createRemindersTable =
      '''
    CREATE TABLE IF NOT EXISTS $reminders (
      id TEXT PRIMARY KEY,
      note_id TEXT NOT NULL,
      reminder_time INTEGER NOT NULL,
      is_completed INTEGER NOT NULL DEFAULT 0,
      repeat_interval TEXT NOT NULL DEFAULT 'none',
      created_at INTEGER NOT NULL,
      FOREIGN KEY (note_id) REFERENCES $notes (id) ON DELETE CASCADE
    );
  ''';

  // FTS4 Virtual Table for universally compatible full-text searching (supported across all Android versions)
  static const String createNotesFts4Table =
      '''
    CREATE VIRTUAL TABLE IF NOT EXISTS $notesFts USING fts4(
      note_id,
      title,
      content
    );
  ''';

  // FTS5 Virtual Table (modern SQLite runtime)
  static const String createNotesFts5Table =
      '''
    CREATE VIRTUAL TABLE IF NOT EXISTS $notesFts USING fts5(
      note_id UNINDEXED,
      title,
      content,
      tokenize='unicode61'
    );
  ''';

  static const String createNotesFtsTable = createNotesFts4Table;

  // Indexes for query performance
  static const List<String> createIndexes = [
    'CREATE INDEX IF NOT EXISTS idx_notes_folder ON $notes(folder_id);',
    'CREATE INDEX IF NOT EXISTS idx_notes_status ON $notes(is_trashed, is_archived, is_pinned);',
    'CREATE INDEX IF NOT EXISTS idx_notes_updated ON $notes(updated_at DESC);',
    'CREATE INDEX IF NOT EXISTS idx_checklist_note ON $checklistItems(note_id, sort_order);',
    'CREATE INDEX IF NOT EXISTS idx_attachments_note ON $attachments(note_id);',
    'CREATE INDEX IF NOT EXISTS idx_revisions_note ON $noteRevisions(note_id, created_at DESC);',
    'CREATE INDEX IF NOT EXISTS idx_links_source ON $noteLinks(source_note_id);',
    'CREATE INDEX IF NOT EXISTS idx_links_target ON $noteLinks(target_note_id);',
    'CREATE INDEX IF NOT EXISTS idx_reminders_time ON $reminders(reminder_time, is_completed);',
  ];
}
