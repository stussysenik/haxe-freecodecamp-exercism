## ADDED Requirements

### Requirement: Item presentation and grading
The system SHALL present study items one at a time and grade each response
immediately: `MultipleChoice` and `Cloze` are auto-graded by comparison;
`Flashcard` is self-graded on an again/good/easy scale after reveal.

#### Scenario: Correct multiple-choice answer
- **WHEN** the user selects the correct option
- **THEN** the choice is confirmed typographically (solid weight), an
  `AnswerSubmitted` event with the grade is appended, and the next item is offered

#### Scenario: Incorrect cloze answer
- **WHEN** the user's cloze input does not match the expected gap text (trimmed,
  case-insensitive)
- **THEN** the user's answer is shown struck through with the expected text beside it,
  and an `AnswerSubmitted` event with a failing grade is appended

#### Scenario: Flashcard self-grade
- **WHEN** the user reveals a flashcard back and picks again/good/easy
- **THEN** an `AnswerSubmitted` event carrying that self-grade is appended

### Requirement: Session lifecycle events
Every study session SHALL be bracketed by `SessionStarted` and `SessionEnded` events,
and every presented item SHALL append an `ItemPresented` event before any answer.

#### Scenario: Abandoned session
- **WHEN** the user leaves mid-session and later returns
- **THEN** all events up to departure are already persisted; no interaction is lost

### Requirement: Typographic feedback only
Feedback SHALL be expressed exclusively through typography (weight, strikethrough,
inversion) — never through color, icons, toasts, or animation.

#### Scenario: Stylesheet audit
- **WHEN** the built stylesheet is scanned for color values
- **THEN** only the monochrome scale (near-black, near-white, ≤3 grays) is present

### Requirement: Keyboard and touch operation
Sessions MUST be fully operable by keyboard on desktop (reveal, grade, select
options 1–4) and by touch targets of at least 44px on mobile.

#### Scenario: Keyboard-only session
- **WHEN** the user completes a session using only the keyboard
- **THEN** every item type can be answered and graded without pointer input
