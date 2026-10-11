# Backup Archive Format Specification — Project Notes

## 1. Archive Structure

Project Notes full-library backups are packaged as standard `.zip` files adhering to the following internal layout:

```
project_notes_backup_YYYY-MM-DDTHH-MM-SS.zip
├── manifest.json            # Version metadata, entity counts, SHA-256 checksum
├── database_export.json     # Relational export of all SQLite entities
└── attachments/             # Preserved physical binary assets
    ├── <uuid-1>.jpg
    ├── <uuid-2>.pdf
    └── ...
```

---

## 2. File Specifications

### `manifest.json`
Contains integrity and verification metadata:
```json
{
  "format_version": 1,
  "app_version": "1.0.0",
  "created_at": "2026-10-09T12:00:00.000Z",
  "checksum_sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  "counts": {
    "notes": 42,
    "folders": 5,
    "tags": 12,
    "attachments": 3
  }
}
```

### `database_export.json`
A complete relational snapshot:
```json
{
  "folders": [...],
  "notes": [...],
  "tags": [...],
  "note_tags": [...],
  "checklist_items": [...],
  "attachments": [...],
  "note_links": [...],
  "reminders": [...]
}
```

---

## 3. Restoration Integrity Verification

Before any records are restored to the active database:
1. The restoration engine computes the SHA-256 hash of `database_export.json`.
2. It compares the computed hash against `manifest.json["checksum_sha256"]`.
3. If the checksum mismatches or the archive is tampered with, the restoration aborts immediately with a `BackupException`.
4. Restorations run inside a single atomic SQLite transaction with conflict replacement.
5. All attachments are unpacked into the sandbox folder.
6. The SQLite FTS5 search index is completely rebuilt using `rebuildFtsIndex()`.
