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

	/** The day the fold ran, so a window of recent days can be drawn from the summary alone. **/
	final today:Int;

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
		var today = dayOf(now, tzOffsetMinutes);
		return {
			reviews: reviews,
			streak: streak(counts, today),
			today: today,
			heatmap: [for (d in days) {day: d, count: counts.get(d)}]
		};
	}

	/**
		The last `days` days ending today, oldest first, including the days nothing was
		studied — a heatmap with its empty days left out is a picture of a different month.
	**/
	public static function window(s:Summary, days:Int):Array<DayCount> {
		var counts = new Map<Int, Int>();
		for (d in s.heatmap)
			counts.set(d.day, d.count);
		var first = s.today - days + 1;
		return [
			for (i in 0...days) {
				var day = first + i;
				{day: day, count: counts.exists(day) ? counts.get(day) : 0}
			}
		];
	}

	/**
		A day's reviews as one of five densities. The exact count is a number the learner
		can read; what a row of days is for is the shape, and a shape needs steps.
	**/
	public static function level(count:Int):Int {
		return if (count == 0) 0 else if (count < 3) 1 else if (count < 10) 2 else if (count < 25) 3 else 4;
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
