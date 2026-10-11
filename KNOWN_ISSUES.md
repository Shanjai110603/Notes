# Known Issues & Constraints — Project Notes

This document catalogs active issues under remediation, technical platform constraints, and design invariants for Project Notes.

---

## 1. Active Issues Under Remediation (Phase 1 Blockers)

- **ISSUE-P0-1: Mock Voice Recording**
  - *Current Behavior*: Recording currently saves placeholder attachments with estimated duration.
  - *Fix Planned*: Native microphone integration via `record` package with runtime permission rationales, real AAC/M4A capture, real amplitude waveform, and persistent `duration_ms` column.
- **ISSUE-P0-2: Simulated Audio Playback**
  - *Current Behavior*: Playback modal simulates progress with a periodic timer.
  - *Fix Planned*: Integrate `just_audio` for real hardware playback, seeking, speed changes, and audio focus management.
- **ISSUE-P0-3: Unscheduled Reminders**
  - *Current Behavior*: Reminders are stored in SQLite without triggering Android system notifications.
  - *Fix Planned*: Integrate `flutter_local_notifications` with timezone awareness, Android 13+ permission flow, boot rescheduling, and notification actions.
- **ISSUE-P0-4: App Lock Stack Penetration**
  - *Current Behavior*: Lock dialog is displayed inside top routes rather than wrapping the root navigator.
  - *Fix Planned*: Move lock barrier into `MaterialApp.builder` so no underlying route is visible or accessible without authentication.
- **ISSUE-P0-5: Autosave Race & Empty Note Deletion**
  - *Current Behavior*: Emptied notes risk being deleted on exit, and un-debounced saves risk loss on fast exit.
  - *Fix Planned*: Never delete an existing note simply because its content is blanked. Flush in-flight saves on app backgrounding and wait before navigation pops.
- **ISSUE-P0-6 & P0-7: Vault State Handling**
  - *Current Behavior*: Mid-edit lock or opening locked notes could risk unencrypted writes.
  - *Fix Planned*: Hold drafts in memory if vault locks mid-edit; block disk writes until re-authenticated; enforce encryption on all vault writes.
- **ISSUE-P0-8: Restore Path Safety (Zip Slip)**
  - *Current Behavior*: Backup extraction needs strict path validation.
  - *Fix Planned*: Enforce canonical path checking on all ZIP entries, rejecting `..`, absolute paths, and oversized files.
- **ISSUE-P0-9: Android Auto Backup Disablement**
  - *Current Behavior*: Android system default cloud backup must be explicitly disabled in manifest and extraction rules.
  - *Fix Planned*: Configure `android:allowBackup="false"` and `dataExtractionRules` to forbid all Google Drive cloud backups.

---

## 2. Platform Constraints & Invariants

- **Offline-Only Sandbox:** No network SDKs or internet access permissions are permitted. All data remains exclusively on the Android device.
- **Hardware Keystore:** Biometrics and master keys rely on the device Keystore via `flutter_secure_storage`. PIN fallback is provided on devices without biometric hardware.
- **Storage Boundaries:** Notes and attachments are stored in app-private sandboxed directories (`context.filesDir`), inaccessible to other apps.
