import core.Bundle;
import core.Content;
import core.ContentHash;
import core.Event;
import core.EventLog;
import core.Session;
import core.Stats;
import gen.CourseSchema;
import utest.Assert;
import utest.Test;

/**
	An export is a backup or it is nothing (`CONTEXT.md` — Event Log). The load-bearing
	test is the last one: a fresh device that has seen only the file must answer every
	question — what was studied, what is due next — exactly as the device that wrote it.

	The courses go through the real validator on the way back in, so an export is held to
	the same standard as a generation: nothing enters the content store unchecked.
**/
class BundleTest extends Test {
	static inline final DAY = 86400000.0;
	static inline final T0 = 1753660800000.0;

	static final COURSE:Course = {
		title: "Cells",
		topic: "cells",
		units: [
			{
				title: "One",
				lessons: [
					{
						title: "First",
						items: [MultipleChoice("2 + 2", ["3", "4"], 1), Flashcard("ATP", "adenosine triphosphate")]
					}
				]
			}
		]
	};

	static final OTHER:Course = {title: "Monads", topic: "monads", units: [{title: "One", lessons: [{title: "First", items: [Flashcard("bind", ">>=")]}]}]};

	/** What the app injects: the schema is the only way a course gets in, here as there. **/
	static function parse(json:String):Course {
		return switch (CourseSchema.parse(json)) {
			case Ok(course): course;
			case Failed(errors): throw errors;
		}
	}

	static function log():Array<Entry> {
		var cards = Session.cards(COURSE);
		return [
			{at: T0, event: CourseGenerated("cells", "llama-3.3-70b", ContentHash.ofCourse(COURSE))},
			{at: T0 + 1, event: SessionStarted("s1")},
			{at: T0 + 2, event: ItemPresented("s1", cards[0].hash)},
			{at: T0 + 3, event: AnswerSubmitted("s1", cards[0].hash, "4", Good)},
			{at: T0 + 4, event: ItemPresented("s1", cards[1].hash)},
			{at: T0 + 5, event: AnswerSubmitted("s1", cards[1].hash, "atp", Again)},
			{at: T0 + 6, event: SessionEnded("s1")}
		];
	}

	static function reread(courses:Array<Course>, entries:Array<Entry>):Cargo {
		return Bundle.read(Bundle.write(courses, entries, CourseSchema.write), parse);
	}

	function testCoursesAndEventsBothSurviveTheRoundTrip() {
		var back = reread([COURSE, OTHER], log());
		Assert.same([COURSE, OTHER], back.courses);
		Assert.same(log(), back.entries);
	}

	function testAnEmptyBundleIsAnEmptyFile() {
		Assert.equals("", Bundle.write([], [], CourseSchema.write));
		var back = Bundle.read("", parse);
		Assert.same([], back.courses);
		Assert.same([], back.entries);
	}

	function testALogWithoutCoursesStillReadsAsALog() {
		// A bundle carrying only events is exactly what `EventLog` writes.
		Assert.equals(EventLog.encode(log()), Bundle.write([], log(), CourseSchema.write));
	}

	function testCourseAndEventLinesMayBeInterleaved() {
		var mixed = Bundle.write([COURSE], [], CourseSchema.write) + EventLog.encode(log()) + Bundle.write([OTHER], [], CourseSchema.write);
		var back = Bundle.read(mixed, parse);
		Assert.same([COURSE, OTHER], back.courses);
		Assert.same(log(), back.entries);
	}

	function testWritingIsStableSoAnExportIsDiffable() {
		Assert.equals(Bundle.write([COURSE], log(), CourseSchema.write), Bundle.write([COURSE], log(), CourseSchema.write));
	}

	function testEventsThisBuildCannotReadStillCrossTheFile() {
		var raw = '{"at":9,"type":"itemSkipped","v":1}';
		var back = reread([COURSE], [{at: 9, event: Unknown(raw)}]);
		Assert.same([{at: 9.0, event: Unknown(raw)}], back.entries);
	}

	function testAMalformedLineIsSurfacedAtItsPlaceInTheFile() {
		// Course lines do not shift the numbering an error report has to name.
		var file = Bundle.write([COURSE], [], CourseSchema.write) + "not json at all\n";
		var err:EventError = null;
		var expected:EventError = NotJson(2, "not json at all");
		try
			Bundle.read(file, parse)
		catch (e:EventError)
			err = e;
		Assert.same(expected, err);
	}

	function testACourseThatWouldNotHaveBeenAcceptedIsNotAccepted() {
		var file = '{"course":{"title":"","topic":"x","units":[]},"kind":"course","v":1}\n';
		var errors:Dynamic = null;
		try
			Bundle.read(file, parse)
		catch (e:Dynamic)
			errors = e;
		Assert.notNull(errors, "an import is a generation as far as the schema is concerned");
	}

	function testAFreshDeviceAnswersExactlyAsTheOneThatExported() {
		var now = T0 + DAY;
		var back = reread([COURSE], log());
		var imported = EventLog.merge([], back.entries);

		Assert.same(Stats.of(log(), now), Stats.of(imported, now), "the numbers must survive the file");
		Assert.same([for (c in Session.queue(log(), COURSE, now)) c.hash], [for (c in Session.queue(imported, back.courses[0], now)) c.hash],
			"and so must what is due next");
		Assert.equals(ContentHash.ofCourse(COURSE), ContentHash.ofCourse(back.courses[0]), "a course keeps its address across devices");
	}
}
