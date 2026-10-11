# Automated Testing Strategy & Verification Report — Project Notes

## 1. Test Strategy Overview

The testing suite guarantees that core promises—local-first reliability, data ownership, zero-leakage cryptography, and crash resilience—are rigorously validated by automated tests running across desktop and mobile test runners.

---

## 2. Test Execution Results

All automated tests passed:

```
00:00 +0: (setUpAll)
00:00 +0: Database & Repositories Tests Create note, read note, and update note
00:00 +1: Database & Repositories Tests Soft delete note moves to trash, restore brings it back
00:00 +2: Database & Repositories Tests FTS5 Search matches note title and content
00:00 +3: Database & Repositories Tests Folders and nested organization
00:00 +4: Database & Repositories Tests Tags creation and note association
00:00 +5: Database & Repositories Tests Bidirectional link detection and backlinks
00:00 +6: EncryptionService Tests Derives key, encrypts, and decrypts successfully
00:01 +7: EncryptionService Tests Throws on incorrect password/key
00:02 +8: EncryptionService Tests Detects ciphertext tampering via HMAC validation
00:02 +9: Markdown Import & Export Tests Converts Note to Markdown with YAML frontmatter
00:02 +10: Markdown Import & Export Tests Parses Markdown with YAML frontmatter into NoteModel
00:02 +11: Markdown Import & Export Tests Parses Markdown without frontmatter using first heading as title
00:02 +12: Markdown Import & Export Tests Exports checklist tasks to Markdown checkboxes
00:03 +13: ProjectNotesApp smoke test renders home dashboard
00:03 +14: All tests passed!
```

---

## 3. Test Suites Summary

### 1. `test/database_test.dart`
- Note insertion, retrieval, and updates
- Soft deletion to trash, restoration from trash, active filter isolation
- FTS5 full-text search token matching for title and Markdown content
- Hierarchical folder nesting and note count aggregation
- Many-to-many tag creation and relationship indexing
- Bidirectional link detection (`[[Note Title]]`) and backlink calculation

### 2. `test/encryption_test.dart`
- PBKDF2-HMAC-SHA256 100,000-iteration key derivation
- Authenticated AES-256 encryption and decryption
- Authentication failure on invalid passphrases
- Cryptographic HMAC tamper detection aborting corrupted ciphertext

### 3. `test/markdown_import_export_test.dart`
- YAML frontmatter generation from Note entities
- YAML frontmatter parser extracting titles, tags, timestamps, and pinned states
- Heading-based title extraction fallback
- Checklist conversion to standard `- [x]` Markdown syntax

### 4. `test/widget_test.dart`
- Smoke test verifying `ProjectNotesApp` root initialization, Material 3 theme binding, and Home dashboard mounting.
