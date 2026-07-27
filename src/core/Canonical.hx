package core;

/** A value in canonical form. Deliberately smaller than JSON: no null, no objects as keys. **/
enum Canon {
	CStr(v:String);
	CInt(v:Int);

	/** A quantity too large for `Int`, such as an epoch-millisecond timestamp. **/
	CNum(v:Float);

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
			case CNum(v): number(v);
			case CBool(v): v ? "true" : "false";
			case CList(v): "[" + [for (e in v) write(e)].join(",") + "]";
			case CObj(v):
				var sorted = v.copy();
				sorted.sort((a, b) -> a.k < b.k ? -1 : (a.k > b.k ? 1 : 0));
				"{" + [for (f in sorted) quote(f.k) + ":" + write(f.v)].join(",") + "}";
		}
	}

	/** Largest integer a Float represents exactly (2^53). **/
	static inline final EXACT = 9007199254740992.0;

	/**
		Integral values print as plain digits. `Std.string` cannot be trusted here — the
		interpreter renders an epoch-millisecond timestamp as `1.7536608e+12` while JS
		renders `1753660800000` — and targets must not disagree, since the same log
		exported from the browser and from the test runner has to be the same bytes.
	**/
	static function number(v:Float):String {
		if (Math.isFinite(v) && v == Math.ffloor(v) && Math.abs(v) < EXACT)
			return haxe.Int64.toStr(haxe.Int64.fromFloat(v));
		return Std.string(v);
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
