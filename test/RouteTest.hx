import app.Route;
import utest.Assert;
import utest.Test;

/**
	The fragment is the whole of the app's location, so these are the only addresses that
	exist. Parsing is total — every string is some route — because a URL arrives from the
	outside world and an unreadable one must land somewhere, not fail.
**/
class RouteTest extends Test {
	static inline final HASH = "5f2b";

	function testTheRootIsHome() {
		Assert.same(Home, Router.parse(""));
		Assert.same(Home, Router.parse("#"));
		Assert.same(Home, Router.parse("#/"));
	}

	function testACourseHashRouteOpensThatOutline() {
		Assert.same(Outline(HASH), Router.parse("#/course/" + HASH));
	}

	function testStudyAndStatsHaveTheirOwnAddresses() {
		Assert.same(Study(HASH), Router.parse("#/study/" + HASH));
		Assert.same(Stats, Router.parse("#/stats"));
	}

	function testEveryRouteRoundTripsThroughItsLink() {
		for (route in [Home, Outline(HASH), Study(HASH), Stats])
			Assert.same(route, Router.parse(Router.link(route)), "link and parse must be inverses");
	}

	function testAnUnreadableAddressLandsHome() {
		Assert.same(Home, Router.parse("#/nowhere"));
		Assert.same(Home, Router.parse("#/course"), "a course route without a course is not a course route");
		Assert.same(Home, Router.parse("#/course/"));
		Assert.same(Home, Router.parse("#/stats/extra"));
	}

	function testTheLeadingHashIsOptional() {
		// `location.hash` carries the `#`; a hand-written link may not.
		Assert.same(Outline(HASH), Router.parse("/course/" + HASH));
	}
}
