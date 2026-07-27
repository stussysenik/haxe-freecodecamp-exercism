package core;

import core.Event;

/** A course on this device, as the log remembers asking for it. **/
typedef Held = {
	final hash:String;
	final topic:String;
	final at:Float;
};

/**
	The fold that answers "what courses are on this device" — the distinct
	`CourseGenerated` events, newest first.

	Derived, never stored. There is no list of courses beside the log: content is keyed by
	its address, so the only record that a course was *asked for* is the event, and the
	same tree generated twice is one entry dated by the later request.
**/
class Library {
	public static function of(log:Array<Entry>):Array<Held> {
		var held = new Map<String, Held>();
		for (e in log)
			switch (e.event) {
				case CourseGenerated(prompt, _, rootHash):
					held.set(rootHash, {hash: rootHash, topic: prompt, at: e.at});
				default:
			}
		var out = [for (h in held) h];
		out.sort((a, b) -> a.at == b.at ? 0 : (a.at > b.at ? -1 : 1));
		return out;
	}
}
