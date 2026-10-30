# Project Structure
lib/
  main.dart
  app/ (app.dart, router.dart, providers.dart)
  core/ (theme/, constants/, utils/ [url_utils, markdown_utils], errors/ [app_error.dart, error_messages.dart], result.dart)
  domain/ (entities/, interfaces/)
  application/ (usecases/, processing/)
  data/ (db/, repositories/, extractors/, ai/, export/, secure/)
  features/ (home/, preview/, processing/, note_detail/, library/, settings/)  each with presentation/ [screens, widgets, controllers]
test/ (unit/, widget/, fixtures/)
docs/ (all project docs + PROGRESS.md)
Rules: one class per file where practical; file names snake_case; features never import other features' internals; shared widgets go to core/widgets.
