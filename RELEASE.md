# Release Strategy & Google Play Deployment — Project Notes

## 1. Application Metadata

- **Application Name:** Project Notes
- **Working Application ID:** `com.projectnotes.project_notes`
- **Target SDK:** 34+ (Android 14 / 15)
- **Minimum SDK:** 23 (Android 6.0 Marshmallow) for Keystore & Biometrics compatibility
- **Version Name:** 1.0.0
- **Version Code:** 1

---

## 2. Android App Bundle (AAB) Generation

To produce a production release bundle:

1. Create or reference the production upload keystore:
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Configure keystore properties in `android/key.properties` (never commit passwords to git):
   ```properties
   storePassword=<PASSWORD>
   keyPassword=<PASSWORD>
   keyAlias=upload
   storeFile=../upload-keystore.jks
   ```

3. Build the release App Bundle:
   ```bash
   flutter build appbundle --release
   ```

The output bundle will be located at:
`build/app/outputs/bundle/release/app-release.aab`

---

## 3. Google Play Store Listing Materials

### Short Description (80 characters)
Private, offline-first notes, tasks, checklists & knowledge graph. No cloud needed.

### Full Description
Project Notes is a beautiful, privacy-first personal knowledge management and note-taking workspace designed for Android.

**Why choose Project Notes?**
- 🛡️ **Zero Cloud Dependency:** Operates 100% offline. No accounts, login, or tracking.
- 🔒 **Zero-Knowledge Vault:** Protect sensitive information with AES-256 authenticated encryption.
- ⚡ **Instant Capture:** Quick notes, structured checklists, color palettes, and tagging.
- 🌐 **Bidirectional Links:** Link your ideas with `[[Note]]` syntax and explore your interactive 2D Knowledge Graph.
- 📁 **Flexible Organization:** Nested folders, multi-tag filtering, pinning, and trash recovery.
- 🔍 **Universal Local Search:** Blazing fast SQLite FTS5 search across all your notes and tasks.
- 📦 **Data Ownership:** Export and import open Markdown (.md) files or generate verified ZIP archives with media attachments.

### Permissions Audit
- `android.permission.USE_BIOMETRIC`: For biometric app lock and vault unlocking.
- `android.permission.POST_NOTIFICATIONS`: For local offline note reminders.
- `android.permission.INTERNET`: **Omitted**. The app cannot access the internet.
