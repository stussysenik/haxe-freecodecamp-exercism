import core.Canonical;
import core.Canonical.Canon;
import utest.Assert;
import utest.Test;

/**
	Canonical serialization is the substrate of identity: a content address is a hash of
	this output and nothing else. So these tests pin the exact bytes, not just round-trips.
**/
class CanonicalTest extends Test {
	function testObjectKeysSortRegardlessOfConstructionOrder() {
		var scrambled = CObj([{k: "title", v: CStr("b")}, {k: "kind", v: CStr("a")}]);
		var ordered = CObj([{k: "kind", v: CStr("a")}, {k: "title", v: CStr("b")}]);
		Assert.equals('{"kind":"a","title":"b"}', Canonical.write(scrambled));
		Assert.equals(Canonical.write(ordered), Canonical.write(scrambled));
	}

	function testScalarsAndContainersEmitNoWhitespace() {
		Assert.equals("[]", Canonical.write(CList([])));
		Assert.equals("{}", Canonical.write(CObj([])));
		Assert.equals('["a",1,true,false]', Canonical.write(CList([CStr("a"), CInt(1), CBool(true), CBool(false)])));
		Assert.equals("-42", Canonical.write(CInt(-42)));
	}

	function testNestingIsStructural() {
		var c = CObj([{k: "items", v: CList([CObj([{k: "n", v: CInt(1)}])])}]);
		Assert.equals('{"items":[{"n":1}]}', Canonical.write(c));
	}

	function testStringsEscapeJsonSyntaxAndControlCharacters() {
		Assert.equals('"say \\"hi\\""', Canonical.write(CStr('say "hi"')));
		Assert.equals('"a\\\\b"', Canonical.write(CStr("a\\b")));
		Assert.equals('"line\\nnext\\ttab"', Canonical.write(CStr("line\nnext\ttab")));
		Assert.equals('"\\u0001"', Canonical.write(CStr(String.fromCharCode(1))));
	}

	function testNonAsciiPassesThroughUnescaped() {
		Assert.equals('"café"', Canonical.write(CStr("café")));
	}
}
