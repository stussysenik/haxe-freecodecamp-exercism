package app;

/**
	Where the app is, as a value.

	The fragment is the whole of the location — no history state, no server routes — so
	every view is reachable by URL, the back button works without being written, and the
	same static files serve from any path.
**/
enum Route {
	Home;
	Outline(hash:String);
	Study(hash:String);
	Stats;
}

/**
	Parsing is total: every string is some route, unreadable ones being `Home`. A URL
	arrives from outside — a stale bookmark, a hand-typed address, a link from a device
	that has since been wiped — and the app has one place to land when it means nothing.

	Pure on purpose. Nothing here touches `location`, so the address bar is read once in
	`Main` and every rule about addresses is tested on the `interp` target.
**/
class Router {
	public static function parse(fragment:String):Route {
		var path = fragment;
		if (StringTools.startsWith(path, "#"))
			path = path.substr(1);
		var parts = path.split("/").filter(p -> p != "");
		return switch (parts) {
			case ["course", hash]: Outline(hash);
			case ["study", hash]: Study(hash);
			case ["stats"]: Stats;
			default: Home;
		}
	}

	public static function link(route:Route):String {
		return switch (route) {
			case Home: "#/";
			case Outline(hash): "#/course/" + hash;
			case Study(hash): "#/study/" + hash;
			case Stats: "#/stats";
		}
	}
}
