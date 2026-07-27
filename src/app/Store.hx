package app;

import core.Content;
import core.ContentHash;
import core.Event;

/**
	Where validated courses and the events about them go.

	Two stores, not one, because they are different kinds of fact: content is immutable
	and keyed by what it contains, so keeping the same course twice is a no-op rather
	than a duplicate; the log is append-only and keyed by nothing, because order is its
	only structure.

	Every method hands its result to a callback rather than returning it. IndexedDB is
	asynchronous and cannot be made otherwise, so the seam is asynchronous everywhere —
	including in the in-memory adapter, which answers immediately but through the same
	shape. A synchronous seam would have made `Idb` a rewrite instead of a substitution.

	Reads never fail: a course that is not there is `null`, which is the honest answer
	whether the device has been wiped or the address was never real. Writes report
	trouble to the handler the store was built with — see `Idb.open`.
**/
interface Store {
	/** Keeps a course under its own content address and hands back that address. **/
	function keep(course:Course, done:(hash:String) -> Void):Void;

	function course(hash:String, done:(Null<Course>) -> Void):Void;

	function append(at:Float, event:Event, done:() -> Void):Void;

	function log(done:(Array<Entry>) -> Void):Void;
}

/**
	The adapter that forgets. Used in tests, and as the fallback when the device refuses
	to give the app a database — the app still works for the session, and says so.
**/
class Memory implements Store {
	final content = new Map<String, Course>();
	final entries:Array<Entry> = [];

	public function new() {}

	public function keep(course:Course, done:(hash:String) -> Void):Void {
		var hash = ContentHash.ofCourse(course);
		if (!content.exists(hash))
			content.set(hash, course);
		done(hash);
	}

	public function course(hash:String, done:(Null<Course>) -> Void):Void {
		done(content.get(hash));
	}

	public function append(at:Float, event:Event, done:() -> Void):Void {
		entries.push({at: at, event: event});
		done();
	}

	public function log(done:(Array<Entry>) -> Void):Void {
		done(entries.copy());
	}
}
