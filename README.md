# Pinchly

**Pinch the good stuff.**  
A local-first, BYOK (Bring Your Own Key) Flutter app that turns shared URLs, YouTube videos, social media posts, and web articles into structured, searchable, offline-ready knowledge notes using on-device OCR and AI (Google Gemini & Groq).

---

## What Pinchly Solves

Useful recipes, travel guides, tutorials, and tool lists get buried in browser tabs, chat threads, and social media "Saved" folders as raw links. They are hard to search, lack structure, and disappear if a post is deleted or locked behind a login wall.

Pinchly provides a simple 3-step workflow:
1. **Capture** — Paste a URL (with smart clipboard extraction) or share straight from any Android app using the Android Share Sheet.
2. **Extract & Enrich** — Pull metadata, article text, YouTube transcripts, and on-screen text from video/post cover images via **zero-click on-device Google ML Kit OCR**.
3. **Structure & Save** — Route extracted content through **Groq** or **Gemini** (with explicit consent and automatic fallback) to generate a structured note stored locally in SQLite via **Drift**.

---

## Key Features

- **Multi-Source Content Extraction** — Extracts metadata, body text, and YouTube transcripts across web pages, YouTube (`youtube_explode_dart`), and social media links (with graceful fallback when a platform requires login).
- **Zero-Click Thumbnail OCR** — Automatically downloads cover/thumbnail images, runs on-device `google_mlkit_text_recognition`, appends detected text to the note source, and cleans up temporary files.
- **Smart Multi-Provider AI Router** — Supports **Smart Auto**, **Gemini**, **Groq**, and **Offline** modes. In Smart Auto mode, content `<= 10,000` characters routes to Groq for lower latency and longer content routes to Gemini, with automatic fallback if a provider fails.
- **Privacy-First BYOK Architecture** — No backend server, no account required, and no subscription wall. API keys are stored in platform secure storage (`flutter_secure_storage`), and external AI calls require explicit user consent.
- **Local-First Library & Search** — All notes live locally in `pinchly.sqlite` (Drift). Browse, search by title/content, filter by category (`All`, `Recipes`, `Trips`, `Tech & Tools`, `Productivity`, `Tutorials`, `Other`), and mark favourites.
- **Manual Notes & Editing** — Create or edit Markdown notes with category assignment (`General`, `Recipe`, `Directory`, `Tutorial`, `Educational`, `Comparison`, `Travel`, `Productivity`, `Business`) and custom tags.
- **Android Share Sheet Integration** — Receive `text/plain` URLs and accompanying captions directly from other Android apps.
- **Duplicate URL Detection & Clipboard Smart Paste** — Detects previously saved normalized URLs before re-processing and extracts the first valid URL + caption from clipboard text.
- **Formatted Sharing & Export** — Copy or share clean, formatted note summaries via `share_plus`.
- **System-Aware Material 3 UI** — Light and dark themes with Google Fonts, glass-style cards, and category cover banners.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework & Language** | Flutter, Dart SDK `^3.13.5` |
| **State Management** | `flutter_riverpod` (`^3.4.3`) |
| **Navigation** | `go_router` (`^18.1.1`) |
| **Local Database** | `drift` (`^2.35.3`), `sqlite3_flutter_libs` |
| **Secure Storage** | `flutter_secure_storage` (`^11.2.0`) |
| **Networking & Parsing** | `dio` (`^5.11.1`), `html` (`^0.15.7`) |
| **YouTube Extraction** | `youtube_explode_dart` (`^3.1.0`) |
| **On-Device OCR** | `google_mlkit_text_recognition` (`^0.17.1`) |
| **Platform Integrations** | `receive_sharing_intent`, `share_plus`, `url_launcher`, `image_picker` |
| **UI** | `google_fonts`, `cached_network_image`, `cupertino_icons` |
| **Testing & Tooling** | `flutter_test`, `flutter_lints`, `drift_dev`, `build_runner`, `mocktail` |

---

## Architecture

