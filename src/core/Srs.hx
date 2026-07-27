package core;

import core.Event;

/** An item named by its content address, so scheduling follows it across courses. **/
typedef ItemRef = String;

/**
	The due queue: SM-2-lite, folded from the grades in the log and never stored.

	The catalog is a parameter rather than something read out of the log, because the log
	records only what was *studied* — an item never yet presented leaves no trace in it
	and so could never be scheduled from it alone.

	Simplified from SM-2 in two ways the change design fixes: three grades instead of
	0–5, and no separate learning steps. A lapse drops the interval to zero, which makes
	the item due the instant it is graded.
**/
class Srs {
	static inline final DAY = 86400000.0;
	static inline final INITIAL_EASE = 2.5;
	static inline final MIN_EASE = 1.3;
	static inline final LAPSE_PENALTY = 0.2;
	static inline final EASY_REWARD = 0.15;
	static inline final EASY_BONUS = 1.3;
	static inline final FIRST_GOOD_DAYS = 1.0;
	static inline final FIRST_EASY_DAYS = 4.0;

	/** One new item is offered in every `NEW_CADENCE`-th slot, so a session is not all drill. **/
	static inline final NEW_CADENCE = 4;

	public static function due(log:Array<Entry>, catalog:Array<ItemRef>, now:Float):Array<ItemRef> {
		var schedule = fold(log);
		var reviews = [];
		var fresh = [];
		for (item in catalog)
			switch (schedule.get(item)) {
				case null: fresh.push(item);
				case s if (s.dueAt <= now): reviews.push({item: item, dueAt: s.dueAt});
				case _: // scheduled, but not yet
			}
		haxe.ds.ArraySort.sort(reviews, (a, b) -> a.dueAt < b.dueAt ? -1 : (a.dueAt > b.dueAt ? 1 : 0));
		return interleave([for (r in reviews) r.item], fresh);
	}

	/** Per-item scheduling state, replayed in chronological order. **/
	static function fold(log:Array<Entry>):Map<ItemRef, State> {
		var out = new Map();
		for (e in chronological(log))
			switch (e.event) {
				case AnswerSubmitted(_, itemHash, _, grade):
					out.set(itemHash, apply(out.get(itemHash), grade, e.at));
				default:
			}
		return out;
	}

	static final UNSEEN:State = {reps: 0, ease: INITIAL_EASE, days: 0.0, dueAt: 0.0};

	static function apply(prior:Null<State>, grade:Grade, at:Float):State {
		var s = prior == null ? UNSEEN : prior;
		return switch (grade) {
			case Again:
				// Interval zero, so the item is due the instant it is graded.
				{reps: 0, ease: Math.max(MIN_EASE, s.ease - LAPSE_PENALTY), days: 0.0, dueAt: at};
			case Good:
				var days = s.reps == 0 ? FIRST_GOOD_DAYS : s.days * s.ease;
				{reps: s.reps + 1, ease: s.ease, days: days, dueAt: at + days * DAY};
			case Easy:
				var ease = s.ease + EASY_REWARD;
				var days = s.reps == 0 ? FIRST_EASY_DAYS : s.days * ease * EASY_BONUS;
				{reps: s.reps + 1, ease: ease, days: days, dueAt: at + days * DAY};
		}
	}

	/** Reviews first, most overdue leading, with new items dropped into every Nth slot. **/
	static function interleave(reviews:Array<ItemRef>, fresh:Array<ItemRef>):Array<ItemRef> {
		var out = [];
		var r = 0;
		var f = 0;
		while (r < reviews.length || f < fresh.length) {
			var slotWantsNew = out.length % NEW_CADENCE == NEW_CADENCE - 1;
			if (f < fresh.length && (slotWantsNew || r >= reviews.length))
				out.push(fresh[f++]);
			else
				out.push(reviews[r++]);
		}
		return out;
	}

	/** A merged or reordered log must fold the same way an appended one does. **/
	static function chronological(log:Array<Entry>):Array<Entry> {
		var sorted = log.copy();
		haxe.ds.ArraySort.sort(sorted, (a, b) -> a.at < b.at ? -1 : (a.at > b.at ? 1 : 0));
		return sorted;
	}
}

private typedef State = {
	final reps:Int;
	final ease:Float;
	final days:Float;
	final dueAt:Float;
};
