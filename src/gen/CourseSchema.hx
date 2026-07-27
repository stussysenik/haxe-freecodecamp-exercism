package gen;

import core.Canonical;
import core.Canonical.Canon;
import core.Content;

/** Why a model's output is not a course. `path` is a dotted/indexed location in the JSON. **/
enum SchemaError {
	NotJson;
	Missing(path:String);
	WrongType(path:String, expected:String);
	Blank(path:String);
	TooFew(path:String, min:Int);
	OutOfRange(path:String, value:Int, max:Int);
	UnknownKind(path:String, kind:String);
}

/** Validation either yields the value or the reasons it could not. Never both, never partial. **/
enum Outcome<T> {
	Ok(value:T);
	Failed(errors:Array<SchemaError>);
}

/** Stage one of generation: the shape of a course, with lessons named but not yet written. **/
typedef Outline = {
	final title:String;
	final topic:String;
	final units:Array<OutlineUnit>;
};

typedef OutlineUnit = {
	final title:String;
	final lessons:Array<String>;
};

/**
	The authority on generated content. A model's JSON becomes a content tree only by
	passing through here intact — never by being coerced, defaulted, or trimmed to fit.

	Repair is forbidden rather than merely discouraged: content is addressed by the hash
	of what it contains, so anything patched on the way in would be sealed behind a
	permanent address and studied as though it had been checked.

	Every fault is collected rather than the first thrown, because the retry path shows
	the user what the model got wrong, and one error at a time makes that useless.
	Unrecognized fields are ignored — tolerating extra keys is not repair.
**/
class CourseSchema {
	public static function parse(json:String):Outcome<Course> {
		return read(json, (data, errors) -> {
			title: str(data, "title", errors),
			topic: str(data, "topic", errors),
			units: [for (u in list(data, "units", 1, errors)) unit(u.value, u.path, errors)]
		});
	}

	/** Stage one: lessons arrive as titles only, so the model plans before it writes. **/
	public static function parseOutline(json:String):Outcome<Outline> {
		return read(json, (data, errors) -> {
			title: str(data, "title", errors),
			topic: str(data, "topic", errors),
			units: [
				for (u in list(data, "units", 1, errors))
					if (isObject(u.value)) {
						title: str(u.value, "title", errors, u.path),
						lessons: strings(u.value, "lessons", 1, errors, u.path)
					} else {
						errors.push(WrongType(u.path, "object"));
						{title: "", lessons: []};
					}
			]
		});
	}

	/**
		The inverse of `parse`, and the form a validated course is kept in on the device.

		Storing the tree as its own schema JSON rather than as target-native objects keeps
		one reader for both origins: what comes back from IndexedDB is validated by exactly
		the code that validated what came back from the model, so a corrupted or
		older-shaped record surfaces as a schema error instead of a half-built tree.

		Canonical, so the stored bytes depend on structure alone.
	**/
	public static function write(course:Course):String {
		return Canonical.write(CObj([
			{k: "title", v: CStr(course.title)},
			{k: "topic", v: CStr(course.topic)},
			{
				k: "units",
				v: CList([
					for (u in course.units)
						CObj([
							{k: "title", v: CStr(u.title)},
							{
								k: "lessons",
								v: CList([
									for (l in u.lessons)
										CObj([
											{k: "title", v: CStr(l.title)},
											{k: "items", v: CList([for (i in l.items) canonItem(i)])}
										])
								])
							}
						])
				])
			}
		]));
	}

	static function canonItem(i:Item):Canon {
		return switch (i) {
			case Flashcard(front, back):
				CObj([{k: "kind", v: CStr("flashcard")}, {k: "front", v: CStr(front)}, {k: "back", v: CStr(back)}]);
			case Cloze(text, gaps):
				CObj([
					{k: "kind", v: CStr("cloze")},
					{k: "text", v: CStr(text)},
					{k: "gaps", v: CList([for (g in gaps) CStr(g)])}
				]);
			case MultipleChoice(prompt, options, correct):
				CObj([
					{k: "kind", v: CStr("mcq")},
					{k: "prompt", v: CStr(prompt)},
					{k: "options", v: CList([for (o in options) CStr(o)])},
					{k: "correct", v: CInt(correct)}
				]);
			case FreeRecall(prompt, rubric):
				CObj([{k: "kind", v: CStr("freeRecall")}, {k: "prompt", v: CStr(prompt)}, {k: "rubric", v: CStr(rubric)}]);
		}
	}

	/** Stage two: the items for a single lesson, written against that lesson's title. **/
	public static function parseItems(json:String):Outcome<Array<Item>> {
		return read(json, (data, errors) -> [for (i in list(data, "items", 1, errors)) item(i.value, i.path, errors)]);
	}