Pinchly follows a **Feature-First Clean Architecture**:

```text
lib/
├── main.dart                  # App entry point (ProviderScope)
├── app/                       # PinchlyApp, GoRouter config, core providers
├── application/               # Use cases, AI ProviderRouter, PromptBuilder, ShareIntentController
├── core/                      # Theme, colors, typography, URL/share utils, shared widgets, errors
├── data/                      # Drift DB, repositories, extractors (Web/YouTube/Social/Manual), AI providers, ApiKeyStore, ThumbnailOcrService
├── domain/                    # Entities (Note, ExtractedContent, NoteSchema), validators, interfaces
└── features/
    ├── home/                  # URL capture, smart paste, category cards, recent notes
    ├── preview/               # Extraction progress, OCR/content preview, AI generation, duplicate check
    ├── library/               # Search, category FilterChips, notes list
    ├── note_detail/           # Structured note viewer, Markdown editor, tags, sharing
    └── settings/              # AI mode selector, Gemini/Groq BYOK keys, model IDs, connection test
```

### AI Routing Flow

```mermaid
flowchart LR
    Req["GenerationRequest"] --> Mode{"AiProviderMode"}
    Mode -->|offline| Off["OfflineNoteProvider"]
    Mode -->|gemini| Gem["GeminiNoteProvider"]
    Mode -->|groq| Grq["GroqNoteProvider"]
    Mode -->|smartAuto| Len{"Length <= 10,000 chars?"}
    Len -->|Yes| Grq
    Len -->|No| Gem
    Grq -->|Fallback on error| Gem
    Gem -->|Fallback on error| Grq
```

---

## Getting Started

### Prerequisites

- Flutter SDK (matching Dart `^3.13.5`)
- Android Studio / Android SDK (or a physical Android device for Share Sheet and ML Kit OCR testing)
- Optional: A free or paid API key from [Google AI Studio (Gemini)](https://aistudio.google.com/) and/or [GroqCloud](https://console.groq.com/)

### Installation & Run

```bash
git clone https://github.com/AmitabhBaidehi/Pinchly.git
cd Pinchly
flutter pub get
flutter run
```

> **Note:** After launching the app, open the **Settings** tab to enter your Gemini and/or Groq API key, optionally customize the model ID, and tap **Test Connection** to verify it works.

### Code Generation (Drift)

If you modify database tables in `lib/data/db/`:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### Static Analysis & Tests

```bash
flutter analyze --no-fatal-infos
flutter test
```

---

## Security & Privacy Notes

- **API Keys:** Stored in `flutter_secure_storage` via `ApiKeyStore` (not in plain SQLite).
- **HTTP Hardening:** `SafeHttpClientFactory` restricts requests and redirects to `http`/`https`, enforces 15s connect / 30s receive timeouts, limits redirects to 5, and caps responses at 2 MB.
- **Explicit AI Consent:** Content is only sent to Gemini or Groq after user consent.
- **Current Caveat:** The local SQLite database (`pinchly.sqlite`) is unencrypted, and `SafeHttpClientFactory` does not currently block private/loopback IP ranges.

---

## Known Limitations

- **No Cloud Sync / Backup:** All notes are stored locally on the device in `pinchly.sqlite`.
- **Login-Walled Social Media:** Instagram/Facebook posts behind login walls cannot be fully scraped and fall back to metadata or user-provided captions.
- **Share Sheet Platform Scope:** Android Share Sheet (`ACTION_SEND` for `text/plain`) is configured; iOS/desktop share extensions are not currently included.
- **Test Maintenance Note:** Some existing tests referencing `AnalyzeUrlUseCase` need to be updated to pass the required `ocrService` parameter.

---

## Suggested GitHub Topics

`flutter`, `dart`, `riverpod`, `drift`, `sqlite`, `ml-kit`, `ocr`, `gemini`, `groq`, `byok`, `local-first`, `knowledge-management`, `android`

## License

This project is currently unpublished (`publish_to: 'none'`). Add a license file if you plan to distribute it publicly.
