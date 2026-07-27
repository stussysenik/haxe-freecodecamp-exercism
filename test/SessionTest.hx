import core.Content;
import core.ContentHash;
import core.Event;
import core.Session;
import utest.Assert;
import utest.Test;

/**
	The study session without a DOM (`CONTEXT.md` — Study Session). What is asked, in what
	order, and whether an answer was right are decisions about data; only showing them is
	a decision about the browser.
**/
class SessionTest extends Test {
	static inline final T0 = 1753660800000.0;

	static final MCQ = MultipleChoice("2 + 2", ["3", "4"], 1);
	static final CLOZE = Cloze("The _ is the powerhouse.", ["mitochondrion"]);
	static final CARD = Flashcard("ATP", "adenosine triphosphate");

	static function course(items:Array<Item>):Course {
		return {title: "Cells", topic: "cells", units: [{title: "One", lessons: [{title: "First", items: items}]}]};
	}

	// --- what is asked ------------------------------------------------------

	function testCardsAreTheCourseItemsInReadingOrder() {
		var c:Course = {
			title: "Cells",
			topic: "cells",
			units: [
				{title: "One", lessons: [{title: "a", items: [MCQ]}, {title: "b", items: [CLOZE]}]},
				{title: "Two", lessons: [{title: "c", items: [CARD]}]}
			]
		};
		Assert.same([MCQ, CLOZE, CARD], [for (card in Session.cards(c)) card.item]);
	}

	function testTheSameItemInTwoLessonsIsOneCard() {
		// One address, one schedule — presenting it twice in a session would grade it twice.
		var c:Course = {
			title: "Cells",
			topic: "cells",
			units: [{title: "One", lessons: [{title: "a", items: [MCQ]}, {title: "b", items: [MCQ]}]}]
		};
		Assert.equals(1, Session.cards(c).length);
	}

	function testACardIsAddressedByItsContent() {
		Assert.equals(ContentHash.ofItem(MCQ), Session.cards(course([MCQ]))[0].hash);
	}

	function testAFreshCourseIsAllDue() {
		Assert.same([MCQ, CLOZE], [for (card in Session.queue([], course([MCQ, CLOZE]), T0)) card.item]);
	}

	function testAnItemAnsweredWellIsNotAskedAgainToday() {
		var log = [{at: T0, event: AnswerSubmitted("s1", ContentHash.ofItem(MCQ), "4", Good)}];
		Assert.same([CLOZE], [for (card in Session.queue(log, course([MCQ, CLOZE]), T0 + 1000)) card.item]);
	}

	// --- multiple choice ----------------------------------------------------

	function testTheRightOptionIsGood() {
		var marked = Session.chose(["3", "4"], 1, 1);
		Assert.equals(Good, marked.grade);
		Assert.equals("4", marked.response);
		Assert.isNull(marked.expected, "a right answer has nothing to be shown beside it");
	}

	function testTheWrongOptionIsAgainAndNamesWhatWasExpected() {
		var marked = Session.chose(["3", "4"], 1, 0);
		Assert.equals(Again, marked.grade);
		Assert.equals("3", marked.response);
		Assert.equals("4", marked.expected);
	}

	// --- cloze --------------------------------------------------------------

	function testAGapMatchesIgnoringCaseAndSurroundingSpace() {
		Assert.equals(Good, Session.filled(["mitochondrion"], ["  Mitochondrion "]).grade);
	}

	function testAWrongGapIsAgainAndNamesTheExpectedText() {
		var marked = Session.filled(["mitochondrion"], ["nucleus"]);
		Assert.equals(Again, marked.grade);
		Assert.equals("nucleus", marked.response);
		Assert.equals("mitochondrion", marked.expected);
	}

	function testEveryGapHasToMatch() {
		Assert.equals(Again, Session.filled(["a", "b"], ["a", "c"]).grade);
		Assert.equals(Good, Session.filled(["a", "b"], ["a", "b"]).grade);
	}

	function testAnUnansweredGapIsWrongRatherThanAnError() {
		Assert.equals(Again, Session.filled(["a", "b"], ["a"]).grade);
	}

	// --- self-grading -------------------------------------------------------

	function testASelfGradeIsCarriedThroughWithWhatWasWritten() {
		var marked = Session.judged(Easy, "the citric acid cycle");
		Assert.equals(Easy, marked.grade);
		Assert.equals("the citric acid cycle", marked.response);
		Assert.isNull(marked.expected);
	}

	// --- cloze layout -------------------------------------------------------

	function testTextIsCutAtEachGapMarker() {
		Assert.same(["The ", " is the powerhouse."], Session.segments("The _ is the powerhouse.", 1));
	}

	function testSurplusMarkersStayLiteral() {
		// One gap, two markers: the sentence still reads, and there is one input.
		Assert.same(["a ", " b_c"], Session.segments("a _ b_c", 1));
	}

	function testMissingMarkersLeaveTheirInputsAfterTheText() {
		Assert.same(["no marker here", ""], Session.segments("no marker here", 1));
	}
}
