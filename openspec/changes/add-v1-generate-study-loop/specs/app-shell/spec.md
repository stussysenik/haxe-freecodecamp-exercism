## ADDED Requirements

### Requirement: Single-page app with hash routing
The system SHALL be a single-page Haxe→JS application with views for: topic input /
course list, course outline, study session, and stats — navigable via hash routes and
the browser back button.

#### Scenario: Deep link
- **WHEN** the user opens a URL with a course-outline hash route
- **THEN** that course's outline renders directly

### Requirement: Monochrome design system
The UI SHALL use exactly one mono/duospace type family and a pure monochrome palette
(near-black, near-white, at most 3 grays), with hierarchy expressed through size,
weight, and space. Gradients, shadows, border radii beyond 0, icons where a word
works, emoji, and decorative animation are prohibited.

#### Scenario: Zero hues
- **WHEN** the shipped stylesheet is audited
- **THEN** it contains no chromatic color values (a grep-able check in CI/tests)

#### Scenario: Dark mode
- **WHEN** the OS reports `prefers-color-scheme: dark`
- **THEN** the palette inverts; no other visual change occurs

### Requirement: Installable offline PWA
The app SHALL ship a web manifest and service worker so it can be installed to an iOS
or Android home screen and, once installed, open offline with all locally stored
courses and history available; only generation requires connectivity.

#### Scenario: Offline study
- **WHEN** the installed app launches with no network
- **THEN** existing courses can be studied, events are appended locally, and stats
  update; the generation view states plainly that it needs a connection

### Requirement: Responsive single layout
One layout SHALL serve phone and desktop: a single centered column with a measure of
at most ~65ch, no breakpoint-specific components.

#### Scenario: Narrow viewport
- **WHEN** the viewport is 320px wide
- **THEN** all views remain usable with no horizontal scrolling and touch targets ≥44px
