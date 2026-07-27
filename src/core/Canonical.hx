package core;

/** A value in canonical form. Deliberately smaller than JSON: no floats, no null. **/
enum Canon {
	CStr(v:String);
	CInt(v:Int);
	CBool(v:Bool);
	CList(v:Array<Canon>);
	CObj(v:Array<Field>);
}

typedef Field = {k:String, v:Canon};

/**
	Deterministic JSON, the only serialization a content address is ever taken over.

	`haxe.Json.stringify` preserves field declaration order, which makes it unfit for
	identity: two structurally identical nodes could serialize differently and so hash
	apart, siloing mastery that ought to accrue across courses. Here keys sort
	lexicographically and no whitespace is emitted, so structure alone decides the bytes.
**/
class Canonical {
	public static function write(c:Canon):String {
		return switch (c) {
			case CStr(v): quote(v);
			case CInt(v): Std.string(v);
			case CBool(v): v ? "true" : "false";
			case CList(v): "[" + [for (e in v) write(e)].join(",") + "]";
			case CObj(v):
				var sorted = v.copy();
				sorted.sort((a, b) -> a.k < b.k ? -1 : (a.k > b.k ? 1 : 0));
				"{" + [for (f in sorted) quote(f.k) + ":" + write(f.v)].join(",") + "}";
		}
	}

	/** JSON string escaping. Non-ASCII passes through; the hash reads UTF-8 bytes. **/
	static function quote(s:String):String {
		var b = new StringBuf();
		b.addChar('"'.code);
		for (i in 0...s.length) {
			var c = StringTools.fastCodeAt(s, i);
			switch (c) {
				case '"'.code: b.add("\\\"");
				case '\\'.code: b.add("\\\\");
				case 8: b.add("\\b");
				case 9: b.add("\\t");
				case 10: b.add("\\n");
				case 12: b.add("\\f");
				case 13: b.add("\\r");
				default:
					if (c < 0x20)
						b.add("\\u" + StringTools.hex(c, 4).toLowerCase());
					else
						b.addChar(c);
			}
		}
		b.addChar('"'.code);
		return b.toString();
	}
}
