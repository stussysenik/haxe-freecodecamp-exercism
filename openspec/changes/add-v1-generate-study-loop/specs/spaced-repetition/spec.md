## ADDED Requirements

### Requirement: Due queue as a fold
The system SHALL compute each item's review state (interval, ease, due date) with an
SM-2-lite algorithm as a pure fold over the event log, storing no scheduling state
outside the log.

#### Scenario: Recomputation equivalence
- **WHEN** the due queue is computed from live state and again from a raw JSONL export
  of the same log
- **THEN** both computations yield identical due items in identical order

#### Scenario: Failed item resurfaces sooner
- **WHEN** an item is graded "again" (fail) today
- **THEN** its interval resets to the minimum and it appears in the next session's queue

#### Scenario: Successful item spaces out
- **WHEN** an item is graded "good" on consecutive reviews
- **THEN** each successive interval is strictly longer than the previous one

### Requirement: New items enter the queue
Items from a newly generated course SHALL enter the due queue as new (due
immediately) without any review history.

#### Scenario: Fresh course
- **WHEN** a course is generated and a study session starts
- **THEN** its items are offered as due, interleaving new items with any older reviews
  that are due

### Requirement: Deterministic scheduling
Given the same event log and the same "now" instant, scheduling MUST be
deterministic — no randomness, no wall-clock reads inside the fold.

#### Scenario: Same inputs, same queue
- **WHEN** `dueItems(log, now)` is called twice with identical arguments
- **THEN** the results are identical
