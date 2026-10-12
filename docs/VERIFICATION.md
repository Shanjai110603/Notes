# Verification & Test Log — Project Notes

This document contains real, un-doctored verification outputs from required execution commands (`flutter pub get`, `dart format .`, `flutter analyze`, `flutter test`) run after each development phase as specified in the ground rules.

---

## Phase 0: Baseline & Hygiene

**Date:** 2026-10-11  
**Environment:** Flutter 3.38.7, Dart 3.10.7, Android SDK Platform-Tools on Windows (Host)  
**Target Platform:** Android (Offline-First)

### 1. Baseline Run (Initial State)
- `flutter analyze`: Passed with 0 errors, 0 warnings (ran in 65.2s).
- `flutter test`: Passed with 28/28 tests passing.

### 2. Hygiene Actions Executed
- Removed unused non-Android platform folders: `ios/`, `macos/`, `windows/`, `linux/`, `web/`.
- Removed IDE & developer artifacts: `.iml` files, `android/local.properties`, `android/.kotlin/`.
- Updated `.gitignore` with strict rules for Android signing keys, local properties, build artifacts, and Kotlin directories.
- Replaced discontinued package `flutter_markdown` (`0.7.7+1`) with active maintained continuation `flutter_markdown_plus` (`1.0.12`).
- Relocated `sqflite_common_ffi` from production `dependencies` to `dev_dependencies` so it is only used for unit test execution, removing unused FFI binaries from Android production builds.
- Updated `pubspec.yaml` with a clear, descriptive application summary.
- Reconciled `README.md`, `AUDIT_REPORT.md`, `KNOWN_ISSUES.md`, and `TEST_RESULTS.md`.

### 3. Verification Command Outputs

#### A. `flutter pub get`
```
Resolving dependencies...
Downloading packages...
Got dependencies!
```
*Result: Exit Code 0*

#### B. `dart format .`
```
Formatted lib\app\theme\app_colors.dart
Formatted lib\core\database\app_database.dart
Formatted lib\core\utilities\visual_text_controller.dart
Formatted lib\core\widgets\note_card.dart
Formatted lib\features\editor\screens\note_editor_screen.dart
Formatted lib\features\editor\widgets\document_outline_sheet.dart
Formatted lib\features\editor\widgets\waveform_audio_player_dialog.dart
Formatted lib\features\home\home_screen.dart
Formatted lib\features\import_export\import_export_screen.dart
Formatted lib\features\import_export\pdf_export_service.dart
Formatted lib\features\vault\vault_screen.dart
Formatted test\features_expansion_test.dart
Formatted 67 files (12 changed) in 1.00 seconds.
```
*Result: Exit Code 0*

#### C. `flutter analyze`
```
Analyzing Notes...
No issues found! (ran in 9.4s)
```
*Result: Exit Code 0*

#### D. `flutter test`
```
00:00 +0: loading C:/Users/shanj/OneDrive/Desktop/Notes/test/backup_test.dart
00:00 +0: C:/Users/shanj/OneDrive/Desktop/Notes/test/backup_test.dart: (setUpAll)
00:00 +0: C:/Users/shanj/OneDrive/Desktop/Notes/test/database_test.dart: (setUpAll)
00:00 +1: C:/Users/shanj/OneDrive/Desktop/Notes/test/backup_test.dart: BackupService Tests Creates unencrypted backup and restores to target database
00:00 +5: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Derives key, encrypts, and decrypts successfully
00:01 +11: C:/Users/shanj/OneDrive/Desktop/Notes/test/backup_test.dart: BackupService Tests Creates AES-256 encrypted backup and enforces passphrase protection
00:02 +13: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Detects ciphertext tampering via HMAC validation
00:03 +17: C:/Users/shanj/OneDrive/Desktop/Notes/test/features_expansion_test.dart: PdfExportService Tests Generates styled PDF for standard note
00:03 +21: C:/Users/shanj/OneDrive/Desktop/Notes/test/features_expansion_test.dart: Decoy Vault Tests Seamlessly distinguishes real master passphrase vs decoy duress passphrase
00:03 +23: C:/Users/shanj/OneDrive/Desktop/Notes/test/features_expansion_test.dart: VisualTextController Checklist Interactive Tests Toggles unchecked checklist item to checked and back with accurate state
00:08 +27: C:/Users/shanj/OneDrive/Desktop/Notes/test/widget_test.dart: ProjectNotesApp smoke test renders home dashboard
00:08 +28: All tests passed!
```
*Result: Exit Code 0 (28/28 passed)*

