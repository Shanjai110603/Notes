# Dependency Review & Licenses — Project Notes

This document catalogues all direct external dependencies utilized in Project Notes along with their license classifications and architectural justification.

| Package | Version | License | Architectural Rationale |
| :--- | :--- | :--- | :--- |
| **`sqflite`** | `^2.4.2` | BSD-2-Clause | Standard, robust SQLite plugin for Android and iOS with native FTS5 full-text search support. |
| **`sqflite_common_ffi`**| `^2.4.0` | BSD-2-Clause | Enables in-memory SQLite FFI engine for blazing-fast desktop and unit test execution without device dependencies. |
| **`path` / `path_provider`**| `^1.9.1` / `^2.1.6` | BSD-3-Clause | Safe, platform-agnostic file path manipulation and app-private sandbox storage resolution. |
| **`uuid`** | `^4.6.0` | MIT | Generates cryptographically unique UUID v4 identifiers ensuring stability across moves, renames, and imports. |
| **`intl`** | `^0.20.3` | BSD-3-Clause | Standard internationalization, date formatting, and Unicode/locale-aware timestamps. |
| **`crypto`** | `^3.0.7` | BSD-3-Clause | Computes SHA-256 integrity hashes for backup verification manifests and HMAC generation. |
| **`encrypt`** | `^5.0.3` | BSD-3-Clause | Mature AES symmetric encryption wrapper used for the authenticated vault construction. |
| **`pointycastle`** | `^3.9.1` | MIT | Established cryptographic primitives providing PBKDF2-HMAC-SHA256 key derivation. |
| **`flutter_secure_storage`**| `^11.2.0` | BSD-3-Clause | Hardware-backed Android Keystore storage for App Lock PIN hash and vault verification tokens. |
| **`local_auth`** | `^3.0.2` | BSD-3-Clause | Android BiometricPrompt integration enabling secure fingerprint and face unlock. |
| **`file_picker`** | `^13.1.0` | MIT | Native Android file picker for selecting attachments and choosing backup ZIP file locations. |
| **`share_plus`** | `^13.3.1` | BSD-3-Clause | Android system share sheet integration for sharing note content and exporting files. |
| **`archive`** | `^4.3.0` | Apache-2.0 | High-performance ZIP compression engine used for full-library backups with attachments. |
| **`flutter_markdown`** | `^0.7.7` | BSD-3-Clause | Fast, selectable Markdown rendering in the Note Editor preview tab. |
| **`collection`** | `^1.19.1` | BSD-3-Clause | Essential Dart collection utilities and equality helpers. |

---

## License Compliance
All dependencies use permissive open-source licenses (MIT, BSD-2-Clause, BSD-3-Clause, Apache-2.0). None impose copyleft requirements or proprietary server dependencies.
