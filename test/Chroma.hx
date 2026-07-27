/**
	Detects chromatic (hued) color values in a stylesheet. Monochrome essentialism is a
	spec invariant, so it gets a test rather than a review habit: every color value must
	have equal RGB channels (or zero saturation).
**/
class Chroma {
	static final NAMED = [
		"red", "green", "blue", "yellow", "orange", "purple", "pink", "brown", "cyan",
		"magenta", "teal", "navy", "olive", "maroon", "lime", "aqua", "fuchsia", "gold",
		"coral", "crimson", "indigo", "violet", "salmon", "khaki", "plum", "beige",
		"turquoise", "lavender", "tomato", "orchid", "tan", "silver"
	];

	public static function violations(css:String):Array<String> {
		var s = stripComments(css);
		var out = [];
		for (hex in matches(s, ~/#([0-9a-fA-F]{3,8})\b/))
			if (!hexIsGray(hex))
				out.push("#" + hex);
		for (args in matches(s, ~/rgba?\(([^)]*)\)/))
			if (!channelsEqual(args))
				out.push("rgb(" + args + ")");
		for (args in matches(s, ~/hsla?\(([^)]*)\)/))
			if (!saturationIsZero(args))
				out.push("hsl(" + args + ")");
		for (name in NAMED)
			if (new EReg("\\b" + name + "\\b", "i").match(s))
				out.push(name);
		return out;
	}

	static function stripComments(css:String):String {
		return ~/\/\*[\s\S]*?\*\//g.replace(css, "");
	}

	/** All capture-group-1 matches, since EReg has no global iterator. **/
	static function matches(s:String, r:EReg):Array<String> {
		var out = [];
		var pos = 0;
		while (pos < s.length && r.matchSub(s, pos)) {
			out.push(r.matched(1));
			var p = r.matchedPos();
			pos = p.pos + (p.len > 0 ? p.len : 1);
		}
		return out;
	}

	static function hexIsGray(hex:String):Bool {
		var ch = switch (hex.length) {
			case 3, 4: [for (i in 0...3) hex.charAt(i) + hex.charAt(i)];
			case 6, 8: [for (i in 0...3) hex.substr(i * 2, 2)];
			default: return true; // malformed length: not a color literal
		}
		return ch[0].toLowerCase() == ch[1].toLowerCase() && ch[1].toLowerCase() == ch[2].toLowerCase();
	}

	static function components(args:String):Array<String> {
		var raw = ~/[,\/]/g.replace(args, " ").split(" ");
		return [for (t in raw) if (StringTools.trim(t) != "") StringTools.trim(t)];
	}

	static function channelsEqual(args:String):Bool {
		var c = components(args);
		if (c.length < 3)
			return true; // var()/relative syntax: nothing literal to judge
		return c[0] == c[1] && c[1] == c[2];
	}

	static function saturationIsZero(args:String):Bool {
		var c = components(args);
		if (c.length < 2)
			return true;
		return Std.parseFloat(StringTools.replace(c[1], "%", "")) == 0;
	}
}
