import utest.Assert;
import utest.Test;

class ChromaTest extends Test {
	function testStylesheetIsMonochrome() {
		var css = sys.io.File.getContent("public/style.css");
		var found = Chroma.violations(css);
		Assert.equals("", found.join(", "), "public/style.css must contain zero chromatic color values");
	}

	function testDetectorCatchesHues() {
		Assert.same(["#ff0000"], Chroma.violations("a { color: #ff0000; }"));
		Assert.same(["rgb(255, 0, 0)"], Chroma.violations("a { color: rgb(255, 0, 0); }"));
		Assert.same(["hsl(210, 40%, 50%)"], Chroma.violations("a { color: hsl(210, 40%, 50%); }"));
		Assert.same(["crimson"], Chroma.violations("a { color: crimson; }"));
	}

	function testDetectorAllowsGrays() {
		Assert.same([], Chroma.violations("a { color: #111111; background: #fff; border-color: rgb(8 8 8); }"));
		Assert.same([], Chroma.violations("a { color: hsl(0, 0%, 50%); }"));
	}

	function testCommentsAreIgnored() {
		Assert.same([], Chroma.violations("/* never use #ff0000 or crimson */ a { color: #111; }"));
	}
}
