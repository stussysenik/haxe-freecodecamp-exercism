# Project Contract — Generative Learning App (unnamed, intentionally)

Shared by every agent. `CODEX.md` and `GEMINI.md` are symlinks to this file — one
contract, no per-agent drift. Repo-specific only; the global mandate is not restated here.

## 0. Grounding — read this before answering anything

**This repo is exactly one application:** a single-user, local-first Haxe app that turns
any typed topic or pasted source into a generated, validated, interactive course
(outline → units → lessons → items), which you then study with immediate typographic
feedback and spaced repetition — where the **append-only event log is the representation
of your understanding**. Ships as a responsive web app and an installable iOS PWA from
one codebase.

**Foreign-context rule — non-negotiable.** Transcripts, files, logs, diffs, memories, or
descriptions of *other* projects may appear in your context: pasted by the user, recalled
from memory, or carried over from another session. Such material is **foreign context**.

- Foreign context is **evidence about a different repo**, never a description of this one.
- It **never** redefines this project's domain, stack, architecture, or scope.
- It is never the subject of your answer unless the user explicitly asks about *that*
  other project by name.
- Another repo's *technique* may be proposed here — but only after being restated in this
  project's vocabulary (see `CONTEXT.md`) and checked against `SPEC.md`.

**Before answering any question about what this app is, does, or should become — or
before any edit — read `SPEC.md`.** It is the source of truth; `IDEA.md` is the seed;
`CONTEXT.md` is the vocabulary. Never infer the project from conversation context alone.
If in-context material and `SPEC.md` disagree, `SPEC.md` wins and you say so.

Symptom that this rule was broken: an answer that names a domain, framework, or file that
does not appear in `SPEC.md` (Flutter, Drift, Riverpod, an app-store pipeline, any
non-learning domain). If you catch that, stop and re-read `SPEC.md`.

## 1. Invariants (from `SPEC.md`, non-negotiable)

- **Event log is append-only.** Never mutate or delete history. Stats, SRS, streaks, and
  mastery are **pure folds** over the log — derived, never stored.
- **Content is immutable and content-addressed.** Courses are trees; every node is hashed
  over its canonical serialization, deduplicated, and linkable across courses.
- **Core stays pure Haxe.** `src/core/` and `src/gen/` are target-agnostic — no `js.*`
  imports. DOM, IndexedDB, and PWA glue live only in `src/app/`.
- **LLM output is validated against the course schema.** Surface failures as typed errors;
  never silently repair. The Cerebras key is never committed.
- **Monochrome essentialism** (iA Writer): one mono family, ≤3 grays, zero hues, dark mode
  is inversion. Feedback via weight / strikethrough / inversion — never color. Banned:
  gradients, shadows, icons where a word works, emoji, decorative animation.
- **Cheap verification.** `haxe test.hxml` (utest, `interp` target). No browser or E2E
  unless the user explicitly asks.

## 2. Workflow

Drive non-trivial work through OpenSpec. The active change is
`openspec/changes/add-v1-generate-study-loop/`.

```
propose → apply (tick tasks.md as shipped) → ./verify.sh → archive
```

- **Spec first.** When a decision changes, update `SPEC.md` (and the affected capability
  spec) *before* implementing. A ticked task must match shipped code.
- **TDD for core.** Folds, SRS math, hashing, and schema validation are pure — write the
  failing test first, then the smallest fix. Red/green for every bug.
- **Vocabulary.** Use the terms in `CONTEXT.md` exactly. If a needed term is missing, add
  it there rather than coining a synonym in code or docs.

## 3. Gates

`./verify.sh` is the gate. It must exit 0 before any handoff or completion claim.

| Gate | Checks |
|---|---|
| shared-source | `CODEX.md` and `GEMINI.md` are symlinks to `CLAUDE.md` |
| openspec | active changes validate `--strict` |
| purity | no `js.*` / `Browser` imports under `src/core/` or `src/gen/` |
| tests | `haxe test.hxml` green (skipped until the skeleton exists) |
| monochrome | zero chromatic color values in `public/` stylesheets |
| secrets | no Cerebras key committed; `.env.local` untracked |

Commands: `haxe build.hxml` → `public/app.js` · `haxe test.hxml` · `npx serve public`.

**Distribution is the PWA.** No app-store pipeline exists or should be built — iOS is the
installed home-screen PWA. A native SwiftUI shell is phase 3, explicitly out of v1 scope.

## 4. Ask first

New haxelib dependencies · event or schema shape changes once v1 events exist · adding a
server or proxy · starting phase 2/3 scope.

## 5. Never

Commit the Cerebras key · silently repair invalid LLM output · introduce a color value ·
mutate or delete event-log history · store derived state.
