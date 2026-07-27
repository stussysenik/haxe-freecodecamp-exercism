## ADDED Requirements

### Requirement: Topic to course tree
The system SHALL accept a free-text topic (optionally with pasted source material) and
request a course from the Cerebras chat-completions API, producing an immutable course
tree of the shape `Course → Unit → Lesson → Item` where `Item` is one of
`Flashcard`, `Cloze`, or `MultipleChoice` (v1 item set).

#### Scenario: Successful generation
- **WHEN** the user submits a topic and the LLM returns JSON conforming to the course schema
- **THEN** the system parses it into a validated course tree, stores it, appends a
  `CourseGenerated` event referencing the tree's root hash, and renders the outline

### Requirement: Strict schema validation
The system MUST validate LLM output against the course JSON schema in Haxe code and
MUST NOT silently repair invalid output.

#### Scenario: Malformed LLM output
- **WHEN** the LLM response is not valid JSON or violates the schema (missing fields,
  wrong types, out-of-range correct-answer index)
- **THEN** the system surfaces a visible validation error naming the failure and offers
  retry; no partial course is stored and no event is appended

### Requirement: Content addressing
Every node in a course tree SHALL be addressed by a hash of its canonical
serialization, so identical content is deduplicated and items are referenceable
across courses.

#### Scenario: Stable hashing
- **WHEN** the same item content is serialized twice (across sessions or courses)
- **THEN** both serializations produce the identical hash

### Requirement: API key handling
The Cerebras API key SHALL be supplied via local configuration at runtime and MUST
never be written to the repository or embedded in built artifacts.

#### Scenario: Missing key
- **WHEN** no API key is configured and the user attempts generation
- **THEN** the system shows a plain-text prompt to enter a key, which is stored locally
  (localStorage) only
