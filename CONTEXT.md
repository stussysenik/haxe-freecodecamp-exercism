# Domain Vocabulary

The ubiquitous language for this app. Use these terms exactly — in code, specs, commits,
and conversation. Missing a term? Add it here rather than coining a synonym.

This is a glossary, not an implementation spec: it decides no file paths, no signatures,
no UI. `SPEC.md` decides those.

## Event

An immutable record that something happened: `CourseGenerated`, `SessionStarted`,
`ItemPresented`, `AnswerSubmitted`, `SessionEnded`.

An event is a fact in the past tense. It is appended once and never edited, reordered, or
deleted. A mistake is corrected by appending a further event, never by rewriting one.

## Event Log

The complete append-only sequence of events — the **infinite history**.

The log is the single source of truth for everything the user has done. It is the app's
only durable original; exporting it as JSONL and reimporting must reproduce identical
derived numbers. If the log survives, nothing is lost.

## Fold

A pure function from the event log to a derived value: the due queue, total reviews, the
streak, the activity heatmap, per-item mastery.

Folds are recomputable from scratch and are **never persisted**. A fold is deterministic:
same log plus same clock reading yields the same result. Because folds are pure Haxe with
no UI, they are the cheapest and most important thing to unit-test.

## Derived State

Anything produced by a fold. Derived state is disposable by definition — it can always be
rebuilt from the log. Storing derived state creates a second truth that will eventually
disagree with the first; that is why the spec forbids it.

## Content Tree

An immutable course: `Course → Unit → Lesson → Item`.

Content is generated, validated, and then frozen. It is separate from history: the tree
says what *can* be studied, the log says what *was* studied.

## Item

A single studyable unit: `Flashcard`, `Cloze`, `MultipleChoice`, `FreeRecall`, or
`CodeExercise` (phase 2). Items are leaves of the content tree and the things events
refer to.

## Content Address (Item Hash)

The hash of a node's canonical serialization, used as its identity.

Two identical items generated for different courses are **the same item** and share one
hash — so mastery accrues across courses and the knowledge graph accretes instead of
siloing per course. Identity is structural, never a generated id or a position in a tree.

## Due Queue

The fold that answers "what should I study right now" — SM-2-lite scheduling computed
from the `AnswerSubmitted` grades in the log. Derived, never stored.

## Library

The fold that answers "what courses are on this device" — the distinct `CourseGenerated`
events, newest first. Derived, never stored.

There is no list of courses kept beside the log. Content is keyed by its address, so the
only record that a course was ever *asked for* is the event; the same tree generated twice
is one library entry, dated by the later request.

## Generation Contract

The requirement that LLM output be strict JSON matching the course schema, parsed and
validated into a content tree before it may be stored.

Validation failure is **surfaced** to the user as a typed error with a retry path. Silent
repair, coercion, or best-effort patching of malformed output is forbidden — it would put
unvalidated content behind a permanent hash.

## Session

A bounded stretch of studying, bracketed by `SessionStarted` and `SessionEnded`, holding
the `ItemPresented` / `AnswerSubmitted` pairs between them. A session is a projection over
a slice of the log, not a stored object.

## Foreign Context

Any material in an agent's context that describes a *different* project — a pasted
transcript, another repo's file, a carried-over memory.

Foreign context is evidence about somewhere else. It never redefines this project's
domain, stack, or scope. A technique from it may be proposed here only after being
restated in the vocabulary above and checked against `SPEC.md`. See `CLAUDE.md` §0.
