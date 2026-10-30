# Test Plan
Unit: URL validation/normalization, platform detection, extractor parsing (use saved HTML/JSON fixtures, no live network), note schema validation, Markdown generation, duplicate detection, repository CRUD (in-memory drift), error-to-message mapping.
Widget: Home URL field validation, Note card, Library empty state.
Integration (later phases): share intent reception, DB persistence across restart, Gemini provider with mocked HTTP, export, provider switching.
Device: test on at least 2 physical/emulated devices (different Android versions/screen sizes) before release.
Acceptance (from SRS 13.4): shared URL opens app; manual URL works; structured note from available material; missing transcripts reported honestly; notes saved/edited/searched/reopened offline; export keeps formatting + source links; quota failure doesn't corrupt notes; offline mode sends nothing externally; missing local model doesn't crash; no paid server needed.
Reporting rule: only report a test as passed if it was actually run; paste the real summary line.
