## Context

Greenfield. `SPEC.md` at repo root is the product spec (objective, aesthetic, phases);
this design covers the v1 change only. Constraints from the project mandate: DOP +
immutability, pure Haxe core, UI = f(state), append-only history, monochrome
typography-only design, unit tests as the verification channel, ≤200k tokens per
session (so tasks must be small and independently landable).

## Goals / Non-Goals

**Goals:**
- One Haxe codebase producing a responsive web app installable as an iOS PWA.
- The event log + content-addressed course trees as the load-bearing architecture.
- Cerebras generation behind a strict JSON contract.
- Every derived feature (SRS, stats) provably a pure fold (recomputation tests).

**Non-Goals:**
- Code exercises, LLM-graded free recall, course-linking UI (phase 2).
- Native SwiftUI shell, multi-device sync (phase 3).
- Server/proxy, accounts, telemetry. Single user, local-first.

## Decisions

1. **Plain DOM over a framework (coconut.ui, React externs).** The UI is a single
   render function over immutable state with event delegation. A framework adds a
   dependency surface and fights the essentialist aesthetic; the view layer is small
   enough that `render(state)` replacing a root node (or per-view patching) suffices.
   Alternative considered: coconut.ui — rejected as an unnecessary reactive layer for
   four views.

2. **Events as a Haxe enum, serialized to versioned JSON lines.** Exhaustive
   pattern matching gives compile-time totality for folds; each line carries
   `{v, t (ISO-8601), e (constructor), data}`. Unknown versions/constructors are
   preserved on import, skipped by folds — forward compatibility without migration.

3. **Content addressing via SHA-256 of canonical JSON** (sorted keys, no whitespace),
   implemented in pure Haxe (haxe.crypto.Sha256) so hashing is identical on every
   target. Node hash includes child hashes (Merkle-style), so a course root hash
   fingerprints the whole tree.

4. **SM-2-lite:** three grades (again/good/easy) mapping to Anki-familiar behavior:
   again → interval 0 (relearn), good → interval × ease, easy → interval × ease ×
   bonus; ease floor 1.3. First reviews: 1d/4d. Auto-graded items map
   correct→good, incorrect→again. Rationale: full SM-2's 0–5 grades add UI burden
   with no v1 payoff; the fold signature `dueItems(log, now)` keeps it swappable.

5. **Cerebras contract via prompt + response_format json_object + Haxe validator.**
   The prompt embeds the JSON schema and few-shot examples; the validator is the
   authority (never trust the model). Two-stage generation — outline first, then
   items per lesson — keeps responses small and failures local. Model choice is a
   runtime config default (start with `llama-3.3-70b`), not a compile-time constant.
   Prompt templates live in `src/gen/prompts/` as code — prompt engineering is a
   first-class, diffable part of the product.

6. **Persistence: IndexedDB with two object stores** (`events` append-only,
   autoincrement key; `content` keyed by hash), wrapped in a small async facade in
   `src/app/`. In-memory adapter of the same facade for tests. localStorage only for
   the API key and model config.

7. **PWA: hand-written service worker, cache-first for the app shell**, no network
   caching of API calls. Precache manifest generated at build time. No workbox —
   one more dependency than the ~60 lines it replaces.

8. **CSS: a single hand-written stylesheet with custom properties** for the
   monochrome scale; a utest test greps the stylesheet for chromatic values
   (hex/rgb/hsl with hue) so the zero-color rule is enforced by CI, not discipline.

## Risks / Trade-offs

- [LLM emits invalid JSON at scale] → two-stage generation shrinks blast radius;
  visible error + retry; fixture-based validator tests cover observed failure modes.
- [iOS PWA storage eviction (ITP) can wipe IndexedDB] → prominent JSONL export from
  day one (it's a spec requirement); phase-3 native shell is the durable fix.
- [Client-side API key is user-visible] → acceptable for single-user local demo;
  boundary requires asking before adding a proxy.
- [Plain-DOM rerendering may flicker on large courses] → per-view render roots;
  measure before optimizing (mandate: no speculative optimization).
- [Haxe→JS toolchain unfamiliarity] → task 1 is a walking skeleton proving
  build/test/serve before any feature work.

## Migration Plan

Greenfield — no migration. Rollback = git revert; the event log's append-only
JSONL format is the compatibility contract for all future changes.

## Open Questions

- Cerebras model default (`llama-3.3-70b` vs `qwen-3-*`): decide empirically in the
  generation task by validator pass-rate on 3 test topics.
- Duospace font licensing (iA Writer Duo/Mono are SIL OFL): confirm and vendor into
  `public/fonts/`, else fall back to `ui-monospace`.
