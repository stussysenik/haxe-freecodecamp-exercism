package app;

import app.Store.Memory;
import core.Content;
import core.ContentHash;
import core.Event;
import core.EventLog;
import gen.CourseSchema;
import js.Browser;
import js.html.idb.Database;
import js.html.idb.ObjectStore;
import js.html.idb.TransactionMode;

/**
	The `Store` seam over IndexedDB — the only reason anything survives closing the tab.

	Both stores hold text, not objects. Content is written as its own schema JSON and
	read back through `CourseSchema.parse`; events are written as the JSONL lines of
	`EventLog` and read back through its decoder. So persistence and export share one
	codec, and a record written by a future build is read by the same rules that let a
	future *export* round-trip — an unrecognized event survives as `Unknown` rather than
	being dropped by the database layer. Structured-cloning the enums would have been
	shorter and would have tied the on-disk shape to one compiler's internals.

	Failures are said out loud. A device can refuse a database (private browsing, denied
	quota) or refuse a write (quota exhausted mid-session), and the one behavior this
	class must never have is looking like it is saving when it is not.
**/
class Idb implements Store {
	static inline final NAME = "study";
	static inline final VERSION = 1;
	static inline final CONTENT = "content";
	static inline final EVENTS = "events";

	/**
		Hands back a working store either way: the real one, or `Memory` with `trouble`
		already told why. The app starts on a device that will not persist — it just does
		not pretend otherwise.
	**/
	public static function open(trouble:(String) -> Void, done:(Store) -> Void):Void {
		var factory = Browser.window.indexedDB;
		if (factory == null) {
			trouble("This browser has no local database. Courses and history will be lost when you close the tab.");
			return done(new Memory());
		}
		// The version is a number, not an options object: `IDBFactory.open` coerces its
		// second argument to an unsigned long long and throws outright on anything else —
		// synchronously, before any handler below could report it.
		var request = try factory.open(NAME, VERSION) catch (_:Dynamic) null;
		if (request == null) {
			trouble("This device would not open a local database. Courses and history will be lost when you close the tab.");
			return done(new Memory());
		}
		request.onupgradeneeded = _ -> {
			var db:Database = request.result;
			if (!db.objectStoreNames.contains(CONTENT))
				db.createObjectStore(CONTENT, {keyPath: "hash"});
			// No key path: an event is named by nothing but its arrival, which is the
			// only structure an append-only log has.
			if (!db.objectStoreNames.contains(EVENTS))
				db.createObjectStore(EVENTS, {autoIncrement: true});
		};
		request.onsuccess = _ -> done(new Idb(request.result, trouble));
		request.onerror = _ -> {
			trouble("This device would not open a local database. Courses and history will be lost when you close the tab.");
			done(new Memory());
		};
	}

	final db:Database;
	final trouble:(String) -> Void;

	function new(db:Database, trouble:(String) -> Void) {
		this.db = db;
		this.trouble = trouble;
	}

	public function keep(course:Course, done:(hash:String) -> Void):Void {
		var hash = ContentHash.ofCourse(course);
		// `put`, not `add`: the same course kept twice writes the same bytes to the same
		// key, which is what content addressing means. Nothing is overwritten that differs.
		var request = shelf(CONTENT, READWRITE).put({hash: hash, json: CourseSchema.write(course)});
		request.onsuccess = _ -> done(hash);
		request.onerror = _ -> {
			trouble("That course could not be saved to this device — it is probably out of space.");
			done(hash);
		};
	}

	public function course(hash:String, done:(Null<Course>) -> Void):Void {
		var request = shelf(CONTENT, READONLY).get(hash);
		request.onsuccess = _ -> {
			var record = request.result;
			if (record == null)
				return done(null);
			switch (CourseSchema.parse(record.json)) {
				case Ok(course):
					done(course);
				case Failed(_):
					// Not repaired and not hidden: a stored course that no longer passes the
					// validator is reported as missing, because studying it would mean studying
					// something unchecked.
					trouble("A saved course could not be read back and has been left alone.");
					done(null);
			}
		};
		request.onerror = _ -> done(null);
	}

	public function append(at:Float, event:Event, done:() -> Void):Void {
		var request = shelf(EVENTS, READWRITE).add(StringTools.trim(EventLog.encode([{at: at, event: event}])));
		request.onsuccess = _ -> done();
		request.onerror = _ -> {
			trouble("That could not be recorded on this device — it is probably out of space.");
			done();
		};
	}

	public function log(done:(Array<Entry>) -> Void):Void {
		var request = shelf(EVENTS, READONLY).getAll();
		request.onsuccess = _ -> {
			var lines:Array<String> = request.result;
			try
				done(EventLog.decode(lines.join("\n")))
			catch (_:EventError) {
				// Nothing is rewritten in response — the log is only ever appended to, so the
				// unreadable line stays where it is and can be recovered by a later build.
				trouble("Part of your history could not be read. Nothing has been changed; this session starts empty.");
				done([]);
			}
		};
		request.onerror = _ -> {
			trouble("Your history could not be read from this device. Nothing has been changed.");
			done([]);
		};
	}

	inline function shelf(name:String, mode:TransactionMode):ObjectStore {
		return db.transaction(name, mode).objectStore(name);
	}
}
