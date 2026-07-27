import core.Event;
import core.EventLog;
import core.Library;
import utest.Assert;
import utest.Test;

/**
	What is on this device is a fold over the log, not a list kept beside it
	(`CONTEXT.md` — Derived State). Deleting the fold changes nothing; the courses are
	still in the history.
**/
class LibraryTest extends Test {
	static inline final T0 = 1753660800000.0;

	static function generated(at:Float, prompt:String, hash:String):Entry {
		return {at: at, event: CourseGenerated(prompt, "llama-3.3-70b", hash)};
	}

	function testAnEmptyLogHoldsNoCourses() {
		Assert.same([], Library.of([]));
	}

	function testTheNewestCourseComesFirst() {
		var log = [generated(T0, "monads", "a"), generated(T0 + 1000, "the Krebs cycle", "b")];
		Assert.same([{hash: "b", topic: "the Krebs cycle", at: T0 + 1000}, {hash: "a", topic: "monads", at: T0}], Library.of(log));
	}

	function testRegeneratingTheSameCourseIsStillOneCourse() {
		// Identical content addresses to one hash, so the same tree twice is one shelf entry —
		// dated by the latest generation, since that is when the user last asked for it.
		var log = [generated(T0, "monads", "a"), generated(T0 + 1000, "monads again", "a")];
		Assert.same([{hash: "a", topic: "monads again", at: T0 + 1000}], Library.of(log));
	}

	function testStudyingIsNotGenerating() {
		var log:Array<Entry> = [
			{at: T0, event: SessionStarted("s1")},
			{at: T0 + 1, event: AnswerSubmitted("s1", "item", "yes", Good)},
			{at: T0 + 2, event: Unknown('{"at":1,"type":"future","v":9}')}
		];
		Assert.same([], Library.of(log));
	}

	function testTheShelfSurvivesAnExport() {
		var log = [generated(T0, "monads", "a"), generated(T0 + 1000, "the Krebs cycle", "b")];
		Assert.same(Library.of(log), Library.of(EventLog.decode(EventLog.encode(log))));
	}
}
