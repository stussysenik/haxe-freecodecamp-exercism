import utest.Assert;
import utest.Test;

/** Proves the build/test wiring itself: the shell loads the compiled app and styles. **/
class ScaffoldTest extends Test {
	function testIndexLoadsBuildArtifacts() {
		var html = sys.io.File.getContent("public/index.html");
		Assert.stringContains('src="app.js"', html);
		Assert.stringContains('href="style.css"', html);
	}
}
