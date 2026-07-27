## Why

There is no app that generates a full interactive course on an arbitrary topic and
then makes the studying itself accountable — freeCodeCamp's feedback, Exercism's
analysis, Execute Program's spaced repetition, and NotebookLM's personalization never
meet in one place. This change builds the v1 of exactly that (per `SPEC.md`): a
greenfield Haxe codebase where an append-only event log is the representation of
understanding from day one.

## What Changes

- Scaffold the Haxe project: pure target-agnostic core (`src/core/`, `src/gen/`),
  JS/DOM app layer (`src/app/`), utest suite, build/test hxml files.
- Course generation: topic → Cerebras (OpenAI-compatible JSON) → validated immutable
  course tree (`Course → Unit → Lesson → Item`), content-addressed nodes.
- Study sessions: flashcard, cloze, and multiple-choice items with immediate
  typographic feedback; every interaction appended to the event log.
- Spaced repetition: SM-2-lite due queue derived by folding the log.
- Stats: reviews, streak, activity heatmap — pure folds, recomputable from JSONL export.
- Persistence: append-only event log in IndexedDB with export/import.
- Responsive monochrome UI (iA Writer discipline, zero color values) shipped as an
  installable, offline-capable PWA (web + iOS home screen from one codebase).

## Capabilities

### New Capabilities
- `course-generation`: topic/source input → LLM-generated course tree, schema
  validation, content addressing, failure surfacing.
- `study-session`: presenting items, capturing answers, grading, typographic feedback,
  session lifecycle events.
- `spaced-repetition`: SM-2-lite scheduling and the due queue as a fold over history.
- `learning-history`: the append-only event log, persistence, export/import, and
  derived stats (reviews, streak, heatmap).
- `app-shell`: routing, monochrome design system, PWA install/offline behavior.

### Modified Capabilities

(none — greenfield)

## Impact

- New codebase: `src/core/`, `src/gen/`, `src/app/`, `test/`, `public/`,
  `build.hxml`, `test.hxml`.
- New dependencies: Haxe 4.3+, utest (haxelib); no runtime JS dependencies.
- External API: Cerebras chat completions, key via local config, never committed.
- No existing systems affected.
