import core.Event;
import core.EventLog;
import utest.Assert;
import utest.Test;

/**
	The log is the app's only durable original (`CONTEXT.md` — Event Log): export and
	reimport must lose nothing, including events written by a build we are not.
**/
class EventLogTest extends Test {
	static function entry(at:Float, e:Event):Entry {
		return {at: at, event: e};
	}

	static final SAMPLE:Array<Entry> = [
		entry(1000, CourseGenerated("monads", "llama-3.3-70b", "abc123")),
		entry(2000, SessionStarted("s1")),
		entry(3000, ItemPresented("s1", "item-hash")),
		entry(4000, AnswerSubmitted("s1", "item-hash", "4", Good)),
		entry(5000, SessionEnded("s1"))
	];

	function testEveryEventTypeSurvivesARoundTrip() {
		Assert.same(SAMPLE, EventLog.decode(EventLog.encode(SAMPLE)));
	}

	function testEveryGradeSurvivesARoundTrip() {
		for (g in [Again, Good, Easy]) {
			var one = [entry(1, AnswerSubmitted("s", "h", "r", g))];
			Assert.same(one, EventLog.decode(EventLog.encode(one)));
		}
	}

	function testEncodingIsOneCanonicalLinePerEvent() {
		var line = EventLog.encode([entry(7, SessionStarted("s1"))]);
		Assert.equals('{"at":7,"session":"s1","type":"sessionStarted","v":1}\n', line);
	}

	function testEncodingIsStableAcrossRuns() {
		Assert.equals(EventLog.encode(SAMPLE), EventLog.encode(SAMPLE));
	}

	function testReEncodingIsIdempotent() {
		var once = EventLog.encode(SAMPLE);
		Assert.equals(once, EventLog.encode(EventLog.decode(once)));
	}

	function testUnknownEventTypeIsPreservedVerbatim() {
		var raw = '{"at":9,"type":"itemSkipped","session":"s1","v":1}';
		var decoded = EventLog.decode(raw + "\n");
		Assert.same([entry(9, Unknown(raw))], decoded);
		Assert.equals(raw + "\n", EventLog.encode(decoded), "an unreadable event must survive export");
	}

	function testRetiredGradeIsPreservedRatherThanRejected() {
		var raw = '{"at":9,"grade":"hard","itemHash":"h","response":"r","session":"s1","type":"answerSubmitted","v":1}';
		var decoded = EventLog.decode(raw + "\n");
		Assert.same([entry(9, Unknown(raw))], decoded);
		Assert.equals(raw + "\n", EventLog.encode(decoded), "a grade this build dropped must still export");
	}

	function testFutureVersionIsPreservedVerbatim() {
		var raw = '{"at":9,"session":"s1","type":"sessionStarted","v":2}';
		var decoded = EventLog.decode(raw + "\n");
		Assert.same([entry(9, Unknown(raw))], decoded);
		Assert.equals(raw + "\n", EventLog.encode(decoded));
	}

	function testUnknownEventsKeepTheirPlaceAmongKnownOnes() {
		var mixed = EventLog.encode([entry(1, SessionStarted("s1"))])
			+ '{"at":2,"type":"itemSkipped","v":1}' + "\n"
			+ EventLog.encode([entry(3, SessionEnded("s1"))]);
		var decoded = EventLog.decode(mixed);
		Assert.equals(3, decoded.length);
		Assert.same(SessionStarted("s1"), decoded[0].event);
		Assert.same(Unknown('{"at":2,"type":"itemSkipped","v":1}'), decoded[1].event);
		Assert.same(SessionEnded("s1"), decoded[2].event);
	}

	function testBlankLinesAndMissingTrailingNewlineAreTolerated() {
		var one = EventLog.encode([entry(1, SessionStarted("s1"))]);
		Assert.equals(1, EventLog.decode("\n" + one + "\n\n").length);
		Assert.equals(1, EventLog.decode(StringTools.trim(one)).length);
	}

	function testEmptyLogRoundTrips() {
		Assert.equals("", EventLog.encode([]));
		Assert.same([], EventLog.decode(""));
	}

	function testMalformedLineIsSurfacedNotSwallowed() {
		var err = null;
		try
			EventLog.decode("not json at all\n")
		catch (e:EventError)
			err = e;
		Assert.same(NotJson(1, "not json at all"), err);
	}

	function testEventMissingARequiredFieldIsSurfaced() {
		var err = null;
		try
			EventLog.decode('{"at":1,"type":"sessionStarted","v":1}\n')
		catch (e:EventError)
			err = e;
		Assert.same(MissingField(1, "session"), err);
	}

	function testEnvelopeMissingItsTypeIsSurfaced() {
		var err = null;
		try
			EventLog.decode('{"at":1,"v":1}\n')
		catch (e:EventError)
			err = e;
		Assert.same(MissingField(1, "type"), err);
	}
}
