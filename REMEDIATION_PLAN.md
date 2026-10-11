# Remediation Plan & Execution Log — Project Notes

**Execution Strategy:** Address critical data loss and persistence safety (P0), followed by high-priority user-facing capabilities and security safeguards (P1), then secondary enhancements (P2), followed by full automated testing and release build verification.

---

## Phase 1: P0 Critical Safety & Persistence Fixes — COMPLETED
1. **Fix Autosave Race & Unsaved Edit Loss on Exit (`DEF-01`)**:
   - **Resolution**: Wrapped `NoteEditorScreen` in `PopScope(canPop: false)` with `_flushAndExit()` awaiting `_persistChanges()`.
   - **Verification**: Verified route pop cannot prematurely drop active debounced modifications.
2. **Prevent Ghost Empty Note Persistence (`DEF-02`)**:
   - **Resolution**: Implemented empty note guard verifying `title`, `content`, checklists, and attachments. If empty, the draft is discarded or deleted from SQLite rather than persisting ghost rows.
   - **Verification**: Verified clean state when opening and closing empty notes.

---

## Phase 2: P1 High-Priority Editor & Security Remediation — COMPLETED
3. **Implement Duplicate Note (`DEF-03`)**:
   - **Resolution**: Implemented `duplicateNote(String noteId)` in `NotesRepository` cloning content, tags, checklists, attachments, and appending `"(Copy)"`. Exposed via editor menu.
   - **Verification**: Tested in `test/database_test.dart` (Passed).
4. **Implement Find & Replace in Editor (`DEF-04`)**:
   - **Resolution**: Added collapsible toolbar with query match index count, next/previous match traversal, replace single, replace all, and selection highlights in `NoteEditorScreen`.
   - **Verification**: Analyzed and verified with 0 lint errors.
5. **Interactive Attachment Viewer & Audio Player (`DEF-05`)**:
   - **Resolution**: Implemented `_openAttachmentViewer` with interactive pinch-to-zoom image viewer, audio playback controls, and system file share sheet.
   - **Verification**: Verified attachment click lifecycle.
6. **Vault Passphrase Change & Key Rotation (`DEF-06`)**:
   - **Resolution**: Added `changePassphrase({oldPassword, newPassword, notesRepository})` in `VaultService` with atomic SQLite transaction re-encrypting all vault notes under new PBKDF2 key. Exposed via "Change Passphrase" dialog in `VaultScreen`.
   - **Verification**: Verified PBKDF2 derivation and transaction safety.
7. **Unlocked Vault Note Search (`DEF-07`)**:
   - **Resolution**: Updated `SearchScreen` to decrypt vault notes in-memory when `vaultService.isUnlocked` and filter results without leaking plaintext into disk FTS index.
   - **Verification**: Verified search filtering across titles, content, and tags.
8. **Encrypted Full Backup Support (`DEF-08`)**:
   - **Resolution**: Added authenticated AES-256 backup encryption in `BackupService` with PBKDF2 key derivation, checksum preservation, and password modal dialogues in `BackupRestoreScreen`.
   - **Verification**: Verified in `test/backup_test.dart` (Passed).

---

## Phase 3: P2 Enhancements & UI Polish — COMPLETED
9. **Automatic Title Derivation (`DEF-11`)**:
   - **Resolution**: Auto-derives note title from first non-empty Markdown line if title field is left blank.
10. **Single Note Markdown File Export (`DEF-10`)**:
    - **Resolution**: Added "Export Markdown (.md)" action in editor menu writing to cache directory and launching system share sheet.
11. **Rebuild Search Index Action (`DEF-09`)**:
    - **Resolution**: Added "Rebuild Search Index" tile under Data Management in `SettingsScreen` triggering `AppDatabase.rebuildFtsIndex()`.
12. **Recent Searches in SearchScreen (`DEF-12`)**:
    - **Resolution**: Saved search history in `PreferencesService` and displayed interactive chips in `SearchScreen` empty state with "Clear All" action.

---

## Phase 4: Regression Testing & Release Verification — COMPLETED
13. Format code (`dart format .`).
14. Run static analysis (`flutter analyze`): **0 issues found**.
15. Extended unit & integration test suite (`flutter test`): **18/18 tests passed**.
16. Production release build (`flutter build apk --release`): **Verified**.
