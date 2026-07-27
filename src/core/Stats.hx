package core;

import core.Event;

/** Reviews on one day, where `day` counts whole days since the epoch in local time. **/
typedef DayCount = {
	final day:Int;
	final count:Int;
};

typedef Summary = {
	final reviews:Int;
	final streak:Int;
	final heatmap:Array<DayCount>;
};

/**
	Study statistics, folded from the log and never stored — a stored counter is a second
	truth that will eventually disagree with the first.

	Days are bucketed arithmetically from the timestamp rather than through `Date`, whose
	notion of local time varies by target. The caller passes its UTC offset instead, which
	keeps the fold pure, deterministic, and identical wherever it runs.
**/
class Stats {
	static inline final DAY = 86400000.0;

	public static function of(log:Array<Entry>, now:Float, tzOffsetMinutes:Int = 0):Summary {
		var counts = new Map<Int, Int>();
		var reviews = 0;
		for (e in log)
			switch (e.event) {
				case AnswerSubmitted(_, _, _, _):
					reviews++;
					var d = dayOf(e.at, tzOffsetMinutes);
					counts.set(d, (counts.exists(d) ? counts.get(d) : 0) + 1);
				default:
			}
		var days = [for (d in counts.keys()) d];
		days.sort((a, b) -> a - b);
		return {
			reviews: reviews,
			streak: streak(counts, dayOf(now, tzOffsetMinutes)),
			heatmap: [for (d in days) {day: d, count: counts.get(d)}]
		};
	}

	static function dayOf(at:Float, tzOffsetMinutes:Int):Int {
		return Math.floor((at + tzOffsetMinutes * 60000.0) / DAY);
	}

	/**
		Consecutive studied days ending today. An unstudied today does not break the
		streak — the day is not over yet — so counting starts at yesterday in that case.
	**/
	static function streak(counts:Map<Int, Int>, today:Int):Int {
		var day = counts.exists(today) ? today : today - 1;
		var n = 0;
		while (counts.exists(day)) {
			n++;
			day--;
		}
		return n;
	}
}