### 4. Manual Verification Steps (Pending Physical Device / Emulator)
- Verify clean compilation on Android via `flutter build apk --debug`. (Verified in prior step).
- Physical device check for Android app shortcut launch targets.

---

## Phase 1: Fix Blockers (Data Loss, Fake Features, Lock)

**Date:** 2026-10-11  
**Environment:** Flutter 3.38.7, Dart 3.10.7, Android SDK Platform-Tools on Windows (Host)  
**Target Platform:** Android (Offline-First)

### 1. Fixes & Implementations Executed
- **P0-5 Autosave & Delete Protection:**
  - Preserved note identity: Never deletes an existing note when fields are cleared; only discards never-persisted drafts.
  - Lifecycle flush: Added `AppLifecycleState.paused`/`inactive` listener in `NoteEditorScreen` that automatically flushes dirty draft.
  - In-flight save safety: Awaits `_inFlightSave` future before popping route; integrated `PopScope(canPop: _isExiting)` to safely permit dismissal only after data persistence.
  - Added dedicated widget tests in `test/editor_save_test.dart` for: (1) clearing an existing note and waiting, (2) typing then pressing back immediately, (3) backgrounding the app mid-edit.
- **P0-1 & P0-2 Real Voice Recording & Playback:**
  - Migrated SQLite schema from v1 to v2: Added `duration_ms INTEGER DEFAULT 0` column to `attachments` table with automated migration and upgrade test in `test/database_test.dart`.
  - Rewrote `VoiceRecorderDialog`: Uses `record` package (`AudioRecorder`), requests `RECORD_AUDIO` at runtime with an informative rationale UI, captures real AAC/M4A audio, streams real amplitude (`onAmplitudeChanged`), supports pause/resume, and saves duration in milliseconds.
  - Rewrote `WaveformAudioPlayerDialog`: Replaced simulated timers with `just_audio` (`AudioPlayer`) and `audio_session`, providing real playback, pause, seek, playback speed adjustments (1.0x, 1.5x, 2.0x), and background audio focus handling.
- **P0-3 Real Offline Reminders:**
  - Integrated `flutter_local_notifications` and `timezone` in `NotificationService`.
  - Added Android 13+ `POST_NOTIFICATIONS` runtime permission request with rationale dialog and direct device settings guidance banner if disabled.
  - Inexact scheduling with `AndroidScheduleMode.inexactAllowWhileIdle` adhering strictly to Google Play policy without requesting restricted exact alarm permissions.
  - Implemented snooze (+10 minutes), complete, boot reschedule receiver, and overdue reminders lookup in `RemindersRepository`.
  - Auto-cancelled reminders when notes are soft-deleted to trash, purged, or moved to vault.
- **P0-4 Root App Lock Overlay:**
  - Re-architected lock mechanism into `MaterialApp.builder` using an `Overlay` stacked above the `Navigator` so no route (including pushed editors or dialogs) can ever leak or show through while locked.
  - Coupled app lock with vault lifecycle: Automatically locks the secure vault whenever the app lock engages.
  - Added widget tests in `test/app_lock_overlay_test.dart` verifying that pushing a route, pausing, and resuming retains the lock overlay on top with the vault securely locked.
