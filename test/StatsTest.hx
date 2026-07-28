import core.Event;
import core.EventLog;
import core.Stats;
import utest.Assert;
import utest.Test;

/**
	Stats are a fold, never a stored counter (`CONTEXT.md` — Derived State). The
	load-bearing test is the last one: numbers folded from the live log must equal
	numbers folded from an exported and reimported log, or the export is not a backup.
**/
class StatsTest extends Test {
	static inline final DAY = 86400000.0;

	/** Midnight UTC on 2026-07-28 — exactly day 20297 since the epoch. **/
	static inline final T0 = 1753660800000.0;

	static inline final D0 = 20297;

	static function answer(at:Float):Entry {
		return {at: at, event: AnswerSubmitted("s1", "item", "response", Good)};
	}

	function testAnEmptyLogHasNothingToShow() {
		var s = Stats.of([], T0);
		Assert.equals(0, s.reviews);
		Assert.equals(0, s.streak);
		Assert.same([], s.heatmap);
	}

	function testOnlyAnswersCountAsReviews() {
		var log:Array<Entry> = [
			{at: T0, event: SessionStarted("s1")},
			answer(T0 + 1),
			answer(T0 + 2),
			{at: T0 + 3, event: ItemPresented("s1", "item")},
			{at: T0 + 4, event: CourseGenerated("p", "m", "h")},
			{at: T0 + 5, event: SessionEnded("s1")}
		];
		Assert.equals(2, Stats.of(log, T0 + DAY).reviews);
	}

	function testUninterpretableEventsAreNotCounted() {
		var log:Array<Entry> = [answer(T0), {at: T0 + 1, event: Unknown('{"at":1,"type":"x","v":9}')}];
		Assert.equals(1, Stats.of(log, T0).reviews);
	}

	function testHeatmapBucketsByDayInAscendingOrder() {
		var log = [answer(T0), answer(T0 + 1000), answer(T0 + DAY * 2), answer(T0 + DAY * 2 + 5)];
		Assert.same([{day: D0, count: 2}, {day: D0 + 2, count: 2}], Stats.of(log, T0 + DAY * 2).heatmap);
	}

	function testHeatmapOmitsDaysWithoutReviews() {
		var s = Stats.of([answer(T0), answer(T0 + DAY * 5)], T0 + DAY * 5);
		Assert.equals(2, s.heatmap.length, "a gap is an absent bucket, not a zero one");
	}

	function testStreakCountsConsecutiveDaysBackFromToday() {
		var log = [answer(T0), answer(T0 + DAY), answer(T0 + DAY * 2)];
		Assert.equals(3, Stats.of(log, T0 + DAY * 2 + 3600000).streak);
	}

	function testStreakSurvivesADayNotYetStudied() {
		// Studied through yesterday, nothing today: the day is not over, so the streak holds.
		var log = [answer(T0), answer(T0 + DAY)];
		Assert.equals(2, Stats.of(log, T0 + DAY * 2 + 3600000).streak);
	}

	function testStreakBreaksOnAMissedDay() {
		var log = [answer(T0), answer(T0 + DAY * 3)];
		Assert.equals(1, Stats.of(log, T0 + DAY * 3).streak);
	}

	function testStreakIsZeroOnceTwoWholeDaysArePassed() {
		Assert.equals(0, Stats.of([answer(T0)], T0 + DAY * 2).streak);
	}

	function testTimezoneOffsetMovesDayBoundaries() {
		// 23:00 UTC is already the next day at +120 minutes.
		var late = answer(T0 + DAY - 3600000);
		Assert.same([{day: D0, count: 1}], Stats.of([late], T0 + DAY).heatmap);
		Assert.same([{day: D0 + 1, count: 1}], Stats.of([late], T0 + DAY, 120).heatmap);
	}

	// --- the heatmap as something to look at --------------------------------

	function testWindowIsDenseAndEndsToday() {
		var s = Stats.of([answer(T0), answer(T0 + DAY * 2)], T0 + DAY * 2);
		Assert.same([{day: D0, count: 1}, {day: D0 + 1, count: 0}, {day: D0 + 2, count: 1}], Stats.window(s, 3));
	}

	function testWindowShowsDaysBeforeAnythingWasStudied() {
		var s = Stats.of([answer(T0)], T0);
		Assert.same([{day: D0 - 1, count: 0}, {day: D0, count: 1}], Stats.window(s, 2));
	}

	function testWindowForgetsWhatFellOutOfIt() {
		var s = Stats.of([answer(T0), answer(T0 + DAY * 9)], T0 + DAY * 9);
		Assert.same([{day: D0 + 9, count: 1}], Stats.window(s, 1));
	}

	function testTodayIsPartOfTheSummary() {
		// The window is drawn from the summary alone, so the fold has to say when it ran.
		Assert.equals(D0, Stats.of([], T0 + 3600000).today);
		Assert.equals(D0 + 1, Stats.of([], T0 + 3600000, 1440).today);
	}

	function testDensityRisesWithTheCountAndStopsAtTheTop() {
		Assert.equals(0, Stats.level(0));
		Assert.same([1, 1, 2, 2, 3, 3, 4, 4], [for (n in [1, 2, 3, 9, 10, 24, 25, 400]) Stats.level(n)]);
	}

	function testRecomputationFromExportedJsonlIsIdentical() {
		var log:Array<Entry> = [
			{at: T0, event: CourseGenerated("monads", "llama-3.3-70b", "root")},
			{at: T0 + 1, event: SessionStarted("s1")},
			{at: T0 + 2, event: ItemPresented("s1", "a")},
			{at: T0 + 3, event: AnswerSubmitted("s1", "a", "yes", Good)},
			{at: T0 + 4, event: AnswerSubmitted("s1", "b", "no", Again)},
			{at: T0 + 5, event: SessionEnded("s1")},
			{at: T0 + DAY, event: AnswerSubmitted("s2", "a", "yes", Easy)},
			{at: T0 + DAY + 1, event: Unknown('{"at":1,"type":"future","v":7}')}
		];
		var now = T0 + DAY;
		var live = Stats.of(log, now);
		var reimported = Stats.of(EventLog.decode(EventLog.encode(log)), now);
		Assert.same(live, reimported, "an export that does not reproduce the numbers is not a backup");
		Assert.equals(3, live.reviews);
		Assert.equals(2, live.streak);
	}
}
