# Implementation Audit Report & Release Roadmap — Project Notes

**Project:** Project Notes (Private, Offline-First Android Notes Application)  
**Date of Audit:** October 2026  
**Auditor:** Principal Mobile Security, Flutter & QA Engineer  
**Status:** In Active Remediation (Phase 0 Complete, Phase 1 Starting)

---

## 1. Executive Summary

This comprehensive audit evaluated the codebase, SQLite database schema, cryptographic architecture, UI controllers, and Android platform integration of **Project Notes**.

The application is built on a strong offline foundation:
- Zero external network permissions (`android.permission.INTERNET` is not declared).
- Complete local-first SQLite persistence.
- Encrypted vault feature with PBKDF2 key derivation and authenticated AES-256 encryption.
- Biometric App Lock integration via Android Keystore.
- Fast visual note editing with interactive checklists, drawings, and local export.

However, an in-depth review identified critical P0 blockers (potential data loss during editing interruptions, mock audio/reminder implementations requiring native engine backing, restore path traversal risks, and Android Auto Backup configuration) that must be remediated before publishing to Google Play.

---

## 2. P0 Release Blockers (Immediate Remediation - Phase 1)

| Blocker ID | Pillar | Description | Severity | Remediation Strategy |
| :--- | :--- | :--- | :--- | :--- |
| **P0-1** | Media | Voice recording currently stores placeholder attachments with static duration metadata | P0 Blocker | Integrate production `record` package for real AAC/M4A capture, runtime microphone permission with rationale screen, real audio amplitude waveform, and `duration_ms` column in database. |
| **P0-2** | Media | Audio playback dialog relies on simulated timers rather than native audio engine | P0 Blocker | Integrate `just_audio` (or `audioplayers`) for real seekable playback, speed control, audio focus handling, and resource disposal. |
| **P0-3** | Tasks | Reminders are persisted in SQLite but lack platform notification scheduling | P0 Blocker | Integrate `flutter_local_notifications` with timezone support, Android 13+ `POST_NOTIFICATIONS` runtime permissions, inexact alarm scheduling, boot rescheduling, and notification snooze/completion. |
| **P0-4** | Security | App lock dialog can be bypassed or reveal routes when sub-routes are pushed | P0 Blocker | Elevate app lock into `MaterialApp.builder` as a root overlay above the `Navigator` stack. Lock vault synchronously whenever app locks. |
| **P0-5** | Data Loss | Clearing note text or exiting rapidly can trigger unintended note deletion | P0 Blocker | Never delete an existing persisted note because its fields are emptied. Only discard unpersisted notes. Flush pending debounced saves on `AppLifecycleState.paused` / `inactive`. Ensure in-flight saves complete before route pop. |
| **P0-6 / P0-7** | Vault | Risk of unencrypted save if vault locks mid-edit; locked vault note opening | P0 Blocker | Never write a vault note to disk in plaintext. If vault locks during editing, hold draft in memory and block disk write until re-unlocked. Never open locked vault notes in editor. When moving note to vault, scrub plaintext revisions and links. |
| **P0-8** | Security | Backup restore path safety (Zip Slip vulnerability) | P0 Blocker | Reject any archive entry or file path with `..`, absolute paths, or paths resolving outside target attachments directory. Cap archive size and entry count. |
| **P0-9** | Privacy | Android Cloud Auto-Backup defaults | P0 Blocker | Explicitly configure `android:allowBackup="false"` with `dataExtractionRules` and `fullBackupContent` excluding all cloud uploads, enforcing user-driven encrypted exports as the sole backup path. |

---

## 3. High-Priority Hardening (Phase 2 & Phase 3)

- **Vault Cryptography Upgrade:** Migrate to AES-256-GCM with 12-byte random nonce, Argon2id/high-iteration PBKDF2 in an isolate, and a master key wrapped by user key.
- **PIN Hardening:** 4–8 digits with salt, exponential backoff, lockout counter, and cooldown timer.
- **Automatic Inactivity Lock:** Configurable timers (immediate, 30s, 1m, 5m) enforced in foreground and background.
- **Privacy Screen:** Enforce `FLAG_SECURE` whenever app lock or vault is enabled.
- **Restore Streaming:** Stream ZIP archives to avoid whole-file heap allocations; atomic transactional database commits.
- **State Management & Refactoring:** Modularize large controllers (`note_editor_screen.dart`, `home_screen.dart`) into focused widgets and repositories under 400 lines each.

---

## 4. Audit Baseline Results

- `flutter analyze`: **0 issues found**
- `flutter test`: **28 tests passing**
- Ephemeral platform folders (`ios`, `macos`, `windows`, `linux`, `web`) and build artifacts removed.
- Discontinued `flutter_markdown` package replaced with maintained `flutter_markdown_plus`.
- `sqflite_common_ffi` scoped strictly to `dev_dependencies`.