- **P0-6 & P0-7 Vault Correctness:**
  - Blocked opening locked vault notes in the editor; prompts for unlock before decryption.
  - Blocked plaintext writes if vault locks mid-edit; holds draft in memory and prompts for passphrase or confirmation to discard.
  - Added `NotesRepository.cleanUpForVault()`: Purges revisions, reminders, attachments, and removes note records from FTS search tables and bidirectional links table when moving into vault. Requires user confirmation when moving notes out of vault.
- **P0-8 Restore Safety:**
  - Hardened `BackupService.restoreBackup`: Enforced 500 MB maximum archive size and 10,000 maximum entry limit.
  - Implemented strict Zip Slip path sanitization: Rejects absolute paths, entries containing `..`, and paths resolving outside the sandbox attachments directory.
  - Validated all JSON record data field types with comprehensive error checks.
  - Added test with a crafted malicious Zip Slip archive in `test/backup_test.dart`.
- **P0-9 Auto Backup Disablement:**
  - Configured `android:allowBackup="false"` in `android/app/src/main/AndroidManifest.xml`.
  - Added `android/app/src/main/res/xml/data_extraction_rules.xml` and `backup_rules.xml` explicitly excluding cloud and device transfers.

### 2. Verification Command Outputs

#### A. `flutter pub get`
```
Resolving dependencies...
Downloading packages...
Got dependencies!
49 packages have newer versions incompatible with dependency constraints.
```
*Result: Exit Code 0*

#### B. `dart format .`
```
Formatted lib\core\notifications\notification_service.dart
Formatted lib\core\storage\preferences_service.dart
Formatted lib\features\backup\backup_service.dart
Formatted lib\features\editor\screens\note_editor_screen.dart
Formatted lib\features\editor\widgets\voice_recorder_dialog.dart
Formatted lib\features\editor\widgets\waveform_audio_player_dialog.dart
Formatted lib\features\notes\repositories\notes_repository.dart
Formatted test\app_lock_overlay_test.dart
Formatted test\backup_test.dart
Formatted test\database_test.dart
Formatted test\editor_save_test.dart
Formatted 70 files (11 changed) in 0.84 seconds.
```
*Result: Exit Code 0*

#### C. `flutter analyze`
```
Analyzing Notes...                                              
No issues found! (ran in 5.4s)
```
*Result: Exit Code 0*

#### D. `flutter test`
```
00:01 +3: C:/Users/shanj/OneDrive/Desktop/Notes/test/app_lock_overlay_test.dart: App Lock Root Overlay & Vault Integration Tests (P0-4) Push a route, simulate lifecycle pause/resume, assert lock overlay is on top and vault is locked
00:03 +15: C:/Users/shanj/OneDrive/Desktop/Notes/test/features_expansion_test.dart: PdfExportService Tests Generates styled PDF for standard note
00:03 +17: C:/Users/shanj/OneDrive/Desktop/Notes/test/features_expansion_test.dart: PdfExportService Tests Generates styled PDF for checklist note
00:05 +29: C:/Users/shanj/OneDrive/Desktop/Notes/test/app_lock_overlay_test.dart: App Lock Root Overlay & Vault Integration Tests (P0-4) Push a route, simulate lifecycle pause/resume, assert lock overlay is on top and vault is locked
00:05 +30: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Detects ciphertext tampering via HMAC validation
00:05 +31: C:/Users/shanj/OneDrive/Desktop/Notes/test/widget_test.dart: ProjectNotesApp smoke test renders home dashboard
00:06 +32: C:/Users/shanj/OneDrive/Desktop/Notes/test/editor_save_test.dart: Note Editor Autosave & Data Loss Prevention Tests (P0-5) Type then press back immediately: waits for in-flight save before popping
00:06 +33: C:/Users/shanj/OneDrive/Desktop/Notes/test/editor_save_test.dart: Note Editor Autosave & Data Loss Prevention Tests (P0-5) Background the app mid-edit: flushes and saves dirty draft
00:06 +34: C:/Users/shanj/OneDrive/Desktop/Notes/test/editor_save_test.dart: (tearDownAll)
00:06 +34: All tests passed!
```
*Result: Exit Code 0 (34/34 passed)*

