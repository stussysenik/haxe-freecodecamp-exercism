## 1. Walking skeleton

- [x] 1.1 Init git; scaffold `src/core|gen|app`, `test/`, `public/`, `build.hxml`, `test.hxml`; install utest; one trivial passing test; `haxe build.hxml` emits `public/app.js` rendering a placeholder — build, test, serve all proven
- [x] 1.2 Monochrome stylesheet with custom-property gray scale, mono type stack, dark-mode inversion; utest greps stylesheet to assert zero chromatic color values (red/green test)

## 2. Core model (pure Haxe, all TDD)

- [x] 2.1 Content model: `Course/Unit/Lesson/Item` enums, canonical JSON serialization, SHA-256 content addressing with Merkle child-hash inclusion; stability + dedup tests
- [x] 2.2 Event model: `Event` enum, versioned JSONL encode/decode, unknown-event preservation on decode; round-trip tests
- [x] 2.3 SRS fold: SM-2-lite `dueItems(log, now)` per spec scenarios (reset on again, growing intervals, determinism, new-item interleave)
- [x] 2.4 Stats fold: total reviews, streak, daily heatmap buckets; recomputation-equivalence test (fold(live log) == fold(exported JSONL))

## 3. Generation

- [x] 3.1 Course JSON schema + validator in `src/gen/`; failure surfacing (typed errors, no repair); tests from malformed-output fixtures
- [x] 3.2a Cerebras contract as pure data — request construction, reply reading, two-stage prompts, retry text built from validator errors. Transport deliberately excluded: `src/gen` is target-agnostic under the purity gate, so `src/app` performs the call (wired in 3.3)
- [ ] 3.2b Pick the default model by validator pass-rate on 3 test topics — **blocked**: needs a Cerebras key in `.env.local`, which does not exist in this working copy. `Cerebras.DEFAULT_MODEL` currently holds the design's starting point (`llama-3.3-70b`), unmeasured
- [x] 3.3 Wire: topic input view → generate → validated tree → content store → `CourseGenerated` event → outline view; visible error + retry path. Orchestration lives in `gen/Pipeline` (transport injected, so both stages and the retry rule are tested from scripted replies); `app/Http` is the only network code. The store is the `app.Store` seam with an in-memory implementation — IndexedDB behind that same shape is 4.1, so a generated course does not yet survive reload

## 4. App

- [x] 4.1 IndexedDB facade (`events` append-only, `content` by hash) + in-memory test adapter; hash router with 4 views; deep-link test. The `Store` seam is now asynchronous throughout, since IndexedDB cannot be otherwise, and both object stores hold *text* — courses as `CourseSchema.write`/`parse`, events as `EventLog` JSONL lines — so persistence and export share one codec and a record from a future build survives as `Unknown` rather than being dropped. `Router` is pure (`app/Route.hx`), so every rule about addresses is tested on `interp`; navigation is real anchors plus `onhashchange`, so a deep link and a click take the same path. Two of the four views are deliberately thin: study is a placeholder for 4.2, stats shows the folded numbers but not the heatmap or export/import (4.3). The Idb adapter itself is unverified against a real browser — `StoreTest` states the contract it must satisfy; walking it on device is 5.1
- [x] 4.2 Study session view: MCQ, cloze, flashcard flows with typographic feedback, session lifecycle events, keyboard operation (space/enter/1–4), ≥44px touch targets. What is asked and whether it was right are pure — `core/Session` enumerates a course's cards (deduplicated by address, so an item written into two lessons is one schedule), orders them through `Srs.due`, and grades from the item's *fields* rather than the item, which makes a chosen option on a flashcard impossible to express. `Marked` carries the expected text only when there is something to show beside the answer. Cloze markers are repaired at render (`segments`) rather than at validation: a generation with the wrong number of `_` still reads and is still answerable. The view's `Phase` carries the learner's answer, so feedback is a rendering of that answer and cannot disagree with what was graded — the same `Session.matches` marks a gap and decided it. Free recall is written before the rubric appears. All four item kinds are keyboard-complete; the queue is read once at `SessionStarted` so answers cannot reshuffle what is left. The DOM itself is unverified in a browser (with 4.1's Idb adapter, walked in 5.1)
- [ ] 4.3 Stats view (reviews, streak, heatmap as text/blocks) + JSONL export/import with append-only union merge; round-trip test
- [ ] 4.4 PWA: manifest, hand-written cache-first service worker with build-time precache list; offline behavior per spec (study works, generation states it needs network)

## 5. Verification & handoff

- [ ] 5.1 Full pass: `haxe test.hxml` green, success criteria in `SPEC.md` walked through, iOS home-screen install + offline study confirmed on device, README with commands
