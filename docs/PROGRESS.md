# Progress

## Phase 1 Audit

| Component | SRS Requirement | Initial Status | Completed Status |
| :--- | :--- | :--- | :--- |
| **AndroidManifest Share Filter** | `ACTION_SEND` (text/plain) intent-filter + `singleTop` launchMode | MISSING | **DONE** Added `ACTION_SEND` intent filter in `AndroidManifest.xml`. |
| **Drift Tables** | `notes`, `source_contents`, `tags`, `note_tags`, `settings` | PARTIAL | **DONE** Added `TagsTable`, `NoteTagsTable`, `SettingsTable` in `notes_table.dart`. |
| **Database Indexes** | Indexes on `source_url`, `title`, `updated_at` | MISSING | **DONE** Added `@TableIndex` annotations for `source_url`, `title`, and `updated_at`. |
| **Schema Migration** | `schemaVersion` & migration strategy | PARTIAL | **DONE** Bumped `schemaVersion` to 2 with `MigrationStrategy` creating tables and indexes. |
| **ProcessingState** | FR-12 states (Received, Validating, Extracting, etc.) | MISSING | **DONE** Implemented `ProcessingState` enum with all 10 states. |
| **Content Preview Screen** | Shows platform badge, URL, description, transcript status, Save/Edit/Cancel | MISSING | **DONE** Implemented `ContentPreviewScreen` in `features/preview`. |
| **Note Detail Screen** | Full note view, clickable link, copy, share, delete, favourite | MISSING | **DONE** Implemented `NoteDetailScreen` in `features/note_detail`. |
| **Note Create / Edit Screen** | Title, body, category picker, tags add/remove, dirty check | MISSING | **DONE** Implemented `NoteEditScreen` and FAB on `LibraryScreen`. |
| **Duplicate URL Dialog** | Open existing / Create another / Cancel on duplicate URL | MISSING | **DONE** Implemented `DuplicateUrlDialog` and integrated into Save workflow. |
| **Delete Confirmation** | Confirm dialog before note deletion | MISSING | **DONE** Implemented `DeleteConfirmDialog` in `LibraryScreen` & `NoteDetailScreen`. |
| **Settings Persistence** | Key-value settings table | MISSING | **DONE** Drift `SettingsTable` ready in schema version 2. |

## Phase 2 Audit

| Component | SRS Requirement | Status | Completed Status / Details |
| :--- | :--- | :--- | :--- |
| **ExtractedContent & Status** | `ExtractedContent`, 8 `ExtractionStatus` states, field origins | EXISTS | **DONE** Complete with `toJson`/`fromJson` in `lib/domain/entities/extracted_content.dart`. |
| **Safe HTTP Client** | 15s/30s timeouts, max 5 redirects, http/https only, 2 MB cap, UA `PinchlyApp/1.0` | EXISTS | **DONE** Safe factory with request/response interceptors in `lib/data/extractors/safe_http_client_factory.dart`. |
| **Extractors & Registry** | Web, YouTube, Social, Manual, ExtractorRegistry | EXISTS | **DONE** Extractor registry routing platform/URI in `lib/data/extractors/`. |
| **AnalyzeUrlUseCase** | State transitions (`received`..`completed`/`failed`) + cancel | EXISTS | **DONE** Uses Riverpod provider and `CancelToken` in `lib/application/usecases/analyze_url_use_case.dart`. |
| **Preview Screen** | Stage text, thumbnail with fallback, status chip, warnings, links count, paste sheet ("Added by you"), Retry, Cancel, Save, Save-as-source-link | PARTIAL | **DONE** Added thumbnail with fallback, "Stage: X" label, "Added by you" tag on paste sheet, and explicit "Save as Source-link Note". |
| **Save Transaction** | Sectioned body (Description/Transcript/Page text/Added by you) + `source_contents` rows in 1 transaction | PARTIAL | **DONE** Added sectioned headings with `(Added by you)` origin markers and transactional `source_contents` inserts. |
| **Note Detail Screen** | Shows extraction status chip + limitation line when partial/metadataOnly/loginRequired/unavailable | MISSING | **DONE** Added `_buildStatusChip` and styled amber limitation banner explaining platform boundary. |
| **Test Suite Coverage** | Use-case transitions, cancel, repo origin values, preview widget test, size-cap abort, login wall, hidden-element stripping, YouTube URL shapes, partial failure | PARTIAL | **DONE** Added `analyze_url_use_case_test.dart`, size-cap abort test, partial failure test, and origin assertions. |

