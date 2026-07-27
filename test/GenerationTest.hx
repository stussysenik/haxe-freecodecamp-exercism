import core.Content;
import gen.Cerebras;
import gen.CourseSchema;
import gen.Prompts;
import utest.Assert;
import utest.Test;

/**
	The generation contract without a network: request construction, reply reading, and
	both stages of validation are pure, so the whole path is testable from fixtures of
	what a model actually returns.
**/
class GenerationTest extends Test {
	static final CONFIG:Config = {apiKey: "test-key", model: "llama-3.3-70b"};

	static function completion(content:String):String {
		return haxe.Json.stringify({choices: [{message: {role: "assistant", content: content}}]});
	}

	// --- request ------------------------------------------------------------

	function testCallTargetsTheChatCompletionsEndpoint() {
		Assert.equals("https://api.cerebras.ai/v1/chat/completions", Cerebras.call(CONFIG, "s", "u").url);
	}

	function testCallCarriesTheKeyAsABearerToken() {
		var headers = Cerebras.call(CONFIG, "s", "u").headers;
		Assert.same({name: "Authorization", value: "Bearer test-key"}, headers[1]);
	}

	function testCallAsksForAJsonObjectAndBothMessages() {
		var body = Cerebras.call(CONFIG, "be terse", "monads").body;
		Assert.stringContains('"response_format":{"type":"json_object"}', body);
		Assert.stringContains('"model":"llama-3.3-70b"', body);
		Assert.stringContains('"content":"be terse","role":"system"', body);
		Assert.stringContains('"content":"monads","role":"user"', body);
	}

	function testCallBodyIsDeterministic() {
		Assert.equals(Cerebras.call(CONFIG, "s", "u").body, Cerebras.call(CONFIG, "s", "u").body);
	}

	function testPromptsWithQuotesAndNewlinesSurviveTheBody() {
		var awkward = 'the "hard" one\n\twith a tab';
		var parsed = haxe.Json.parse(Cerebras.call(CONFIG, "s", awkward).body);
		Assert.equals(awkward, parsed.messages[1].content, "escaping must not corrupt the prompt");
	}

	// --- reply --------------------------------------------------------------

	function testReplyExtractsMessageContent() {
		Assert.same(Content('{"items":[]}'), Cerebras.reply(completion('{"items":[]}')));
	}

	function testApiErrorsAreSurfacedWithTheirMessage() {
		Assert.same(Refused("rate limit exceeded"),
			Cerebras.reply('{"error":{"message":"rate limit exceeded","type":"rate_limit"}}'));
	}

	function testAnEmptyChoiceListIsRefusedNotTreatedAsEmptyContent() {
		Assert.same(Refused("response carried no choices"), Cerebras.reply('{"choices":[]}'));
	}

	function testANonJsonResponseIsRefused() {
		Assert.same(Refused("response was not JSON"), Cerebras.reply("<html>502 Bad Gateway</html>"));
	}

	// --- stage one: outline -------------------------------------------------

	function testOutlineParsesLessonsAsTitles() {
		switch (CourseSchema.parseOutline('{"title":"Maths","topic":"maths","units":[{"title":"Basics","lessons":["Addition","Subtraction"]}]}')) {
			case Ok(o):
				Assert.equals("Maths", o.title);
				Assert.same(["Addition", "Subtraction"], o.units[0].lessons);
			case Failed(es): Assert.fail("expected valid outline, got " + es);
		}
	}

	function testAnOutlineWithNoLessonsIsRejected() {
		Assert.same(Failed([TooFew("units[0].lessons", 1)]),
			CourseSchema.parseOutline('{"title":"T","topic":"t","units":[{"title":"U","lessons":[]}]}'));
	}

	function testAnOutlineWithABlankLessonTitleIsRejected() {
		Assert.same(Failed([WrongType("units[0].lessons[1]", "string")]),
			CourseSchema.parseOutline('{"title":"T","topic":"t","units":[{"title":"U","lessons":["ok",7]}]}'));
	}

	// --- stage two: items ---------------------------------------------------

	function testItemsParseForOneLesson() {
		switch (CourseSchema.parseItems('{"items":[{"kind":"flashcard","front":"f","back":"b"}]}')) {
			case Ok(items): Assert.same([Flashcard("f", "b")], items);
			case Failed(es): Assert.fail("expected valid items, got " + es);
		}
	}

	function testALessonThatCameBackEmptyIsRejected() {
		Assert.same(Failed([TooFew("items", 1)]), CourseSchema.parseItems('{"items":[]}'));
	}

	function testAFaultyItemRejectsTheWholeLesson() {
		Assert.same(Failed([Missing("items[1].back")]),
			CourseSchema.parseItems('{"items":[{"kind":"flashcard","front":"f","back":"b"},{"kind":"flashcard","front":"g"}]}'));
	}

	// --- prompts ------------------------------------------------------------

	function testTheOutlinePromptCarriesTheTopicAndShape() {
		Assert.stringContains("monads", Prompts.outlineUser("monads", 3, 4));
		Assert.stringContains('"lessons":[<string>,...]', Prompts.outlineSystem());
	}

	function testTheItemPromptNamesEveryKindTheValidatorAccepts() {
		var system = Prompts.itemsSystem();
		for (kind in ["flashcard", "cloze", "mcq", "freeRecall"])
			Assert.stringContains('"kind":"$kind"', system, 'the prompt must offer $kind');
	}

	function testTheItemPromptCarriesItsLessonContext() {
		var user = Prompts.itemsUser("Maths", "Basics", "Addition", 5);
		for (part in ["Maths", "Basics", "Addition", "5"])
			Assert.stringContains(part, user);
	}

	function testARetryQuotesTheValidatorsOwnComplaints() {
		var retry = Prompts.retry([Missing("items[0].back"), UnknownKind("items[1]", "codeExercise")]);
		Assert.stringContains("items[0].back is missing", retry);
		Assert.stringContains('items[1] used unknown kind "codeExercise"', retry);
	}
}
