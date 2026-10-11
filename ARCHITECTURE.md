# Architecture and Design Decisions — Project Notes

## 1. Architectural Philosophy

Project Notes adopts a **Clean, Feature-Driven Architecture** combined with a **Repository-Based Data Access Layer**. This pattern cleanly decouples presentation from application logic and low-level disk I/O, ensuring that persistence, cryptography, and file storage can be independently unit-tested without launching Flutter widgets.

```
┌─────────────────────────────────────────────────────────────┐
│                      Presentation Layer                     │
│    (Screens, Widgets, Material 3 Theme, Form Controls)      │
└──────────────────────────────┬──────────────────────────────┘
                               │
┌──────────────────────────────▼──────────────────────────────┐
│                    Application & Logic                      │
│     (Autosave Debouncers, Markdown Helpers, Formatters)     │
└──────────────────────────────┬──────────────────────────────┘
                               │
┌──────────────────────────────▼──────────────────────────────┐
│                      Repository Layer                       │
│ (NotesRepository, FoldersRepository, AttachmentsRepository) │
└──────────────┬──────────────────────────────┬───────────────┘
               │                              │
┌──────────────▼──────────────┐┌──────────────▼───────────────┐
│     Persistence & Cache     ││     Security & Storage       │
│  SQLite + FTS5 Full-Text    ││ AES-256 Authenticated Vault  │
│  AppDatabase / Migrations   ││ App-Private File Storage     │
└─────────────────────────────┘└──────────────────────────────┘
```

---

## 2. Key Product and Data Model Decisions (Section 11)

1. **Notes without Folders:** Fully supported. Unassigned notes have `folder_id = null` and reside in the root Inbox.
2. **Folder Assignment Model:** Each note belongs to at most one folder hierarchy to keep the mental model intuitive. Multi-dimensional categorization is achieved through unlimited Tags.
3. **Nested Folders:** Fully supported. Folders utilize a `parent_id` foreign key referencing `folders(id)` with `ON DELETE CASCADE`.
4. **Tag Scoping:** Tags are global entities with many-to-many relationship mapping (`note_tags` junction table).
5. **Stable Identifiers:** All primary keys utilize UUID v4 strings, ensuring stability across renames, moves, exports, and imports.
6. **Bidirectional Links (`[[Note]]`):** Links are parsed via regex from note bodies. The `note_links` table maintains source-to-target foreign key bindings. Renaming a note preserves the stable UUID relationship.
7. **Deletion Lifecycle:** Notes use a three-tier status model:
   - `Active` (`is_trashed = 0, is_archived = 0`)
   - `Archived` (`is_archived = 1, is_trashed = 0`)
   - `Trashed` (`is_trashed = 1`, soft-deleted with `trashed_at` epoch timestamp)
   Permanent deletion purges database records and removes physical attachment files from disk.
8. **Attachment Trash Recovery:** Attachments remain preserved in app-private storage while a note is in Trash. They are purged only upon permanent note deletion or trash emptying.
9. **Reminder Lifecycle:** Trashing a note disables scheduled alerts; restoring a note reschedules reminders if their trigger time remains in the future.
10. **Revision Snapshots:** Before meaningful edits or autosave checkpoints, a snapshot is saved to `note_revisions`. Revisions are pruned to 50 versions per note. Encrypted vault notes do not store unencrypted revision snapshots.
11. **Vault Representation:** Vault notes are stored in `notes` with `is_vault = 1`. The title, content, and checklist payload are encrypted into an authenticated JSON bundle. Plaintext content is never stored on disk.
12. **FTS Search Indexing Rules:** Plaintext SQLite FTS5 table `notes_fts` only indexes active and archived non-vault notes. Trashed and encrypted vault notes are strictly excluded from on-disk plaintext search tables.
13. **Backup Data Scope:** Full backups package all SQLite relational records, SHA-256 integrity hash manifest, and physical attachment media files. Keystore-backed secrets and master passwords are never included.
14. **Migration Strategy:** The database uses SQLite PRAGMA `user_version` within batch transactions.
15. **Import Duplicate Handling:** Offers explicit choices: create new copy, skip, or safely overwrite.
16. **Time Zones:** Dates are stored as millisecond epoch timestamps (UTC) with ISO-8601 strings used during export.
17. **App Reinstallation:** As an offline-first app, app reinstallation clears app-private sandbox storage. Users restore their complete library using verified backup ZIP files.
18. **Forgotten Vault Passphrase:** Operates under a strict zero-knowledge threat model. If a vault passphrase is lost, data cannot be decrypted.
19. **Confirmation Modals:** Required for destructive actions: Empty Trash, Permanent Delete, Delete Folder containing notes, and Full Backup Restore.
