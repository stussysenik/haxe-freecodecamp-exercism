## ADDED Requirements

### Requirement: Append-only event log
All user interactions and system milestones SHALL be recorded as immutable events in
an append-only log. The system MUST NOT provide any code path that mutates or deletes
an existing event.

#### Scenario: Every interaction counts
- **WHEN** any study answer, session boundary, or course generation occurs
- **THEN** exactly one corresponding event is appended with a timestamp and, where
  applicable, the content hash it refers to

### Requirement: Durable persistence
The event log and content store SHALL persist locally in IndexedDB and survive
reload, offline use, and PWA reinstall-from-cache.

#### Scenario: Reload
- **WHEN** the app is closed and reopened
- **THEN** all prior events and courses are present unchanged

### Requirement: Export and import
The system SHALL export the full event log as JSONL (plus referenced content) and
import such an export, merging by event identity (append-only union).

#### Scenario: Round trip
- **WHEN** a log is exported and imported into a fresh instance
- **THEN** all derived views (stats, due queue, mastery) are identical to the original

### Requirement: Derived stats
The system SHALL display total reviews, current streak (consecutive days with ≥1
review), and a daily activity heatmap — all computed by folding the log at render time.

#### Scenario: Streak accounting
- **WHEN** the user reviews on N consecutive days and misses the next
- **THEN** the streak shows N during the run and resets to 0 after the missed day
  (recomputed, not stored)
