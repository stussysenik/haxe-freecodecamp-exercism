import core.Canonical.Canon;
import core.Content;
import core.ContentHash;
import utest.Assert;
import utest.Test;

/**
	Content addressing is what lets mastery accrue across courses (`CONTEXT.md` — Content
	Address): identity must be structural, stable, and sensitive to every nested change.
**/
class ContentHashTest extends Test {
	static function card(front:String, back:String):Item {
		return Flashcard(front, back);
	}

	static function lesson(title:String, items:Array<Item>):Lesson {
		return {title: title, items: items};
	}

	function testHashingIsDeterministic() {
		var h = ContentHash.ofItem(card("2 + 2", "4"));
		Assert.equals(h, ContentHash.ofItem(card("2 + 2", "4")));
		Assert.equals(64, h.length, "sha-256 hex digest");
	}

	function testIdenticalItemsBuiltSeparatelyShareOneAddress() {
		Assert.equals(ContentHash.ofItem(card("a", "b")), ContentHash.ofItem(card("a", "b")));
	}

	function testDifferentContentAddressesDifferently() {
		Assert.notEquals(ContentHash.ofItem(card("a", "b")), ContentHash.ofItem(card("a", "c")));
		Assert.notEquals(ContentHash.ofItem(card("a", "b")), ContentHash.ofItem(card("b", "a")));
	}

	function testItemKindIsPartOfIdentity() {
		Assert.notEquals(ContentHash.ofItem(Flashcard("q", "a")), ContentHash.ofItem(FreeRecall("q", "a")));
	}

	function testFieldsCannotBeSmearedTogether() {
		Assert.notEquals(ContentHash.ofItem(card("ab", "c")), ContentHash.ofItem(card("a", "bc")));
	}

	function testOptionOrderMattersForMultipleChoice() {
		var a = MultipleChoice("pick", ["x", "y"], 0);
		var b = MultipleChoice("pick", ["y", "x"], 0);
		Assert.notEquals(ContentHash.ofItem(a), ContentHash.ofItem(b));
	}

	function testLessonAddressFollowsItsItems() {
		var base = lesson("Arithmetic", [card("2 + 2", "4")]);
		var same = lesson("Arithmetic", [card("2 + 2", "4")]);
		var edited = lesson("Arithmetic", [card("2 + 2", "5")]);
		Assert.equals(ContentHash.ofLesson(base), ContentHash.ofLesson(same));
		Assert.notEquals(ContentHash.ofLesson(base), ContentHash.ofLesson(edited));
	}

	function testDeepEditPropagatesToTheCourseAddress() {
		var build = function(back:String):Course {
			return {
				title: "Maths",
				topic: "maths",
				units: [{title: "Basics", lessons: [lesson("Arithmetic", [card("2 + 2", back)])]}]
			};
		};
		Assert.notEquals(ContentHash.ofCourse(build("4")), ContentHash.ofCourse(build("5")));
		Assert.equals(ContentHash.ofCourse(build("4")), ContentHash.ofCourse(build("4")));
	}

	function testSharedLessonKeepsOneAddressAcrossCourses() {
		var shared = lesson("Arithmetic", [card("2 + 2", "4")]);
		var maths:Course = {title: "Maths", topic: "maths", units: [{title: "A", lessons: [shared]}]};
		var physics:Course = {title: "Physics", topic: "physics", units: [{title: "B", lessons: [shared]}]};
		Assert.equals(ContentHash.ofLesson(maths.units[0].lessons[0]), ContentHash.ofLesson(physics.units[0].lessons[0]));
		Assert.notEquals(ContentHash.ofCourse(maths), ContentHash.ofCourse(physics));
	}

	function testAddressesAreMerkleOverChildAddressesNotRawContent() {
		var l = lesson("Arithmetic", [card("2 + 2", "4")]);
		var expected = ContentHash.of(CObj([
			{k: "kind", v: CStr("lesson")},
			{k: "title", v: CStr("Arithmetic")},
			{k: "items", v: CList([CStr(ContentHash.ofItem(card("2 + 2", "4")))])}
		]));
		Assert.equals(expected, ContentHash.ofLesson(l));
	}

	/** Pins the canonical form itself: a silent change here would rewrite every address. **/
	function testKnownAddressIsStable() {
		Assert.equals(
			haxe.crypto.Sha256.encode('{"back":"4","front":"2 + 2","kind":"flashcard"}'),
			ContentHash.ofItem(card("2 + 2", "4"))
		);
	}
}
