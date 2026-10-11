# Database Schema and Persistence Architecture — Project Notes

## 1. Overview

Project Notes utilizes an embedded SQLite engine with the **FTS5 full-text search extension** enabled. Data access is channeled strictly through transactional boundaries to prevent partial writes.

- Engine: SQLite 3.x
- Search: SQLite FTS5 with `unicode61` tokenizer
- Foreign Keys: Enforced on all connections (`PRAGMA foreign_keys = ON;`)
- Schema Version: 1

---

## 2. Table Definitions

### `notes`
Stores all core note metadata and content.
```sql
CREATE TABLE IF NOT EXISTS notes (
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
  FOREIGN KEY (folder_id) REFERENCES folders (id) ON DELETE SET NULL
);
```

### `folders`
Hierarchical folders with recursive parent-child relationships.
```sql
CREATE TABLE IF NOT EXISTS folders (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  parent_id TEXT,
  color TEXT,
  icon TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (parent_id) REFERENCES folders (id) ON DELETE CASCADE
);
```

### `tags` and `note_tags`
Many-to-many relationship mapping for multi-dimensional tags.
```sql
CREATE TABLE IF NOT EXISTS tags (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS note_tags (
  note_id TEXT NOT NULL,
  tag_id TEXT NOT NULL,
  PRIMARY KEY (note_id, tag_id),
  FOREIGN KEY (note_id) REFERENCES notes (id) ON DELETE CASCADE,
  FOREIGN KEY (tag_id) REFERENCES tags (id) ON DELETE CASCADE
);
```

### `checklist_items`
Structured task items belonging to notes or standalone checklists.
```sql
CREATE TABLE IF NOT EXISTS checklist_items (
  id TEXT PRIMARY KEY,
  note_id TEXT NOT NULL,
  title TEXT NOT NULL,
  is_completed INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0,
  due_date INTEGER,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (note_id) REFERENCES notes (id) ON DELETE CASCADE
);
```

### `note_links`
Bidirectional links (`[[Note Title]]`) connecting notes into a knowledge network.
```sql
CREATE TABLE IF NOT EXISTS note_links (
  id TEXT PRIMARY KEY,
  source_note_id TEXT NOT NULL,
  target_note_id TEXT NOT NULL,
  link_text TEXT,
  created_at INTEGER NOT NULL,
  FOREIGN KEY (source_note_id) REFERENCES notes (id) ON DELETE CASCADE,
  FOREIGN KEY (target_note_id) REFERENCES notes (id) ON DELETE CASCADE
);
```

### `note_revisions`
Point-in-time snapshot history for note versioning and rollback recovery.
```sql
CREATE TABLE IF NOT EXISTS note_revisions (
  id TEXT PRIMARY KEY,
  note_id TEXT NOT NULL,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  FOREIGN KEY (note_id) REFERENCES notes (id) ON DELETE CASCADE
);
```

### `attachments`
Metadata for binary assets stored in the app-private file sandbox.
```sql
CREATE TABLE IF NOT EXISTS attachments (
  id TEXT PRIMARY KEY,
  note_id TEXT NOT NULL,
  filename TEXT NOT NULL,
  file_path TEXT NOT NULL,
  file_size INTEGER NOT NULL,
  mime_type TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  FOREIGN KEY (note_id) REFERENCES notes (id) ON DELETE CASCADE
);
```

### `notes_fts`
SQLite FTS5 virtual table for lightning-fast localized token matching.
```sql
CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts USING fts5(
  note_id UNINDEXED,
  title,
  content,
  tokenize='unicode61'
);
```

---

## 3. Data Integrity & Migration Principles

1. **Transactional Safety:** Multi-record mutations (such as saving a note alongside its tags and checklist items) are executed inside atomic transactions.
2. **FTS Synchronization:** Notes are mirrored to `notes_fts` immediately upon modification. Trashed notes and encrypted vault notes are strictly purged from `notes_fts`.
3. **Migration Runner:** Database versions are managed via `DatabaseMigrations.onUpgrade` utilizing SQLite's internal version register.
