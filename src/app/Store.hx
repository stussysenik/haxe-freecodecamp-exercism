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

	Task 4.1 replaces the implementation below with IndexedDB behind this same shape.
	Synchronous for now — the seam exists so that swap is a substitution, not a rewrite.
**/
interface Store {
	/** Keeps a course under its own content address and returns it. **/
	function keep(course:Course):String;

	function course(hash:String):Null<Course>;

	function append(at:Float, event:Event):Void;

	function log():Array<Entry>;
}

class Memory implements Store {
	final content = new Map<String, Course>();
	final entries:Array<Entry> = [];

	public function new() {}

	public function keep(course:Course):String {
		var hash = ContentHash.ofCourse(course);
		if (!content.exists(hash))
			content.set(hash, course);
		return hash;
	}

	public function course(hash:String):Null<Course> {
		return content.get(hash);
	}

	public function append(at:Float, event:Event):Void {
		entries.push({at: at, event: event});
	}

	public function log():Array<Entry> {
		return entries.copy();
	}
}
