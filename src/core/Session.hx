package core;

import core.Content;
import core.ContentHash;
import core.Event;

/** An item under its content address — what the view renders and what the log names. **/
typedef Card = {
	final hash:String;
	final item:Item;
};

/**
	A graded answer: the grade to append, the response to record, and — when the app
	graded it rather than the learner — the text the answer was measured against.

	`expected` is `null` for a right answer and for a self-graded one, because in both
	cases there is nothing to show beside what the learner did.
**/
typedef Marked = {
	final grade:Grade;
	final response:String;
	final expected:Null<String>;
};

/**
	What a study session is made of, decided without a DOM.

	The queue is the due fold over the course's own items, so studying is the same
	question the scheduler already answers — the session adds no scheduling of its own.

	Grading takes the item's fields rather than the item, because the view has already
	taken it apart to render it. A `Marked` can therefore never be built from a chosen
	option and a flashcard: the pairing is impossible to express.
**/
class Session {
	/**
		Every item in the course, in reading order, addressed. The same item written into
		two lessons is one card — it is one address, and the schedule follows the address.
	**/
	public static function cards(course:Course):Array<Card> {
		var seen = new Map<String, Bool>();
		var out = [];
		for (unit in course.units)
			for (lesson in unit.lessons)
				for (item in lesson.items) {
					var hash = ContentHash.ofItem(item);
					if (!seen.exists(hash)) {
						seen.set(hash, true);
						out.push({hash: hash, item: item});
					}
				}
		return out;
	}

	/** The course's cards in the order the scheduler wants them, dropping what is not due. **/
	public static function queue(log:Array<Entry>, course:Course, now:Float):Array<Card> {
		var byHash = new Map<String, Card>();
		var catalog = cards(course);
		for (card in catalog)
			byHash.set(card.hash, card);
		return [for (hash in Srs.due(log, [for (c in catalog) c.hash], now)) byHash.get(hash)];
	}

	/** Multiple choice: right when the chosen option is the one the item names. **/
	public static function chose(options:Array<String>, correct:Int, option:Int):Marked {
		var response = option >= 0 && option < options.length ? options[option] : "";
		return option == correct ? {grade: Good, response: response, expected: null} : {
			grade: Again,
			response: response,
			expected: correct >= 0 && correct < options.length ? options[correct] : ""
		};
	}

	/** Cloze: right when every gap matches its expected text, trimmed and case-insensitive. **/
	public static function filled(gaps:Array<String>, written:Array<String>):Marked {
		var right = true;
		for (i in 0...gaps.length)
			if (!matches(gaps[i], i < written.length ? written[i] : ""))
				right = false;
		var response = written.join(" / ");
		return right ? {grade: Good, response: response, expected: null} : {
			grade: Again,
			response: response,
			expected: gaps.join(" / ")
		};
	}

	/** Flashcards and free recall: the learner's own verdict, with whatever they wrote. **/
	public static function judged(grade:Grade, response:String):Marked {
		return {grade: grade, response: response, expected: null};
	}

	/**
		The cloze text cut at each `_`, one more segment than there are gaps, so the view
		can set an input in every gap.

		Generation is asked for one marker per gap but is not held to it by the schema, so
		a miscount is repaired here rather than left to render as a broken sentence:
		surplus markers stay literal, missing ones leave their inputs after the text. The
		item is still answerable, and its meaning is untouched.
	**/
	public static function segments(text:String, gaps:Int):Array<String> {
		var parts = text.split("_");
		while (parts.length > gaps + 1)
			parts[parts.length - 2] += "_" + parts.pop();
		while (parts.length < gaps + 1)
			parts.push("");
		return parts;
	}

	/**
		A gap matches its expected text ignoring case and surrounding space — the learner
		is recalling a word, not transcribing one. The view marks each gap with this too,
		so what is shown and what was graded cannot disagree.
	**/
	public static function matches(expected:String, written:String):Bool {
		return fold(expected) == fold(written);
	}

	static function fold(s:String):String {
		return StringTools.trim(s).toLowerCase();
	}
}
