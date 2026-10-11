# Privacy Statement and Data Isolation — Project Notes

## 1. Zero Network Access Guarantee

Project Notes does not declare or request the `android.permission.INTERNET` permission in `AndroidManifest.xml`. As a consequence, the Android operating system enforces a strict sandbox boundary that blocks all outbound and inbound socket connections at the kernel level.

The application cannot:
- Transmit note titles, content, or metadata to any remote server.
- Phone home for license checks, telemetry, or analytics.
- Fetch remote fonts, images, or assets.
- Transmit error reports or stack traces over the network.

---

## 2. Zero User Profiling and Tracking

- **No User Accounts:** No account registration, email verification, phone number capture, or single-sign-on (SSO) providers are implemented.
- **No Third-Party Telemetry:** No Google Analytics, Firebase, Sentry, Mixpanel, Crashlytics, or advertising networks are included in the dependency tree.
- **No Unique Device Tracking:** No Android Advertising ID (AAID), IMEI, or device fingerprinting routines are called.

---

## 3. Storage Sandboxing

All user-generated assets—including the SQLite database, preferences JSON, and attachment files—are stored strictly within app-private directories (`/data/user/0/com.projectnotes.project_notes/app_flutter/`). Other non-root Android applications cannot access this sandboxed storage.

---

## 4. Play Console Data Safety Declaration

When publishing to Google Play, the Data Safety questionnaire should be answered as follows:
- **Data Collected:** None.
- **Data Shared:** None.
- **Data Encrypted in Transit:** Not applicable (zero network transfer).
- **Data Deletion:** Full user-initiated deletion supported locally (Empty Trash, Delete Account not applicable).
