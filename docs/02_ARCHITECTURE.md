# Architecture Decisions
- Name: NoteLoom, package com.noteloom.app, Flutter stable channel.
- State: flutter_riverpod. Navigation: go_router. DB: drift (SQLite). HTTP: dio. HTML parse: html. Secrets: flutter_secure_storage (user enters Gemini key in Settings; NEVER in code/repo).
- Models: plain immutable Dart classes with manual fromJson/toJson (avoid extra codegen). build_runner only for drift.
- Layers (dependency direction: presentation -> application -> domain <- data):
  - presentation: screens, widgets, controllers (Riverpod notifiers)
  - application: use cases (AnalyzeUrlUseCase, GenerateNoteUseCase, SaveNoteUseCase, ExportNoteUseCase), processing orchestrator with explicit state machine (FR-12 states)
  - domain: entities (Note, ExtractedContent, NoteSchema, ProcessingState, AppError), interfaces (IContentExtractor, ITranscriptProvider, INoteGenerationProvider, INoteRepository, IExportService, IModelManager)
  - data: drift DB + repositories, extractors, Gemini provider, export service
  - native: Android share intent handling, future LiteRT-LM channel
- Errors: sealed AppError hierarchy mapped to user-friendly messages; never leak stack traces/secrets.
- Result handling: use a simple Result<T> (success/failure) type in domain; no exceptions across layer boundaries.
- Android: min SDK decided after checking Flutter default + package requirements; record decision with reason in this file under "Decisions Log".
- Offline AI is Phase 5; only leave interface + stub now.
## Decisions Log
- 2026-10-27: Set minSdk = 24 (Android 7.0 Nougat) in android/app/build.gradle.kts. Reason: Default flutter minSdkVersion is 21, but modern SQLite (drift/sqlite3_flutter_libs), secure storage, and planned LiteRT-LM / native on-device runtime modules require API level 24 or higher for reliable native C++ / NDK and scoped storage / crypto support without multidex / desugaring edge cases.
