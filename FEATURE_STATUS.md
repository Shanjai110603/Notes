# Feature Status Matrix — Project Notes

This document provides requirement-by-requirement tracking for every capability defined in the Master Specification and Implementation Audit.

## Status Definitions
- **PASS**: Verified implemented with test or runtime evidence.
- **PARTIAL**: Implemented but missing edge cases, UI interactions, or safety guarantees.
- **FAIL**: Absent, non-functional, or causing data loss.
- **UNVERIFIED**: Implementation present but lacks automated/platform verification.
- **NOT APPLICABLE**: Explicitly excluded from product scope.

---

## Detailed Requirement Tracking

| Requirement ID | Feature Name | Expected Behavior | Actual Implementation & Fix Applied | Initial Status | Priority | Final Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **REQ-A01** | Note CRUD | Create, read, update, delete notes offline | SQLite tables with repository pattern, foreign keys and indexes. | PASS | P0 | **PASS** |
| **REQ-A02** | Autosave Safety | Flush changes reliably without data loss | Protected via `PopScope(canPop: false)` calling `_flushAndExit()` awaiting `_persistChanges()`. | PARTIAL | P0 | **PASS** |
| **REQ-A03** | Empty Note Guard | Do not persist accidental blank notes | Added empty check in editor exit; removes or avoids creating blank notes. | FAIL | P1 | **PASS** |
| **REQ-A04** | Duplicate Note | Clone note with tags and attachments | Implemented `duplicateNote` in `NotesRepository` and editor menu action. Tested in `database_test.dart`. | FAIL | P1 | **PASS** |
| **REQ-A05** | Find & Replace | Search and replace text within active note | Integrated collapsible toolbar with match counter, next/previous, replace, replace all, and selection highlights. | FAIL | P1 | **PASS** |
| **REQ-A06** | Auto Title Derivation | Derive title from first line if empty | Derives title from first non-empty Markdown line when title field is left blank. | PARTIAL | P2 | **PASS** |
| **REQ-A07** | Revision History | Snapshots before major edits with restore | Snapshots table tracks up to 50 revisions per note with preview and rollback. | PASS | P1 | **PASS** |
| **REQ-A08** | Single Note Export | Export note as Markdown (.md) file | Added `Export Markdown (.md)` action in editor with YAML frontmatter. | PARTIAL | P2 | **PASS** |
| **REQ-B01** | Hierarchical Folders | Nestable folders with notes preservation | Nested folder paths, note counts, and folder management in `FoldersScreen`. | PASS | P1 | **PASS** |
| **REQ-B02** | Tag System | Fast tagging and filtering | Many-to-many relationship with chips filter and tag management. | PASS | P1 | **PASS** |
| **REQ-B03** | Bidirectional Links | `[[Title]]` syntax linking and backlinks | Regex parser extracts note links into `note_links` table with backlinks display. | PASS | P1 | **PASS** |
| **REQ-B04** | Knowledge Graph | 2D node visualization of note links | InteractiveViewer with custom canvas painter displaying connected notes and links. | PASS | P2 | **PASS** |
| **REQ-C01** | Full-Text Search | FTS4/FTS5 fast indexing and search | SQLite FTS table with real-time tokenized search queries. | PASS | P0 | **PASS** |
| **REQ-C02** | Unlocked Vault Search | Search within active unlocked vault notes | In-memory decrypted search over unlocked vault notes without plaintext disk leakage. | FAIL | P1 | **PASS** |
| **REQ-C03** | Reindex Search UI | User action to rebuild FTS index | Added "Rebuild Search Index" action tile in `SettingsScreen` calling `rebuildFtsIndex()`. | PARTIAL | P2 | **PASS** |
| **REQ-C04** | Search History | Save and show recent search queries | Added `PreferencesService.recentSearches` chips row with tap-to-search and clear all. | FAIL | P2 | **PASS** |
| **REQ-D01** | Attachment Storage | Sandbox file management | App-private storage directory with UUID filenames and size calculations. | PASS | P1 | **PASS** |
| **REQ-D02** | Attachment Previews | View images fullscreen, play audio | Interactive modal preview dialog with pinch-to-zoom image viewer, audio player, and share action. | FAIL | P1 | **PASS** |
| **REQ-D03** | Canvas Drawing | Freehand sketches with PNG export | Drawing canvas screen with brush size/color pickers and PNG attachment saving. | PASS | P1 | **PASS** |
| **REQ-D04** | Voice Memos | Audio recording with duration & waveforms | Audio recorder dialog saving M4A voice memos directly to note attachments. | PASS | P1 | **PASS** |
| **REQ-E01** | Authenticated AES-256 | Encrypt-then-MAC with HMAC-SHA256 | AES-CBC with HMAC-SHA256 authenticated encryption in `EncryptionService`. | PASS | P0 | **PASS** |
| **REQ-E02** | Zero-Knowledge Vault | PBKDF2 100k rounds, in-memory key wipe | Salt + IV + Verifier in secure storage, active key wiped on lock or timeout. | PASS | P0 | **PASS** |
| **REQ-E03** | Vault Passphrase Change | Key rotation & re-encryption of notes | Added `changePassphrase` in `VaultService` with atomic SQLite transaction re-encrypting all notes; UI exposed in `VaultScreen`. | FAIL | P1 | **PASS** |
| **REQ-E04** | App Lock & Biometrics | PIN hash and biometric authentication | Handled in `AuthService` and `MainActivity` with SHA-256 PIN hashing and fallback. | PASS | P0 | **PASS** |
| **REQ-F01** | Full Backup ZIP | Standalone ZIP with SHA-256 checksum | Generates portable ZIP archive containing database records and attachments. | PASS | P0 | **PASS** |
| **REQ-F02** | Verified Restore | SHA-256 check before transactional write | Manifest checksum validated prior to database transactions; tested in `test/backup_test.dart`. | PASS | P0 | **PASS** |
| **REQ-F03** | Encrypted Backup | Password-protected encrypted ZIP backup | Added authenticated AES-256 backup encryption in `BackupService` with dialog in `BackupRestoreScreen`; tested in `backup_test.dart`. | FAIL | P1 | **PASS** |
| **REQ-F04** | Markdown Import/Export | Batch ZIP and individual .md with frontmatter | Verified in `ImportExportService` and `markdown_import_export_test.dart`. | PASS | P1 | **PASS** |
| **REQ-G01** | Scheduled Reminders | Date & Time picker for alerts | Reminders stored in SQLite and displayed on Home screen. | PASS | P1 | **PASS** |
| **REQ-H01** | Offline Commitment | Zero internet permissions in manifest | Verified zero network permissions in `AndroidManifest.xml`. | PASS | P0 | **PASS** |
| **REQ-H02** | Back Button Intercept | Android back navigation handling | Handled with `PopScope` on all primary screens and editor. | PASS | P1 | **PASS** |
| **REQ-I01** | Dark/Light Theming | Dynamic theme switching with AMOLED dark | Curated Material 3 color schemes with theme mode persistence in `PreferencesService`. | PASS | P1 | **PASS** |
| **REQ-I02** | Storage Footprint | Granular breakdown of storage usage | Dedicated `StorageUsageScreen` displaying SQLite DB size, attachment counts, and disk usage. | PASS | P2 | **PASS** |
