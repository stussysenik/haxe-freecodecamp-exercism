package core;

import core.Content;
import core.Event;

/** What an export carries: the log, and the courses its events point at. **/
typedef Cargo = {
	final courses:Array<Course>;
	final entries:Array<Entry>;
};

/**
	A device's whole learning as one JSONL file.

	The log on its own would back up what was studied but not what was studied *from*:
	events name items by content address, so a log without its courses can recompute the
	numbers and nothing else — no card could be shown again. Both go in one stream, one
	object per line. Event lines are exactly what `EventLog` writes, so an export is still
	a log to anything that reads logs; course lines are wrapped and marked `kind`, which
	is the one field an event line never has.

	The course codec is passed in rather than imported. `CourseSchema` sits above this
	layer, and reading an export must go through the same validator as reading a
	generation — a course that would not have been accepted from a model is not accepted
	from a file either, and it is the schema, not this, that says why.
**/
class Bundle {
	static inline final VERSION = 1;

	public static function write(courses:Array<Course>, entries:Array<Entry>, writeCourse:(Course) -> String):String {
		var b = new StringBuf();
		for (course in courses) {
			b.add('{"course":${writeCourse(course)},"kind":"course","v":$VERSION}');
			b.addChar("\n".code);
		}
		b.add(EventLog.encode(entries));
		return b.toString();
	}

	/**
		Course lines are lifted out and the log is decoded from what is left. Their places
		are kept blank rather than closed up, so a fault the log codec reports names the
		line of the file the reader is looking at.
	**/
	public static function read(text:String, parseCourse:(String) -> Course):Cargo {
		var courses = [];
		var lines = text.split("\n");
		for (i in 0...lines.length) {
			var course = courseOn(StringTools.trim(lines[i]), parseCourse);
			if (course != null) {
				courses.push(course);
				lines[i] = "";
			}
		}
		return {courses: courses, entries: EventLog.decode(lines.join("\n"))};
	}

	/** `null` for anything that is not a course line, which leaves it to the log codec. **/
	static function courseOn(line:String, parseCourse:(String) -> Course):Null<Course> {
		if (line == "")
			return null;
		var o:Dynamic = try haxe.Json.parse(line) catch (_:Dynamic) return null;
		if (Reflect.field(o, "kind") != "course")
			return null;
		return parseCourse(haxe.Json.stringify(Reflect.field(o, "course")));
	}
}