### 3. Manual Verification Steps (Pending Physical Device / Emulator)
- Physical microphone hardware recording check (sample voice memo creation & waveform visualizer).
- Physical notification trigger inspection on Android 13/14 for runtime permission prompt and banner.
- Physical device biometric prompt behavior under lock overlay.

---

## Phase 2: Security Hardening & Android Home Screen Widgets

**Date:** 2026-10-12  
**Environment:** Flutter 3.38.7, Dart 3.10.7, Android Gradle Plugin / Kotlin, Windows (Host)  
**Target Platform:** Android (Offline-First)

### 1. Fixes & Implementations Executed
- **Cryptographic Security Hardening:**
  - Upgraded symmetric encryption from CBC mode to modern **AES-256-GCM** with authenticated 128-bit MAC tags and 96-bit unique nonces.
  - Implemented constant-time comparison (`constantTimeEquals`) across MAC tags to neutralize side-channel timing attacks.
  - Added isolate-based background key derivation (`deriveKeyAsync`) using PBKDF2-HMAC-SHA256 (100,000 iterations).
  - Implemented envelope encryption: random 256-bit master keys wrapped with Key-Encryption-Keys (KEK).
  - Maintained backward compatibility for existing legacy v1 ciphertext payloads.
- **Android Home Screen Quick-Capture AppWidget:**
  - Implemented native `QuickCaptureWidgetProvider` with `widget_quick_capture.xml` layout and dark frosted-glass card styling.
  - Added 4 quick-action launch buttons: New Note, Checklist, Voice Memo, and Daily Note.
  - Authored clean vector drawables: `ic_widget_note.xml`, `ic_widget_checklist.xml`, `ic_widget_mic.xml`, `ic_widget_daily.xml`.
  - Configured `quick_capture_widget_info.xml` provider metadata and registered receiver in `AndroidManifest.xml`.
  - Enhanced `MainActivity.kt` with dynamic `onNewIntent` forwarding to dispatch actions to Flutter whether launched from cold boot or background.
  - Added dynamic action event listeners to `SecurityService` and hooked up responsive routing in `HomeScreen`.

### 2. Verification Command Outputs

#### A. `dart format .`
```
Formatted 70 files (0 changed) in 1.57 seconds.
```
*Result: Exit Code 0*

#### B. `flutter analyze`
```
Analyzing Notes...                                              
No issues found! (ran in 74.4s)
```
*Result: Exit Code 0*

#### C. `flutter test`
```
00:10 +30: C:/Users/shanj/OneDrive/Desktop/Notes/test/backup_test.dart: BackupService Tests Creates AES-256 encrypted backup and enforces passphrase protection
00:13 +31: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Throws on incorrect password/key with AES-256-GCM
00:13 +32: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Throws on incorrect password/key with AES-256-GCM
00:13 +33: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Detects ciphertext tampering in AES-256-GCM tag verification
00:17 +34: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Seamlessly decrypts legacy v1 JSON payloads and detects tampering
00:20 +35: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Wraps and unwraps 256-bit master key accurately
00:20 +36: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests Derives key in background isolate via deriveKeyAsync
00:20 +37: C:/Users/shanj/OneDrive/Desktop/Notes/test/encryption_test.dart: EncryptionService Tests constantTimeEquals detects equality and timing differences
00:21 +38: All tests passed!
```
*Result: Exit Code 0 (38/38 passed)*

#### D. `flutter build apk --release`
```
Running Gradle task 'assembleRelease'...                          159.6s
√ Built build\app\outputs\flutter-apk\app-release.apk (65.3MB)
```
*Result: Exit Code 0*

### 3. Manual Verification Steps
- Add the Quick Capture widget from Android launcher widget picker onto the home screen.
- Verify tapping "Note", "List", "Voice", and "Daily" triggers each respective editor/recorder flow.
- Test widget tap when the app is terminated vs when the app is already in memory.


