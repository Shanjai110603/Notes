# Project Notes

**Private, Offline-First Android Notes Application**

Built with Flutter and SQLite. Designed for local data ownership, rich content creation, and personal knowledge management—operational without cloud accounts, internet access, subscriptions, or telemetry.

---

## 🌟 Core Principles

- **Zero Cloud Dependency:** Operates 100% locally on Android. No account creation, cloud sync servers, or subscription gates.
- **Strict Network Sandbox:** No `android.permission.INTERNET` declared. Zero analytics, crash reporting SDKs, or external trackers.
- **Data Privacy & Encryption Model:**
  - **Standard Notes:** Stored locally in app-private SQLite database files and internal filesystem storage. Not encrypted at rest by default.
  - **Protected Vault Notes:** Encrypted individually with AES-256 authenticated encryption using keys derived from a user-provided passphrase with PBKDF2-HMAC-SHA256 (100,000+ iterations) and random per-vault salt. Trashed and vault notes are strictly excluded from on-disk plaintext SQLite search tables.
  - **Backups:** User-initiated export supports password-protected AES-256 encryption. Plaintext backups are optional.
- **Bi-directional Knowledge Linking:** Support for `[[Note Title]]` wiki-style links, backlinks index, and an offline interactive Knowledge Graph view.
- **Portability:** Export and import open Markdown (`.md`) files with YAML frontmatter, standalone text, and verified ZIP backup archives.
- **Rich Offline Content:** Checklists, visual text formatting, offline audio memos, canvas drawings, reminders, and tags.

---

## 🏗️ Architecture

```
lib/
├── app/                  # Configuration, themes, typography, and root app widget
├── core/
│   ├── database/         # SQLite manager, FTS virtual tables, migrations
│   ├── errors/           # Typed domain exceptions
│   ├── security/         # Encryption service, vault manager, app lock
│   ├── storage/          # App-private attachments, preferences
│   ├── utilities/        # Markdown parser, visual controller, date formatting
│   └── widgets/          # Reusable UI components
└── features/
    ├── home/             # Notes dashboard, quick capture, category filters
    ├── editor/           # Visual WYSIWYG editor, checklist manager, outline sheet
    ├── search/           # Offline SQLite search with category filtering
    ├── folders/          # Hierarchical folder categorization
    ├── vault/            # Encrypted vault setup, lock/unlock, note encryption
    ├── backlinks/        # Knowledge graph and bidirectional link manager
    ├── backup/           # ZIP backup archives and safe restore
    ├── import_export/    # Markdown file import/export and PDF generation
    ├── templates/        # Built-in note templates
    ├── trash/            # Soft-deletion, recovery, and purge
    └── settings/         # Privacy preferences, security toggles, diagnostics
```

---

## 🚀 Building & Testing

### Prerequisites
- Flutter SDK `^3.38.7`
- Android SDK 34+ / JDK 17

### Development Commands
```bash
# Get dependencies
flutter pub get

# Format source code
dart format .

# Static analysis
flutter analyze

# Run test suite
flutter test

# Build Android debug APK
flutter build apk --debug
```

---

## 🔒 Security Summary

| Data Element | Storage Location | Encryption at Rest |
| :--- | :--- | :--- |
| Standard Notes | SQLite (`project_notes.db`) | App-private internal storage; unencrypted |
| Standard Attachments | Internal Storage (`attachments/`) | App-private internal storage; unencrypted |
| Vault Notes | SQLite (`notes` table) | **Encrypted** (AES-256-CBC + HMAC-SHA256) |
| App Lock PIN | Android Keystore (`flutter_secure_storage`) | **Encrypted** (Platform Keystore) |
| Vault Passphrase / Key | User memory (never stored on disk) | Not persisted on disk |
| Encrypted Backups | User-chosen export target | **Encrypted** (AES-256-CBC + HMAC-SHA256) |

---

## 📋 Project Status

The project is currently undergoing full production hardening for Google Play release following the comprehensive phased engineering roadmap documented in `docs/VERIFICATION.md` and `AUDIT_REPORT.md`.
