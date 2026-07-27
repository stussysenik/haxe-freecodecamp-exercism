import core.Content;
import gen.Cerebras;
import gen.CourseSchema;
import gen.Pipeline;
import utest.Assert;
import utest.Test;

/**
	Two-stage generation end to end, with a scripted transport standing in for the
	network. Everything the pipeline decides — when to retry, when to stop, what to
	call the stage that failed — is decided here, without a key and without a request.
**/
class PipelineTest extends Test {
	static final CONFIG:Config = {apiKey: "k", model: "m"};
	static final SHAPE:Shape = {units: 1, lessonsPerUnit: 2, itemsPerLesson: 1};

	static final OUTLINE = '{"title":"Monads","topic":"monads","units":[{"title":"Basics","lessons":["Functor","Bind"]}]}';
	static final ITEMS = '{"items":[{"kind":"flashcard","front":"f","back":"b"}]}';

	/** A transport that hands back scripted replies in order and records what it was sent. **/
	static function fake(replies:Array<Fetched>) {
		var sent = [];
		var at = 0;
		var transport:Transport = (call, done) -> {
			sent.push(call.body);
			done(at < replies.length ? replies[at++] : NoReply("the script ran out"));
		};
		return {transport: transport, sent: sent};
	}

	static function body(content:String):Fetched {
		return Body(haxe.Json.stringify({choices: [{message: {role: "assistant", content: content}}]}));
	}

	static function run(replies:Array<Fetched>):{result:Result, sent:Array<String>, steps:Array<String>} {
		var f = fake(replies);
		var steps = [];
		var result = null;
		Pipeline.generate(CONFIG, f.transport, "monads", SHAPE, (step, total) -> steps.push('$step/$total'), r -> result = r);
		return {result: result, sent: f.sent, steps: steps};
	}

	// --- the happy path -----------------------------------------------------

	function testAssemblesTheOutlineAndTheLessonsIntoOneCourse() {
		switch (run([body(OUTLINE), body(ITEMS), body(ITEMS)]).result) {
			case Generated(course):
				Assert.equals("Monads", course.title);
				Assert.equals(1, course.units.length);
				Assert.equals("Basics", course.units[0].title);
				Assert.same(["Functor", "Bind"], [for (l in course.units[0].lessons) l.title]);
				Assert.equals(1, course.units[0].lessons[1].items.length);
			case Stopped(e):
				Assert.fail("stopped: " + Pipeline.explain(e));
		}
	}

	function testAsksOnceForTheOutlineAndOncePerLesson() {
		Assert.equals(3, run([body(OUTLINE), body(ITEMS), body(ITEMS)]).sent.length);
	}

	function testEachLessonIsWrittenAgainstItsOwnTitle() {
		var sent = run([body(OUTLINE), body(ITEMS), body(ITEMS)]).sent;
		Assert.stringContains("Lesson: Functor", sent[1]);
		Assert.stringContains("Lesson: Bind", sent[2]);
	}

	function testProgressCountsTheLessonsWritten() {
		Assert.same(["0/2", "1/2", "2/2"], run([body(OUTLINE), body(ITEMS), body(ITEMS)]).steps);
	}

	// --- retry --------------------------------------------------------------

	function testRetriesAStageWithTheValidatorsOwnComplaint() {
		var got = run([body('{"title":"Monads"}'), body(OUTLINE), body(ITEMS), body(ITEMS)]);
		Assert.stringContains("Your previous reply was rejected", got.sent[1]);
		Assert.stringContains("topic is missing", got.sent[1]);
		Assert.isTrue(got.result.match(Generated(_)));
	}

	function testGivesUpWhenTheRetryIsAlsoInvalid() {
		var got = run([body('{"title":"Monads"}'), body('{"title":"Monads"}')]);
		Assert.equals(2, got.sent.length);
		switch (got.result) {
			case Stopped(Invalid(stage, errors)):
				Assert.equals("outline", stage);
				Assert.isTrue(errors.length > 0);
			case r:
				Assert.fail("expected an invalid outline, got " + r);
		}
	}

	function testARejectedLessonNamesThatLesson() {
		switch (run([body(OUTLINE), body("{}"), body("{}")]).result) {
			case Stopped(Invalid(stage, _)): Assert.equals('lesson "Functor"', stage);
			case r: Assert.fail("expected a rejected lesson, got " + r);
		}
	}

	// --- stopping -----------------------------------------------------------

	function testStopsWhenTheTransportCannotReachTheApi() {
		switch (run([NoReply("offline")]).result) {
			case Stopped(Unreachable(_, reason)): Assert.equals("offline", reason);
			case r: Assert.fail("expected an unreachable API, got " + r);
		}
	}

	function testStopsWhenTheApiRefuses() {
		var refusal = Body(haxe.Json.stringify({error: {message: "rate limit"}}));
		switch (run([refusal]).result) {
			case Stopped(Refused(_, reason)): Assert.equals("rate limit", reason);
			case r: Assert.fail("expected a refusal, got " + r);
		}
	}

	function testARefusalIsNotRetried() {
		Assert.equals(1, run([Body(haxe.Json.stringify({error: {message: "rate limit"}}))]).sent.length);
	}

	function testNoCourseSurvivesAFailedLesson() {
		Assert.isTrue(run([body(OUTLINE), body(ITEMS), NoReply("offline")]).result.match(Stopped(_)));
	}

	// --- reporting ----------------------------------------------------------

	function testEveryFailureExplainsItselfInPlainWords() {
		Assert.stringContains("outline", Pipeline.explain(Unreachable("outline", "offline")));
		Assert.stringContains("offline", Pipeline.explain(Unreachable("outline", "offline")));
		Assert.stringContains("rate limit", Pipeline.explain(Refused("outline", "rate limit")));
		Assert.stringContains("topic is missing", Pipeline.explain(Invalid("outline", [Missing("topic")])));
	}
}
