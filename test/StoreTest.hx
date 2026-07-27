import app.Store;
import core.Content;
import core.ContentHash;
import core.Event;
import utest.Assert;
import utest.Test;

/**
	The contract every store answers to, exercised on the adapter that can be run here.
	`Idb` is the same shape over IndexedDB and must satisfy exactly these promises — this
	file is what "behind the same seam" means in task 4.1.
**/
class StoreTest extends Test {
	static inline final T0 = 1753660800000.0;

	static function course(title:String):Course {
		return {title: title, topic: "t", units: [{title: "U", lessons: [{title: "L", items: [Flashcard("f", "b")]}]}]};
	}

	var store:Store;

	public function setup() {
		store = new Memory();
	}

	function testACourseComesBackUnderItsOwnAddress() {
		var c = course("T");
		store.keep(c, hash -> {
			Assert.equals(ContentHash.ofCourse(c), hash);
			store.course(hash, held -> Assert.same(c, held));
		});
	}

	function testKeepingTheSameCourseTwiceIsOneCourse() {
		var first = null;
		store.keep(course("T"), h -> first = h);
		store.keep(course("T"), second -> Assert.equals(first, second, "content addressing makes a duplicate a no-op"));
	}

	function testACourseThatIsNotHereIsNull() {
		store.course("never-generated", held -> Assert.isNull(held));
	}

	function testTheLogKeepsWhatWasAppendedInOrder() {
		store.append(T0, SessionStarted("s1"), () -> {});
		store.append(T0 + 1, AnswerSubmitted("s1", "item", "yes", Good), () -> {});
		store.append(T0 + 2, SessionEnded("s1"), () -> {});
		store.log(entries -> {
			Assert.equals(3, entries.length);
			Assert.same({at: T0, event: SessionStarted("s1")}, entries[0]);
			Assert.same({at: T0 + 2, event: SessionEnded("s1")}, entries[2]);
		});
	}

	function testReadingTheLogCannotDisturbIt() {
		store.append(T0, SessionStarted("s1"), () -> {});
		store.log(entries -> entries.pop());
		store.log(entries -> Assert.equals(1, entries.length, "history is not handed out by reference"));
	}
}
