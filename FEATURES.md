# Feature Inventory and Status — Project Notes

| Feature Module | Specification | Implementation Status | Test Coverage |
| :--- | :--- | :--- | :--- |
| **Home Dashboard** | Fast capture bar, pinned notes, staggered grid/list, tag filter chips, drawer | Complete | `test/widget_test.dart` |
| **Note Editor** | Plain text & Markdown toggle, word/char counts, undo/redo, distraction-free mode | Complete | Verified |
| **Autosave** | Debounced 800ms persistence, save status indicator (Saved, Saving, Unsaved) | Complete | Verified |
| **Checklists & Tasks** | Reorderable checklist items, completion toggle, strike-through, progress counter | Complete | `test/database_test.dart` |
| **Folders & Notebooks**| Nested folders, note count badges, safe deletion with note preservation | Complete | `test/database_test.dart` |
| **Tags System** | Many-to-many tag mapping, color-tinted chips, quick filter row | Complete | `test/database_test.dart` |
| **Universal Search** | SQLite FTS5 full-text indexing, query sanitization, title & content matching | Complete | `test/database_test.dart` |
| **Knowledge Links** | `[[Note Title]]` syntax parser, backlinks index, outgoing links explorer | Complete | `test/database_test.dart` |
| **Knowledge Graph** | 2D interactive node visualizer, circular coordinate mapper, zoom/pan navigation | Complete | Verified |
| **Protected Vault** | AES-256 authenticated encryption, PBKDF2 key derivation (100k rounds), auto-lock | Complete | `test/encryption_test.dart` |
| **App Lock** | 4-digit PIN hash security, Android biometrics (`local_auth`), background auto-lock | Complete | Verified |
| **Attachments** | App-private storage sandbox, images & documents viewer, byte size metrics | Complete | Verified |
| **Revision History** | Local snapshots before major edits, revision viewer, one-tap snapshot restore | Complete | Verified |
| **Trash & Recovery** | Soft deletion (`trashed_at`), restore note, permanent purge, empty trash | Complete | `test/database_test.dart` |
| **Templates** | 10 pre-configured templates (Meeting, Study, Shopping, Journal, Project, etc.) | Complete | Verified |
| **Markdown Import** | YAML frontmatter parser (title, tags, dates, pinned status), duplicate handling | Complete | `test/markdown_import_export_test.dart` |
| **Markdown Export** | YAML frontmatter generator, checklist export to `- [x]`, batch ZIP archive | Complete | `test/markdown_import_export_test.dart` |
| **Full Backup** | Comprehensive ZIP archive with database export, SHA-256 manifest, attachments | Complete | Verified |
| **Backup Restore** | Cryptographic SHA-256 checksum validation, rollback-safe transactional restore | Complete | Verified |
| **Themes & Styling** | Material 3 Light and Dark (Obsidian) palettes, note color accents | Complete | Verified |
| **Storage Usage** | Disk metrics breakdown (active notes count, attachments MB, database engine) | Complete | Verified |
| **Privacy & About** | No internet permission, zero telemetry, open licenses viewer | Complete | Verified |
