# Implementation Plan — Project Notes UI/UX Overhaul & Feature Expansion

**Product Vision:** A world-class, private, offline-first Android notes application synthesizing the best capabilities from the top industry leaders:
- **Google Keep:** Quick capture, color coding, fluid bottom dock, checklists, reminders.
- **Obsidian & Logseq:** `[[WikiLinks]]` with autocomplete, backlinks, daily notes / journaling, knowledge graph.
- **Notesnook & Standard Notes:** Zero-knowledge AES-256 PBKDF2 encryption, protected vault, in-editor note locking.
- **Notion & UpNote:** Interactive slash commands (`/`), rich callout boxes, collapsible blocks, polished typography.
- **Microsoft OneNote & Samsung Notes:** Advanced drawing canvas with notebook paper templates (ruled, grid, dotted), audio memos.
- **Bear & Joplin:** Typography polish, distraction-free reading, Markdown portability, full backup/restore.

---

## 1. Feature & UI/UX Roadmap by Reference App

### A. Google Keep Inspired
1. **Floating Search & Filter Header:** Clean search bar with quick avatar/vault indicator, view switcher (staggered grid vs list), and filter dialog.
2. **Bottom Quick-Capture Dock:** Persistent, elegant bottom quick action bar with one-tap text capture, checklist creation, drawing canvas, and voice memo.
3. **Editor In-Place Note Color Picker:** Ability to tint the note card and the editor surface with curated pastel/jewel tones.
4. **Enhanced Note Cards:** Checklist progress indicator (e.g. `2/5 completed`), audio memo preview badge, and attachment thumbnails.

### B. Obsidian & Logseq Inspired
1. **One-Tap Daily Notes / Journal:** Instant creation or opening of today's Daily Note (`YYYY-MM-DD`) with structured intentions, gratitude, and reflection prompts.
2. **Interactive `[[WikiLinks]]` Autocomplete:** Typing `[[` inside the note editor displays an instant overlay suggesting existing note titles for seamless bidirectional linking.
3. **Clickable WikiLinks in Preview & Backlinks Bar:** Tap any `[[Link]]` to navigate directly to the linked note.
4. **Reading & Writing Stats Bar:** Real-time word count, character count, and estimated reading time.

### C. Notion & UpNote Inspired
1. **Interactive Slash Commands (`/`):** Typing `/` in editor reveals a quick-insertion menu for:
   - Headings (H1, H2, H3)
   - Todo Checklists (`- [ ]`)
   - Callout Boxes (`> [!NOTE]`, `> [!TIP]`, `> [!WARNING]`)
   - Bulleted and Numbered lists
   - Code blocks (` ``` `)
   - Quotes and Dividers (`---`)
   - Markdown Tables
2. **Admonition / Callout Blocks:** Beautiful styled callout cards with accent borders and icons.
3. **Refined Typography & Spacing:** Generous line heights, subtle borders, modern elevation tokens, and AMOLED pitch dark mode.

### D. Notesnook & Standard Notes Inspired
1. **Move Note to Vault from Editor:** One-tap action inside any note's menu to encrypt and move to the Protected Vault immediately.
2. **Prominent Vault Navigation:** Clean shortcut badge and tab to quickly unlock and view zero-knowledge encrypted notes.
3. **Auto-Lock Timeout Preferences:** Configurable auto-lock delay (Immediate, 1 min, 5 min, 15 min).

### E. OneNote & Samsung Notes Inspired
1. **Paper Background Templates in Drawing Canvas:** Ruled lines, grid/graph paper, dot grid, and plain white/dark canvas.
2. **Enhanced Pen & Highlighter Tools:** Quick thickness swatches, high-contrast and pastel ink palettes, smooth curve rendering.

---

## 2. Technical Architecture & File Modification Plan

| Component | Target Files | Key Additions / Refactors |
| :--- | :--- | :--- |
| **Design System** | `lib/app/theme/app_colors.dart`<br>`lib/app/theme/app_theme.dart` | AMOLED pitch dark surfaces, 12 refined note colors, callout styling tokens, badge tokens |
| **Daily Notes** | `lib/features/notes/repositories/notes_repository.dart`<br>`lib/features/home/home_screen.dart` | `getOrCreateDailyNote(DateTime date)` API with auto-generated daily template |
| **Home Dashboard** | `lib/features/home/home_screen.dart`<br>`lib/core/widgets/note_card.dart` | Floating search header, bottom quick-capture dock, daily note button, card checklist teasers |
| **Editor Super-Powers** | `lib/features/editor/screens/note_editor_screen.dart`<br>`lib/features/editor/widgets/editor_toolbar.dart` | Slash command menu (`/`), `[[` WikiLink autocomplete overlay, word/character counter, in-editor color picker, move to vault action |
| **Drawing Canvas** | `lib/features/editor/screens/drawing_screen.dart` | Paper styles: Plain, Ruled, Grid, Dots; enhanced tool selector and stroke width bar |
| **Settings & Security** | `lib/features/settings/settings_screen.dart`<br>`lib/core/storage/preferences_service.dart` | Auto-lock timeout duration options, AMOLED pitch black theme toggle |

---

## 3. Execution Phases

- **Phase 1:** Core Data Layer & Theme Tokens (Daily Notes repository logic, expanded note colors, AMOLED dark mode).
- **Phase 2:** Note Editor Super-Powers (Slash command menu `/`, WikiLink autocomplete `[[`, word counter, in-editor color picker, lock to vault).
- **Phase 3:** Drawing Canvas Overhaul (Samsung Notes/OneNote style paper backgrounds: Ruled, Grid, Dots).
- **Phase 4:** Home Dashboard & UI Revamp (Google Keep floating search, bottom dock, daily note trigger, revamped card layouts).
- **Phase 5:** Automated Verification, Analysis & Build Verification.