	static function read<T>(json:String, build:(data:Dynamic, errors:Array<SchemaError>) -> T):Outcome<T> {
		var data:Dynamic = try haxe.Json.parse(json) catch (_:Dynamic) return Failed([NotJson]);
		if (!isObject(data))
			return Failed([WrongType("", "object")]);
		var errors = [];
		var value = build(data, errors);
		return errors.length > 0 ? Failed(errors) : Ok(value);
	}

	static function unit(data:Dynamic, path:String, errors:Array<SchemaError>):Unit {
		if (!isObject(data)) {
			errors.push(WrongType(path, "object"));
			return {title: "", lessons: []};
		}
		return {
			title: str(data, "title", errors, path),
			lessons: [for (l in list(data, "lessons", 1, errors, path)) lesson(l.value, l.path, errors)]
		};
	}

	static function lesson(data:Dynamic, path:String, errors:Array<SchemaError>):Lesson {
		if (!isObject(data)) {
			errors.push(WrongType(path, "object"));
			return {title: "", items: []};
		}
		return {
			title: str(data, "title", errors, path),
			items: [for (i in list(data, "items", 1, errors, path)) item(i.value, i.path, errors)]
		};
	}

	static function item(data:Dynamic, path:String, errors:Array<SchemaError>):Item {
		if (!isObject(data)) {
			errors.push(WrongType(path, "object"));
			return Flashcard("", "");
		}
		return switch (Reflect.field(data, "kind")) {
			case null:
				errors.push(Missing(path + ".kind"));
				Flashcard("", "");
			case k if (!Std.isOfType(k, String)):
				errors.push(WrongType(path + ".kind", "string"));
				Flashcard("", "");
			case "flashcard":
				Flashcard(str(data, "front", errors, path), str(data, "back", errors, path));
			case "cloze":
				Cloze(str(data, "text", errors, path), strings(data, "gaps", 1, errors, path));
			case "mcq":
				var options = strings(data, "options", 2, errors, path);
				MultipleChoice(str(data, "prompt", errors, path), options, index(data, "correct", options.length, errors, path));
			case "freeRecall":
				FreeRecall(str(data, "prompt", errors, path), str(data, "rubric", errors, path));
			case k:
				errors.push(UnknownKind(path, k));
				Flashcard("", "");
		}
	}

	static function str(data:Dynamic, field:String, errors:Array<SchemaError>, ?parent:String):String {
		var path = join(parent, field);
		var v = Reflect.field(data, field);
		if (v == null)
			errors.push(Missing(path));
		else if (!Std.isOfType(v, String))
			errors.push(WrongType(path, "string"));
		else if (StringTools.trim(v) == "")
			errors.push(Blank(path));
		else
			return v;
		return "";
	}

	static function list(data:Dynamic, field:String, min:Int, errors:Array<SchemaError>, ?parent:String):Array<Element> {
		var path = join(parent, field);
		var v = Reflect.field(data, field);
		if (v == null) {
			errors.push(Missing(path));
			return [];
		}
		if (!Std.isOfType(v, Array)) {
			errors.push(WrongType(path, "array"));
			return [];
		}
		var a:Array<Dynamic> = v;
		if (a.length < min) {
			errors.push(TooFew(path, min));
			return [];
		}
		return [for (i in 0...a.length) {value: a[i], path: path + "[" + i + "]"}];
	}

	static function strings(data:Dynamic, field:String, min:Int, errors:Array<SchemaError>, ?parent:String):Array<String> {
		var out = [];
		for (e in list(data, field, min, errors, parent))
			if (Std.isOfType(e.value, String))
				out.push((e.value : String));
			else
				errors.push(WrongType(e.path, "string"));
		return out;
	}

	static function index(data:Dynamic, field:String, count:Int, errors:Array<SchemaError>, ?parent:String):Int {
		var path = join(parent, field);
		var v = Reflect.field(data, field);
		if (v == null)
			errors.push(Missing(path));
		else if (!Std.isOfType(v, Int))
			errors.push(WrongType(path, "integer"));
		else if (count <= 0)
			return 0; // The options themselves already faulted; indexing them is not a second fault.
		else if ((v : Int) < 0 || (v : Int) >= count)
			errors.push(OutOfRange(path, v, count - 1));
		else
			return v;
		return 0;
	}

	static function join(parent:Null<String>, field:String):String {
		return parent == null || parent == "" ? field : parent + "." + field;
	}

	static function isObject(v:Dynamic):Bool {
		return v != null && Reflect.isObject(v) && !Std.isOfType(v, Array) && !Std.isOfType(v, String);
	}
}

private typedef Element = {
	final value:Dynamic;
	final path:String;
};
