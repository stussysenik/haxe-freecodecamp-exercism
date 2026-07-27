import core.Content;
import gen.CourseSchema;
import utest.Assert;
import utest.Test;

/**
	The validator is the authority on LLM output (`CONTEXT.md` — Generation Contract).
	Every test here is a fixture of the kind of thing a model actually returns; the point
	is that each is *rejected with a reason*, never coerced into a tree.
**/
class CourseSchemaTest extends Test {
	static function item(json:String):String {
		return '{"title":"T","topic":"t","units":[{"title":"U","lessons":[{"title":"L","items":[' + json + "]}]}]}";
	}

	static function errors(json:String):Array<SchemaError> {
		return switch (CourseSchema.parse(json)) {
			case Ok(_): [];
			case Failed(es): es;
		}
	}

	static function course(json:String):Course {
		return switch (CourseSchema.parse(json)) {
			case Ok(c): c;
			case Failed(es): {
					Assert.fail("expected valid, got " + es);
					null;
				}
		}
	}

	function testAWellFormedCourseBecomesAContentTree() {
		var c = course(item('{"kind":"flashcard","front":"2 + 2","back":"4"}'));
		Assert.equals("T", c.title);
		Assert.equals("t", c.topic);
		Assert.equals(1, c.units.length);
		Assert.equals("U", c.units[0].title);
		Assert.equals("L", c.units[0].lessons[0].title);
		Assert.same(Flashcard("2 + 2", "4"), c.units[0].lessons[0].items[0]);
	}

	function testEveryItemKindParses() {
		var items = [
			'{"kind":"flashcard","front":"f","back":"b"}',
			'{"kind":"cloze","text":"the _ sat","gaps":["cat"]}',
			'{"kind":"mcq","prompt":"pick","options":["a","b"],"correct":1}',
			'{"kind":"freeRecall","prompt":"explain","rubric":"mentions x"}'
		];
		var parsed = course(item(items.join(","))).units[0].lessons[0].items;
		Assert.same(Flashcard("f", "b"), parsed[0]);
		Assert.same(Cloze("the _ sat", ["cat"]), parsed[1]);
		Assert.same(MultipleChoice("pick", ["a", "b"], 1), parsed[2]);
		Assert.same(FreeRecall("explain", "mentions x"), parsed[3]);
	}

	function testUnknownFieldsAreIgnoredNotRejected() {
		var c = course(item('{"kind":"flashcard","front":"f","back":"b","difficulty":3}'));
		Assert.same(Flashcard("f", "b"), c.units[0].lessons[0].items[0]);
	}

	function testProseAroundTheJsonIsRejected() {
		Assert.same([NotJson], errors("Sure! Here is your course:\n{\"title\":\"T\"}"));
	}

	function testATopLevelArrayIsRejected() {
		Assert.same([WrongType("", "object")], errors("[]"));
	}

	function testAMissingFieldIsNamed() {
		Assert.same([Missing("topic")], errors('{"title":"T","units":[{"title":"U","lessons":[{"title":"L","items":[{"kind":"flashcard","front":"f","back":"b"}]}]}]}'));
	}

	function testAWrongTypeIsNamedWithWhatWasExpected() {
		Assert.same([WrongType("title", "string")], errors(StringTools.replace(item('{"kind":"flashcard","front":"f","back":"b"}'), '"title":"T"', '"title":7')));
	}

	function testBlankStringsAreRejected() {
		Assert.same([Blank("units[0].lessons[0].title")], errors(StringTools.replace(item('{"kind":"flashcard","front":"f","back":"b"}'), '"title":"L"', '"title":"  "')));
	}

	function testAnEmptyCourseHasNothingToStudy() {
		Assert.same([TooFew("units", 1)], errors('{"title":"T","topic":"t","units":[]}'));
	}

	function testAnEmptyLessonIsRejected() {
		Assert.same([TooFew("units[0].lessons[0].items", 1)], errors(item("")));
	}

	function testAnUnknownItemKindIsNamedWithItsPath() {
		Assert.same([UnknownKind("units[0].lessons[0].items[0]", "codeExercise")], errors(item('{"kind":"codeExercise","stub":"x"}')));
	}

	function testAnItemMissingItsKindIsRejected() {
		Assert.same([Missing("units[0].lessons[0].items[0].kind")], errors(item('{"front":"f","back":"b"}')));
	}

	function testMultipleChoiceNeedsAtLeastTwoOptions() {
		Assert.same([TooFew("units[0].lessons[0].items[0].options", 2)], errors(item('{"kind":"mcq","prompt":"p","options":["a"],"correct":0}')));
	}

	function testMultipleChoiceAnswerMustIndexAnOption() {
		Assert.same([OutOfRange("units[0].lessons[0].items[0].correct", 2, 1)], errors(item('{"kind":"mcq","prompt":"p","options":["a","b"],"correct":2}')));
		Assert.same([OutOfRange("units[0].lessons[0].items[0].correct", -1, 1)], errors(item('{"kind":"mcq","prompt":"p","options":["a","b"],"correct":-1}')));
	}

	function testAClozeNeedsAtLeastOneGap() {
		Assert.same([TooFew("units[0].lessons[0].items[0].gaps", 1)], errors(item('{"kind":"cloze","text":"t","gaps":[]}')));
	}

	function testEveryFaultIsReportedNotJustTheFirst() {
		var es = errors('{"units":[{"title":"U","lessons":[{"title":"L","items":[{"kind":"flashcard","front":"f"}]}]}]}');
		Assert.same([
			Missing("title"),
			Missing("topic"),
			Missing("units[0].lessons[0].items[0].back")
		], es, "a retry prompt is only useful if it lists everything wrong");
	}

	function testAFaultyItemInvalidatesTheWholeCourse() {
		var partial = '{"title":"T","topic":"t","units":[{"title":"U","lessons":[{"title":"L","items":['
			+ '{"kind":"flashcard","front":"f","back":"b"},{"kind":"flashcard","front":"f2"}]}]}]}';
		Assert.same(Failed([Missing("units[0].lessons[0].items[1].back")]), CourseSchema.parse(partial),
			"no partial tree may reach the content store");
	}

	/**
		Writing is how a validated course is kept on the device, so it must land back as
		the same tree — and byte-identically, since the stored form is what a future build
		re-reads. Anything the writer emitted that the parser rejects would be a course
		that cannot survive a reload.
	**/
	function testAWrittenCourseParsesBackUnchanged() {
		var original:Course = {
			title: "T",
			topic: "t",
			units: [
				{
					title: "U",
					lessons: [
						{
							title: "L",
							items: [
								Flashcard("2 + 2", "4"),
								Cloze("the \"gap\" is here", ["gap"]),
								MultipleChoice("p", ["a", "b"], 1),
								FreeRecall("p", "r")
							]
						}
					]
				}
			]
		};
		var written = CourseSchema.write(original);
		Assert.same(Ok(original), CourseSchema.parse(written));
		Assert.equals(written, CourseSchema.write(course(written)), "the stored form must be stable");
	}
}