## Phase 3 Audit (Online AI, Gemini & Groq Router)

### Step 0 HTTP Safety Verification (Production Code)
- Only http/https accepted including on redirects: YES (`SafeHttpClientFactory` interceptors validate scheme on request and redirect)
- Max 5 redirects enforced: YES (`followRedirects: true, maxRedirects: 5`)
- 2 MB response size cap aborts: YES (`SafeHttpClientFactory` aborts stream/response if Content-Length or stream exceeds 2 MB)
- Timeouts 15s connect / 30s receive: YES (`connectTimeout: Duration(seconds: 15), receiveTimeout: Duration(seconds: 30)`)

### Model Verification Status
- Gemini default model: `gemini-2.5-flash` - VERIFIED from official Google AI documentation.
- Groq default model: `llama-3.3-70b-versatile` - VERIFIED from official Groq documentation (`console.groq.com/docs/models`).
- Live AI calls made by agent: NONE. All tests use mocked responses/fixtures with zero API keys required or logged.

| Component | SRS Requirement | Status | Completed Status / Details |
| :--- | :--- | :--- | :--- |
| **HTTP Safety Verification (Step 0)** | 15s/30s timeouts, max 5 redirects, http/https only on req/redirect, 2 MB cap | EXISTS | **DONE** Verified in production code (`safe_http_client_factory.dart`) with redirect and abort interceptors. |
| **NoteSchema v1 & Validator** | NoteSchema (9 categories, hi/en/hinglish, sections, entities, links, uncertainties), pure Dart validator | EXISTS | **DONE** Implemented in `note_schema.dart` & `note_schema_validator.dart` (enforces limits, unverified pricing -> unknown). |
| **Markdown Renderer & Classifier** | Clean readable markdown, heuristic content classifier | EXISTS | **DONE** Implemented in `note_markdown_renderer.dart` and `content_classifier.dart`. |
| **Prompt Builder & Untrusted Boundary** | System instructions, `<source>` untrusted boundary, provider char caps | EXISTS | **DONE** Implemented in `prompt_builder.dart` supporting 24k cap (Gemini) and 12k cap (Groq) without leaking system instructions. |
| **Gemini & Groq Note Providers** | Official REST API, headers auth, 1 retry on malformed JSON, plain-text fallback, friendly error mapping | EXISTS | **DONE** Implemented in `gemini_note_provider.dart` and `groq_note_provider.dart` (401, 404, 413, 429 quota handling, safety blocked). Keys never logged. |
| **ApiKeyStore & Multi-Provider Settings** | Secure storage, AI mode selector (Smart Auto, Gemini, Groq, Offline), model selectors, test connections, dual consent switches | EXISTS | **DONE** Implemented in `api_key_store.dart`, `settings_controller.dart`, and `settings_screen.dart` with key isolation and migration. |
| **ProviderRouter & Smart Auto** | Smart routing (short <= 10k -> Groq, long -> Gemini), single fallback on 429/5xx/timeout/unusable, offline blocked | EXISTS | **DONE** Implemented in `provider_router.dart` and wired into `generate_note_use_case.dart`. Real provider saved in `notes.ai_provider`. |
| **Content Preview & Note Detail AI** | Template/language pickers, used provider chip, fallback notice banner, draft review card, native section renderer | EXISTS | **DONE** Integrated into `content_preview_screen.dart` and `note_detail_screen.dart`. |
| **Persistence in 1 Transaction** | Persist AI markdown & json into `notes` & `source_contents` (`ai_generated`) | EXISTS | **DONE** Implemented in `note_repository.dart` in a single Drift database transaction. |

