package gen;

import gen.CourseSchema.SchemaError;

/**
	The two-stage generation prompts. These are code, not configuration: prompt wording is
	a first-class, diffable part of the product, and it has to move in lockstep with
	`CourseSchema`, which is the actual authority on what comes back.

	Two stages rather than one. Asking for a whole course in a single response makes the
	reply long, the JSON fragile, and any failure total; planning the outline first and
	then writing one lesson's items at a time keeps every response small and every
	failure local to the lesson that caused it.
**/
class Prompts {
	/** Written to match `CourseSchema.item` exactly — the kind names are the wire names. **/
	static final ITEM_SHAPES = '
- {"kind":"flashcard","front":<string>,"back":<string>}
- {"kind":"cloze","text":<string with _ marking each gap>,"gaps":[<string>,...]}
- {"kind":"mcq","prompt":<string>,"options":[<string>,...at least 2],"correct":<0-based index into options>}
- {"kind":"freeRecall","prompt":<string>,"rubric":<string describing what a good answer contains>}';

	static final RULES = '
Rules:
- Reply with a single JSON object and nothing else. No prose, no markdown fence.
- Every string must be non-empty.
- Never invent a field that is not listed. Extra fields are discarded.';

	public static function outlineSystem():String {
		return 'You plan courses. Given a topic, return the shape of a course: units, and the '
			+ 'titles of the lessons within them. Do not write lesson content yet.\n'
			+ 'Return exactly this shape:\n'
			+ '{"title":<string>,"topic":<string>,"units":[{"title":<string>,"lessons":[<string>,...]}]}\n'
			+ RULES;
	}

	public static function outlineUser(topic:String, units:Int, lessonsPerUnit:Int):String {
		return 'Topic: $topic\n\nPlan $units units of about $lessonsPerUnit lessons each. '
			+ 'Order them so each lesson only depends on earlier ones.';
	}

	public static function itemsSystem():String {
		return 'You write study items for one lesson of a course. Return exactly this shape:\n'
			+ '{"items":[<item>,...]}\n\n'
			+ 'Each item is one of:' + ITEM_SHAPES + '\n' + RULES + '\n'
			+ '- Every item must be answerable from the lesson topic alone, without seeing the others.';
	}

	public static function itemsUser(course:String, unit:String, lesson:String, count:Int):String {
		return 'Course: $course\nUnit: $unit\nLesson: $lesson\n\n'
			+ 'Write $count study items for this lesson, varying the kinds.';
	}

	/**
		Appended to a retry after validation failed. The model is told what it broke in
		the validator's own words — the alternative, patching the output ourselves, would
		seal unchecked content behind a permanent content address.
	**/
	public static function retry(errors:Array<SchemaError>):String {
		return 'Your previous reply was rejected:\n' + [for (e in errors) "- " + explain(e)].join("\n")
			+ '\n\nReturn the corrected JSON object. Do not apologise or explain.';
	}

	static function explain(e:SchemaError):String {
		return switch (e) {
			case NotJson: "the reply was not JSON";
			case Missing(path): '$path is missing';
			case WrongType(path, expected): '$path must be a $expected';
			case Blank(path): '$path was empty';
			case TooFew(path, min): '$path needs at least $min entries';
			case OutOfRange(path, value, max): '$path was $value, but the highest valid index is $max';
			case UnknownKind(path, kind): '$path used unknown kind "$kind"';
		}
	}
}
