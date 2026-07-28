package core;

import core.Canonical.Canon;
import core.Event;

/**
	JSONL codec for the event log — one canonical object per line, so an export is
	stable, diffable, and appendable without rewriting what came before.

	Two rules keep the log lossless. Lines this build cannot interpret survive as
	`Unknown` and are re-emitted verbatim, so a log written by a newer build round-trips
	through an older one intact. Lines that are not readable at all are surfaced as a
	typed `EventError` rather than skipped, because silently dropping history would be
	the one unrecoverable failure.
**/
class EventLog {
	static inline final VERSION = 1;

	public static function encode(entries:Array<Entry>):String {
		var b = new StringBuf();
		for (e in entries) {
			b.add(line(e));
			b.addChar("\n".code);
		}
		return b.toString();
	}

	/**
		One entry as the line that records it — which is also its identity. Two devices
		that witnessed the same fact write the same line, so a merge can recognize it
		without any id being minted, stored, or agreed on beforehand.
	**/
	public static function line(e:Entry):String {
		return switch (e.event) {
			case Unknown(raw): raw;
			default: Canonical.write(CObj(envelope(e).concat(payload(e.event))));
		};
	}

	/** The entries of `incoming` that `existing` does not already record, in their order. **/
	public static function fresh(existing:Array<Entry>, incoming:Array<Entry>):Array<Entry> {
		var seen = new Map<String, Bool>();
		for (e in existing)
			seen.set(line(e), true);
		var out = [];
		for (e in incoming) {
			var id = line(e);
			if (seen.exists(id))
				continue;
			seen.set(id, true);
			out.push(e);
		}
		return out;
	}

	/**
		Two logs read as one, in the order things happened.

		Append-only makes this a set union: neither side can contradict the other, only
		hold something the other has not heard, so merging cannot lose history and merging
		twice changes nothing. That is the whole of syncing — there is no conflict to
		resolve because there is no state to overwrite.
	**/
	public static function merge(a:Array<Entry>, b:Array<Entry>):Array<Entry> {
		var out = fresh([], a);
		var added = fresh(out, b);
		for (e in added)
			out.push(e);
		haxe.ds.ArraySort.sort(out, (x, y) -> x.at < y.at ? -1 : (x.at > y.at ? 1 : 0));
		return out;
	}

	public static function decode(jsonl:String):Array<Entry> {
		var out = [];
		var lines = jsonl.split("\n");
		for (i in 0...lines.length) {
			var raw = StringTools.trim(lines[i]);
			if (raw == "")
				continue;
			out.push(entry(raw, i + 1));
		}
		return out;
	}

	static function envelope(e:Entry):Array<Canonical.Field> {
		return [{k: "v", v: CInt(VERSION)}, {k: "at", v: CNum(e.at)}];
	}

	static function payload(e:Event):Array<Canonical.Field> {
		return switch (e) {
			case CourseGenerated(prompt, model, rootHash): [
					{k: "type", v: CStr("courseGenerated")},
					{k: "prompt", v: CStr(prompt)},
					{k: "model", v: CStr(model)},
					{k: "rootHash", v: CStr(rootHash)}
				];
			case SessionStarted(session): [{k: "type", v: CStr("sessionStarted")}, {k: "session", v: CStr(session)}];
			case ItemPresented(session, itemHash): [
					{k: "type", v: CStr("itemPresented")},
					{k: "session", v: CStr(session)},
					{k: "itemHash", v: CStr(itemHash)}
				];
			case AnswerSubmitted(session, itemHash, response, grade): [
					{k: "type", v: CStr("answerSubmitted")},
					{k: "session", v: CStr(session)},
					{k: "itemHash", v: CStr(itemHash)},
					{k: "response", v: CStr(response)},
					{k: "grade", v: CStr(gradeName(grade))}
				];
			case SessionEnded(session): [{k: "type", v: CStr("sessionEnded")}, {k: "session", v: CStr(session)}];
			case Unknown(_): throw "unreachable: Unknown is re-emitted verbatim";
		}
	}

	static function entry(raw:String, line:Int):Entry {
		var o:Dynamic = try haxe.Json.parse(raw) catch (_:Dynamic) throw NotJson(line, raw);
		if (!Std.isOfType(Reflect.field(o, "type"), String))
			throw MissingField(line, "type");
		var at = switch (Reflect.field(o, "at")) {
			case null: 0.0;
			case v: Std.isOfType(v, Float) || Std.isOfType(v, Int) ? (v : Float) : 0.0;
		}
		var readable = Reflect.field(o, "v") == VERSION;
		return {at: at, event: readable ? event(o, raw, line) : Unknown(raw)};
	}

	static function event(o:Dynamic, raw:String, line:Int):Event {
		return switch ((Reflect.field(o, "type") : String)) {
			case "courseGenerated": CourseGenerated(str(o, "prompt", line), str(o, "model", line), str(o, "rootHash", line));
			case "sessionStarted": SessionStarted(str(o, "session", line));
			case "itemPresented": ItemPresented(str(o, "session", line), str(o, "itemHash", line));
			case "answerSubmitted":
				switch (grade(str(o, "grade", line))) {
					case null: Unknown(raw);
					case g: AnswerSubmitted(str(o, "session", line), str(o, "itemHash", line), str(o, "response", line), g);
				}
			case "sessionEnded": SessionEnded(str(o, "session", line));
			default: Unknown(raw);
		}
	}

	static function str(o:Dynamic, field:String, line:Int):String {
		var v = Reflect.field(o, field);
		if (!Std.isOfType(v, String))
			throw MissingField(line, field);
		return v;
	}

	static function gradeName(g:Grade):String {
		return switch (g) {
			case Again: "again";
			case Good: "good";
			case Easy: "easy";
		}
	}

	/** `null` for a grade this build does not know, so the line is preserved rather than rejected. **/
	static function grade(s:String):Null<Grade> {
		return switch (s) {
			case "again": Again;
			case "good": Good;
			case "easy": Easy;
			default: null;
		}
	}
}
