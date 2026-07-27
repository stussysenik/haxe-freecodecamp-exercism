package core;

import core.Canonical.Canon;
import core.Content;

/**
	Content addressing: a node's identity is the SHA-256 of its canonical serialization.

	The tree is hashed as a Merkle tree — a parent serializes its children's *addresses*,
	not their content. Two consequences the app depends on: an identical item generated
	for two different courses collapses to one address, so mastery accrues across courses;
	and editing any leaf necessarily changes every address above it.

	Each canonical form carries a `kind` tag so nodes of different shapes can never
	collide, however similar their fields.
**/
class ContentHash {
	public static function of(c:Canon):String {
		return haxe.crypto.Sha256.encode(Canonical.write(c));
	}

	public static function ofItem(i:Item):String {
		return of(canonItem(i));
	}

	public static function ofLesson(l:Lesson):String {
		return of(CObj([
			{k: "kind", v: CStr("lesson")},
			{k: "title", v: CStr(l.title)},
			{k: "items", v: CList([for (i in l.items) CStr(ofItem(i))])}
		]));
	}

	public static function ofUnit(u:Unit):String {
		return of(CObj([
			{k: "kind", v: CStr("unit")},
			{k: "title", v: CStr(u.title)},
			{k: "lessons", v: CList([for (l in u.lessons) CStr(ofLesson(l))])}
		]));
	}

	public static function ofCourse(c:Course):String {
		return of(CObj([
			{k: "kind", v: CStr("course")},
			{k: "title", v: CStr(c.title)},
			{k: "topic", v: CStr(c.topic)},
			{k: "units", v: CList([for (u in c.units) CStr(ofUnit(u))])}
		]));
	}

	static function canonItem(i:Item):Canon {
		return switch (i) {
			case Flashcard(front, back):
				CObj([{k: "kind", v: CStr("flashcard")}, {k: "front", v: CStr(front)}, {k: "back", v: CStr(back)}]);
			case Cloze(text, gaps):
				CObj([
					{k: "kind", v: CStr("cloze")},
					{k: "text", v: CStr(text)},
					{k: "gaps", v: CList([for (g in gaps) CStr(g)])}
				]);
			case MultipleChoice(prompt, options, correct):
				CObj([
					{k: "kind", v: CStr("mcq")},
					{k: "prompt", v: CStr(prompt)},
					{k: "options", v: CList([for (o in options) CStr(o)])},
					{k: "correct", v: CInt(correct)}
				]);
			case FreeRecall(prompt, rubric):
				CObj([{k: "kind", v: CStr("freeRecall")}, {k: "prompt", v: CStr(prompt)}, {k: "rubric", v: CStr(rubric)}]);
		}
	}
}
