# Changelog — Project Notes

All notable changes to Project Notes will be documented in this file.

## [1.0.0] — 2026-10-09

### Added
- **Application Architecture:** Feature-driven Flutter architecture with SQLite persistence, FTS5 full-text search, and Material 3 design system.
- **Home Dashboard:** Quick capture bar, pinned notes carousel, responsive staggered grid / list view, tags filter strip, and navigation drawer.
- **Note Editor:** Plain text & Markdown live preview, rich formatting toolbar, word/character counter, undo/redo, distraction-free mode, and 800ms debounced autosave.
- **Checklists & Tasks:** Standalone checklist notes and in-note checklists with interactive check/uncheck, item reordering, and completion percentage indicator.
- **Nested Folders:** Hierarchical folder structure with parent-child nesting, note count badges, and safe deletion with note preservation.
- **Tags System:** Multi-dimensional tagging with many-to-many relationship mapping and color-tinted filter chips.
- **Universal Search:** Embedded SQLite FTS5 search engine supporting title, body, checklist, and tag queries with instant live debounce.
- **Knowledge Links & Graph:** Bidirectional `[[Note Title]]` internal links, backlinks view, outgoing links list, and interactive 2D node Knowledge Graph.
- **Protected Vault:** AES-256 authenticated encryption with PBKDF2 (100k rounds) key derivation, memory zeroization, and auto-lock timeout.
- **App Lock:** 4-digit PIN security, Android biometric authentication (`local_auth`), and background resume challenge.
- **Attachments & Media:** App-private storage sandbox for photos and document attachments with total storage metric calculation.
- **Revision History:** Point-in-time note snapshots before major edits with version explorer and one-tap restore.
- **Trash & Recovery:** Soft-deletion (`is_trashed = 1`), recovery back to active library, permanent deletion, and empty trash action.
- **Built-in Templates:** 10 pre-configured templates for meetings, daily journal, project planning, study notes, shopping lists, and goals.
- **Markdown Import/Export:** YAML frontmatter generation and parsing, checklist markdown conversion, and batch export to ZIP.
- **Full-Library Backup & Restore:** Standalone ZIP backups containing relational database export, SHA-256 integrity checksum, and media attachments with verified safe restoration.
- **Storage Usage & Privacy:** Disk footprint breakdown and transparent zero-telemetry / no-internet declaration.
