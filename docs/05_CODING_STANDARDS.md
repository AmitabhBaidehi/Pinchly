# Coding Standards
- Dart null-safety strict; enable flutter_lints + analysis_options with strict-casts/strict-raw-types.
- No business logic in widgets; widgets read Riverpod providers only.
- No hardcoded strings for user-facing errors: use error_messages.dart. Prepare for l10n (Hindi/English) by keeping strings centralized.
- No secrets in code or repo. .gitignore must cover keys, local.properties, keystores.
- Async: never block UI thread; heavy parsing in compute()/isolates if >16ms.
- Network: dio with timeout (15s connect, 30s receive), max redirects 5, response size cap (e.g., 2 MB for pages), only http/https.
- Every public interface has doc comments. Every parser/validator has unit tests.
- Commits are not required but each phase must end with `flutter analyze` = 0 issues and `flutter test` passing.
- Minimal, safe changes: do not refactor unrelated code; preserve existing behavior when editing.
