package core;

/**
	Anki-style self-grading, keyed 1–3 during study. Three grades rather than SM-2's
	0–5: the extra rungs buy UI burden and no v1 payoff.
**/
enum Grade {
	Again;
	Good;
	Easy;
}

/**
	A fact in the past tense. Appended once, never edited, reordered, or deleted; a
	mistake is corrected by appending a further event.

	Events name items by content address, never by position in a tree, so history stays
	meaningful when the same item turns up in another course.
**/
enum Event {
	CourseGenerated(prompt:String, model:String, rootHash:String);
	SessionStarted(session:String);
	ItemPresented(session:String, itemHash:String);
	AnswerSubmitted(session:String, itemHash:String, response:String, grade:Grade);
	SessionEnded(session:String);

	/**
		A line this build cannot interpret — an unrecognized type, or a newer envelope
		version — carried verbatim so that decoding and re-encoding a log written by a
		future build loses nothing. Folds ignore it; export must not.
	**/
	Unknown(raw:String);
}

/** An event with the moment it happened (epoch milliseconds). **/
typedef Entry = {
	final at:Float;
	final event:Event;
};

/** A log that cannot be read at all, reported with the 1-based line at fault. **/
enum EventError {
	NotJson(line:Int, raw:String);
	MissingField(line:Int, field:String);
}
