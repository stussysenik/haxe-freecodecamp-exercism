import utest.Assert;
import utest.Test;

/**
	The shell the service worker installs must be the shell that exists.

	A missing entry is the one PWA defect that never shows up in development: everything
	works while the network is there, and the app fails to open on the day it is needed
	without one. So the list is checked against the directory rather than trusted, the
	same way the stylesheet is checked for color rather than trusted.
**/
class ShellTest extends Test {
	static final PUBLIC = "public";

	/** Everything shipped, except the worker itself. **/
	static function assets():Array<String> {
		var found = [
			for (name in sys.FileSystem.readDirectory(PUBLIC))
				if (!sys.FileSystem.isDirectory('$PUBLIC/$name') && name != "sw.js" && name.charAt(0) != ".")
					name
		];
		found.sort(Reflect.compare);
		return found;
	}

	/**
		The names between `PRECACHE = [` and `]`, read literally — an entry naming a file
		that no longer exists must fail this test, not be quietly dropped, because that is
		exactly the entry that makes `cache.addAll` reject and the install fail whole.
	**/
	static function precached():Array<String> {
		var source = sys.io.File.getContent('$PUBLIC/sw.js');
		var open = source.indexOf("PRECACHE = [");
		Assert.isTrue(open >= 0, "sw.js must declare PRECACHE");
		var body = source.substring(open, source.indexOf("]", open));
		var quoted = ~/"([^"]+)"/;
		var names = [];
		while (quoted.match(body)) {
			names.push(quoted.matched(1));
			body = quoted.matchedRight();
		}
		return names;
	}

	function testPrecacheListsEveryAsset() {
		Assert.same(assets(), precached(), "run tools/precache.sh — public/sw.js is stale");
	}

	function testVersionIsStamped() {
		var source = sys.io.File.getContent('$PUBLIC/sw.js');
		Assert.isTrue(~/const VERSION = "study-[0-9a-f]{12}";/.match(source), "sw.js must stamp a content-derived VERSION");
	}

	function testShellIsInstallable() {
		var manifest = haxe.Json.parse(sys.io.File.getContent('$PUBLIC/manifest.webmanifest'));
		Assert.equals("standalone", manifest.display);
		Assert.equals(".", manifest.start_url);
		var sizes = [for (icon in (manifest.icons : Array<Dynamic>)) icon.src];
		Assert.isTrue(sizes.indexOf("icon-512.png") >= 0, "a 512px icon is what installers ask for");

		var page = sys.io.File.getContent('$PUBLIC/index.html');
		for (needed in ['rel="manifest"', 'rel="apple-touch-icon"', "apple-mobile-web-app-capable"])
			Assert.isTrue(page.indexOf(needed) >= 0, 'index.html must carry $needed');
	}
}
