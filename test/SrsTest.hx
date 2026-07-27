import core.Event;
import core.Srs;
import utest.Assert;
import utest.Test;

/**
	The due queue is a pure fold over grades (`CONTEXT.md` — Due Queue). These tests fix
	the scheduling behaviour the study loop depends on: a lapse returns an item to the
	front, success pushes it away at a growing rate, and unseen items still get a turn.
**/
class SrsTest extends Test {
	static inline final DAY = 86400000.0;
	static inline final T0 = 1753660800000.0;

	static function answer(at:Float, item:String, grade:Grade):Entry {
		return {at: at, event: AnswerSubmitted("s1", item, "response", grade)};
	}

	static function due(log:Array<Entry>, catalog:Array<String>, now:Float):Array<String> {
		return Srs.due(log, catalog, now);
	}

	function testAnItemNeverAnsweredIsDue() {
		Assert.same(["a"], due([], ["a"], T0));
	}

	function testAnEmptyCatalogHasNothingToStudy() {
		Assert.same([], due([answer(T0, "a", Good)], [], T0 + DAY * 99));
	}

	function testFirstGoodSchedulesOneDayOut() {
		var log = [answer(T0, "a", Good)];
		Assert.same([], due(log, ["a"], T0 + DAY * 0.99), "not due before the interval elapses");
		Assert.same(["a"], due(log, ["a"], T0 + DAY), "due once the interval elapses");
	}

	function testFirstEasySchedulesFourDaysOut() {
		var log = [answer(T0, "a", Easy)];
		Assert.same([], due(log, ["a"], T0 + DAY * 3.99));
		Assert.same(["a"], due(log, ["a"], T0 + DAY * 4));
	}

	function testIntervalsGrowByTheEaseFactor() {
		// good at T0 -> 1d; good again a day later -> 1d * 2.5 = 2.5d.
		var log = [answer(T0, "a", Good), answer(T0 + DAY, "a", Good)];
		Assert.same([], due(log, ["a"], T0 + DAY + DAY * 2.49));
		Assert.same(["a"], due(log, ["a"], T0 + DAY + DAY * 2.5));
	}

	function testAgainReturnsTheItemImmediately() {
		var log = [answer(T0, "a", Good), answer(T0 + DAY, "a", Again)];
		Assert.same(["a"], due(log, ["a"], T0 + DAY), "a lapse is due the moment it is graded");
	}

	function testAgainRestartsTheIntervalLadder() {
		// good, lapse, good -> back to the 1d first-review interval, not the grown one.
		var log = [answer(T0, "a", Good), answer(T0 + DAY, "a", Again), answer(T0 + DAY * 2, "a", Good)];
		Assert.same([], due(log, ["a"], T0 + DAY * 2 + DAY * 0.99));
		Assert.same(["a"], due(log, ["a"], T0 + DAY * 3));
	}

	function testLapsesErodeEaseDownToAFloor() {
		var log = [];
		var t = T0;
		for (_ in 0...20) {
			log.push(answer(t, "a", Again));
			t += DAY;
		}
		log.push(answer(t, "a", Good));
		log.push(answer(t + DAY, "a", Good));
		// Ease is floored at 1.3, so the second success is 1d * 1.3, not 1d * something smaller.
		Assert.same([], due(log, ["a"], t + DAY + DAY * 1.29));
		Assert.same(["a"], due(log, ["a"], t + DAY + DAY * 1.3));
	}

	function testTheMostOverdueItemComesFirst() {
		var log = [answer(T0, "a", Good), answer(T0 - DAY * 5, "b", Good)];
		Assert.same(["b", "a"], due(log, ["a", "b"], T0 + DAY * 10));
	}

	function testNewItemsInterleaveAmongReviews() {
		var log = [for (i in 0...6) answer(T0 - DAY * (10 - i), "r" + i, Good)];
		var catalog = ["r0", "r1", "r2", "r3", "r4", "r5", "n0", "n1", "n2"];
		Assert.same(["r0", "r1", "r2", "n0", "r3", "r4", "r5", "n1", "n2"], due(log, catalog, T0));
	}

	function testNewItemsAloneFillTheQueueInCatalogOrder() {
		Assert.same(["n0", "n1"], due([], ["n0", "n1"], T0));
	}

	function testItemsOutsideTheCatalogAreNotScheduled() {
		var log = [answer(T0, "gone", Good)];
		Assert.same([], due(log, [], T0 + DAY * 99));
	}

	function testTheFoldIsChronologicalRegardlessOfLogOrder() {
		var ordered = [answer(T0, "a", Good), answer(T0 + DAY, "a", Again)];
		var reversed = [answer(T0 + DAY, "a", Again), answer(T0, "a", Good)];
		Assert.same(due(ordered, ["a"], T0 + DAY), due(reversed, ["a"], T0 + DAY));
	}

	function testTheFoldIsDeterministic() {
		var log = [answer(T0, "a", Good), answer(T0, "b", Easy), answer(T0 + DAY, "a", Again)];
		var once = due(log, ["a", "b", "c"], T0 + DAY * 2);
		Assert.same(once, due(log, ["a", "b", "c"], T0 + DAY * 2));
	}

	function testUninterpretableEventsDoNotAffectScheduling() {
		var log:Array<Entry> = [answer(T0, "a", Good), {at: T0 + 1, event: Unknown('{"at":1,"type":"whatever","v":9}')}];
		Assert.same([], due(log, ["a"], T0));
		Assert.same(["a"], due(log, ["a"], T0 + DAY));
	}

	function testNonAnswerEventsAreIgnored() {
		var log:Array<Entry> = [
			{at: T0, event: SessionStarted("s1")},
			answer(T0, "a", Good),
			{at: T0 + 1, event: SessionEnded("s1")}
		];
		Assert.same(["a"], due(log, ["a"], T0 + DAY));
	}
}
