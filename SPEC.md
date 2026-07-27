# Spec: Generative Learning App (unnamed — the interface speaks for itself)

Status: draft for review · 2026-07-28 · companion to `IDEA.md`

## Objective

A cross-platform app where you type any topic (or paste source material) and get a
**generated, interactive course** — outline → units → lessons → study items — that you
then actually study: flashcards, cloze deletions, multiple choice, free recall, with
immediate feedback and spaced repetition woven in. Every interaction is recorded from
day one; your **append-only history is the representation of your understanding**.

Four inspirations, four mechanics:

| Inspiration | Mechanic we take |
|---|---|
| freeCodeCamp | interactive checked exercises, immediate feedback |
| Exercism | analyzer-style feedback on your answers |
| Execute Program | spaced repetition woven into the course itself |
| NotebookLM | any topic/source → personalized generated content |

**User:** the developer (single-user, local-first). **Success:** generate a course on an
arbitrary topic, complete a study session, see stats derived purely from the event log —
on a phone (iOS, installed PWA) and in a desktop browser, from one Haxe codebase.

## Tech Stack

- **Haxe 4.3+** — one codebase. Core is target-agnostic pure Haxe; v1 UI compiles to JS.
- **UI:** plain DOM (`js.html.*`), no framework. `UI = f(state)` — one render function
  over immutable state; events dispatch intents that append to the log.
- **Surfaces, day one:** responsive web app + **installable PWA on iOS** (manifest,
  service worker, offline-capable). Native SwiftUI shell over the same core is phase 3,
  not v1 — a PWA is the one honest way to be on iOS day one from a single codebase.
- **LLM:** Cerebras API (OpenAI-compatible `POST https://api.cerebras.ai/v1/chat/completions`).
  Key lives in `.env.local` / localStorage, never committed. Called client-side for the
  local demo; thin proxy is a later hardening step.
- **Persistence:** append-only event log in IndexedDB (JSONL export/import).

## Architecture (the load-bearing part)

Two immutable stores; everything else is derived.

1. **Content store** — courses are trees: `Course → Unit → Lesson → Item`.
   `Item` is an enum: `Flashcard | Cloze | MultipleChoice | FreeRecall | CodeExercise`
   (CodeExercise is phase 2). Every node is **content-addressed** (hash of canonical
   serialization): generated content is deduplicated, immutable, versioned, and
   linkable **across courses** — the connection graph and the AST-like structure from
   `IDEA.md`.

2. **Event log** — append-only, never mutated, never deleted (*infinite history*):
   `CourseGenerated{prompt, model, rootHash}`, `SessionStarted`, `ItemPresented`,
   `AnswerSubmitted{itemHash, response, grade}`, `SessionEnded`, …

3. **Derived state = pure folds over the log:** SRS due-queue (SM-2-lite), stats,
   streaks, activity heatmap, per-item mastery. Recomputable from scratch; trivially
   unit-testable in pure Haxe with zero UI.

4. **Generation contract:** the LLM must return strict JSON matching the course schema;
   Haxe parses and validates into the content tree. Validation failure is surfaced,
   never silently patched.

```
src/core/     — model, events, folds, srs, hashing, generation schema  (target-agnostic)
src/gen/      — Cerebras client + prompt templates + JSON validation
src/app/      — JS/DOM view layer, router, IndexedDB store, PWA glue
test/         — pure-Haxe unit tests (utest) for core/ and gen/ parsing
public/       — index.html, manifest, service worker, fonts
```

## Commands

```
Build:  haxe build.hxml            (→ public/app.js)
Test:   haxe test.hxml             (utest, interp target — fast, no browser)
Dev:    npx serve public           (or any static server)
```

## Code Style

DOP + immutability, per the global mandate. Data as enums/anonymous structures, logic
as pure functions in modules; no state hidden in class instances.

```haxe
enum Item {
  Flashcard(front:String, back:String);
  Cloze(text:String, gaps:Array<String>);
  MultipleChoice(prompt:String, options:Array<String>, correct:Int);
  FreeRecall(prompt:String, rubric:String);
}

// Derived, never stored: fold the log.
// The catalog is a parameter, not a lookup: the log records only what was *studied*,
// so an item never yet presented is invisible to it and could never be scheduled.
function due(log:Array<Entry>, catalog:Array<ItemRef>, now:Float):Array<ItemRef>
```

## Design — monochrome essentialism (anti-slop, structural)

The iA Writer sensibility, codified as hard rules — these live in Boundaries so every
session inherits them:

- **Type only.** One mono/duospace family (iA Writer–style stack: `"iA Writer Mono",
  ui-monospace, monospace`). Hierarchy via size/weight/space, never decoration.
- **Pure monochrome.** Near-black, near-white, ≤3 grays. Zero hues. Dark mode = inversion.
- **Feedback through typography:** correct = solid weight; incorrect = strikethrough /
  inverted span. No green/red, no toasts, no confetti.
- **Banned:** gradients, card shadows, border-radius soup, icons where a word works,
  emoji, decorative animation, hero sections.
- Measure ≤ ~65ch, generous line-height, whitespace as the only container.
- Touch targets ≥ 44px; keyboard-first on desktop (space to reveal, 1–3 to grade
  again/good/easy — three grades, per the SM-2-lite decision in the change design).

## Testing Strategy

- **utest on the `interp` target** — core is pure, so folds, SRS scheduling, hashing,
  and LLM-JSON validation are cheap unit tests (the whole point of this architecture).
- Red/green for bug fixes. No browser/E2E verification unless explicitly requested
  (per global mandate); recorded fixture JSON stands in for live Cerebras calls in tests.
- Coverage focus: event folds, SRS interval math, schema validation edge cases
  (malformed LLM output), content hashing stability.

## Boundaries

- **Always:** append events, never mutate/delete history · pure core, DOM only in
  `src/app/` · run `haxe test.hxml` before handoff · validate all LLM output against
  the schema · obey the monochrome design rules above.
- **Ask first:** new haxelib dependencies · schema/event shape changes after v1 events
  exist (migrations) · adding a server/proxy · starting phase 2/3 scope.
- **Never:** commit the Cerebras key · silently repair invalid LLM output · introduce
  color · destructive operations on the event log.

## Success Criteria (v1)

1. Type a topic → validated course tree renders (outline → lessons → items) via Cerebras.
2. Study session: flashcard, cloze, MCQ presented with immediate typographic feedback;
   every interaction appended to the log.
3. SRS: items answered yesterday resurface in today's due queue per SM-2-lite.
4. Stats page: total reviews, streak, activity heatmap — computed by folding the log,
   and recomputation from raw JSONL export produces identical numbers.
5. Installs to an iOS home screen as a PWA and works offline for already-generated courses.
6. `haxe test.hxml` green; zero color values in the stylesheet.

## Phases

- **v1 (this spec):** generate → study (3 item types) → SRS → stats → PWA.
- **Phase 2:** CodeExercise items with checked output (the freeCodeCamp editor moment),
  FreeRecall graded by LLM rubric, course-to-course linking UI.
- **Phase 3:** native SwiftUI shell over the Haxe core; sync between devices
  (event log merge — append-only makes this a set union + ordering).

## Open Questions

1. Cerebras model choice (e.g. `llama-3.3-70b` vs larger) — pick at implementation
   time by testing JSON-following quality.
2. FreeRecall grading in v1: self-graded (Anki-style "again/good/easy") — LLM grading
   deferred to phase 2. Objection welcome.