### Known Limitations
- Social media sites (Instagram/Facebook) aggressively enforce login walls; the extractor reports `loginRequired` or `unavailable` gracefully without attempting credential bypass.
- Single-page JavaScript-heavy websites with minimal static HTML are marked `partial` with a prompt to paste text manually.
- YouTube transcript extraction is best-effort from public caption tracks without API keys.
- Free-tier Gemini and Groq API usage is subject to provider rate limits (e.g. 429 quota responses), which Smart Auto handles by falling back across providers once when available.

## Done
- **Phase 1 (Foundation)**: Complete.
- **Phase 2 (Content Extraction)**: Complete and closed.
- **Phase 3 (Online AI, Gemini & Groq Router)**: Complete and closed. 68 passing tests (+68 ~1 skipped live smoke test), 0 analyzer issues, debug APK successfully assembled.
- **Pinchly Rebrand & Golden Hour Makeover**: Complete.
  - Phase A: Baseline test suite verified (+68 ~1), secrets scanned (0 real keys found), hotlinks audited (0 stock images).
  - Phase B: Full rename to Pinchly (`com.pinchly.app`), Golden Hour M3 palette (#4A2A5E / #FF6B4A / #FFB26B / #FFF8F3), WCAG 2.1 contrast >= 4.5:1 verified for all text/container combinations in light and dark mode, adaptive vector icon added.
  - Phase C: Itinerary section and schema validator, PromptBuilder travel templates for Gemini & Groq, recipe null quantity chip ("quantity not given"), Home "Recipes" & "Trips" cards with live note counts, Library category filter chips (All / Recipes / Trips / Other), full test coverage added (+73 ~1 passing).

## Pinchly Audit

| Component | Status | Details / Justification |
| :--- | :--- | :--- |
| **NoteCoverBanner** | EXISTS | Renders category gradient/hero cover banner with category badges and source link. |
| **category_visuals** | EXISTS | Centralized theme-derived visuals for Recipes (coral), Trips (dusk purple), Tools/Tutorials (apricot), and others. |
| **CoreNoteCard thumbnails** | EXISTS | Shows note thumbnail in Library and Home screens with local gradient fallback. |
| **cached_network_image dependency** | EXISTS | Justified: high performance caching for source thumbnails, strict http/https scheme check, local icon/gradient `errorWidget` fallback. |
| **classifier categories** | EXISTS | Recipes, Travel, Tutorials, Tools/Directory, Tech, Educational, and General. |
| **itinerary section type** | EXISTS | Added `ItinerarySection`, `ItineraryDay`, `ItineraryItem` in `NoteSchema`, validator with day/item caps (<=30), HTML sanitizer, Markdown renderer with `## Day N` and bullets. |
| **Travel template in PromptBuilder** | EXISTS | Day-wise plan from source only for Gemini and Groq, strict untrusted boundary, JSON schema, null cost/time allowance. |
| **recipe ingredient checklist/time badges/steps** | EXISTS | Servings, prep/cook time chips, numbered steps, interactive checkbox ingredients with "(quantity not given)" fallback. |
| **Home "Recipes" and "Trips" category cards** | EXISTS | Large coral (#FF6B4A) and dusk purple (#7A5C99) cards with note counts from DB; tapping navigates to Library with filter. |
| **Library category filter chips** | EXISTS | Horizontal FilterChips (All / Recipes / Trips / Other) dynamically filtering the notes list. |
| **theme contrast test** | EXISTS | WCAG 2.1 formula test in `test/unit/theme_contrast_test.dart` asserting all primary, background, surface, coral, and apricot pairs >= 4.5:1. |

### Decisions Log
- **ApplicationId Changed to `com.pinchly.app`**: Fresh install required; existing NoteLoom app installs will not upgrade in-place. Users must reinstall and re-enter API keys in Settings.
- **Root directory kept as `./noteloom`**: To prevent broken paths in local environments and subagents.
- **Stock images prohibited**: All fallbacks strictly use local gradients and vector icons.

## Pending
- Phase 4: Offline AI (On-device LLM / MediaPipe / GGUF).

## Blockers
- (none)
