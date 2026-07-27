package app;

import app.Route;
import app.Store.Memory;
import core.Content;
import core.Event;
import core.Library;
import gen.Pipeline;
import js.Browser;
import js.Browser.document;
import js.html.Element;
import js.html.InputElement;

/**
	What the app is showing, and nothing else. Impossible combinations — working while
	showing an error, an outline with no course behind it — cannot be expressed.

	Every state except `Working` is what some route resolved to once its data arrived;
	`Working` is the one thing that happens between routes.
**/
enum State {
	Loading;
	Choosing(held:Array<Held>, topic:String, problem:Null<String>);
	Working(step:Int, total:Int);
	Outlining(hash:String, course:Null<Course>);
	Studying(hash:String, course:Null<Course>);
	Reviewing(summary:core.Stats.Summary);
}

/**
	Entry point and view layer: `UI = f(state)`. One render call rebuilds the root from
	immutable state; there is no partial update to keep in sync with anything.

	The address bar is the app's only navigation. Views are reached by setting the hash
	and letting `onhashchange` route it, so a deep link, a back button, and a link inside
	the app all take exactly the same path — there is no second way to arrive somewhere.

	Nothing is stored and no event is appended until a whole course has come back and
	passed the validator — a half-generated course would otherwise be sealed behind a
	permanent content address and studied as though it had been checked.
**/
class Main {
	static var store:Store = new Memory();
	static var state:State = Loading;

	/** Whatever the device refused to do, said plainly on every screen until reload. **/
	static var note:Null<String> = null;

	static function main() {
		render();
		Browser.window.onhashchange = _ -> go();
		Idb.open(reason -> {
			note = reason;
			render();
		}, opened -> {
			store = opened;
			go();
		});
	}

	static function set(next:State) {
		state = next;
		render();
	}

	static function visit(route:Route) {
		Browser.location.hash = Router.link(route);
	}

	// --- routing ------------------------------------------------------------

	/**
		Resolves the current address into a state, reading whatever that view needs. Each
		branch reads from the store rather than from anything held over from the last view,
		so a course opened by deep link and one opened by clicking through are the same
		course, loaded the same way.
	**/
	static function go() {
		switch (Router.parse(Browser.location.hash)) {
			case Home:
				store.log(entries -> set(Choosing(Library.of(entries), "", null)));
			case Outline(hash):
				store.course(hash, course -> set(Outlining(hash, course)));
			case Study(hash):
				store.course(hash, course -> set(Studying(hash, course)));
			case Stats:
				store.log(entries -> set(Reviewing(core.Stats.of(entries, Date.now().getTime(), -Date.now().getTimezoneOffset()))));
		}
	}

	// --- generating ---------------------------------------------------------

	static function generate(topic:String, held:Array<Held>) {
		var key = Config.key();
		if (key == null)
			return set(Choosing(held, topic, "Enter a Cerebras API key first."));
		if (StringTools.trim(topic) == "")
			return set(Choosing(held, "", "Type a topic to generate a course about."));

		set(Working(0, 0));
		Pipeline.generate({apiKey: key, model: Config.model()}, Http.send, topic, Pipeline.DEFAULT_SHAPE,
			(step, total) -> set(Working(step, total)), result -> switch (result) {
				case Generated(course):
					store.keep(course, hash -> store.append(Date.now().getTime(), CourseGenerated(topic, Config.model(), hash),
						() -> visit(Outline(hash))));
				case Stopped(error):
					set(Choosing(held, topic, Pipeline.explain(error)));
			});
	}

	// --- views --------------------------------------------------------------

	static function render() {
		var root = document.getElementById("app");
		root.innerHTML = "";
		if (note != null)
			root.appendChild(text("p", note, "problem"));
		switch (state) {
			case Loading: root.appendChild(text("p", "…"));
			case Choosing(held, topic, problem): home(root, held, topic, problem);
			case Working(step, total): working(root, step, total);
			case Outlining(hash, course): outlining(root, hash, course);
			case Studying(hash, course): studying(root, hash, course);
			case Reviewing(summary): stats(root, summary);
		}
	}

	static function home(root:Element, held:Array<Held>, topic:String, problem:Null<String>) {
		root.appendChild(text("h1", "study"));

		var form = document.createFormElement();
		form.appendChild(text("p", "Type a topic. A course is generated, checked against the schema, and kept on this device."));

		if (Config.key() == null) {
			var key = field("password", "Cerebras API key", "");
			form.appendChild(label("key", "Cerebras API key", key));
			form.appendChild(text("p", "Kept in this browser only. It is sent to Cerebras and nowhere else.", "aside"));
			form.appendChild(button(problem == null ? "save key" : "try again"));
			form.onsubmit = event -> {
				event.preventDefault();
				Config.setKey(key.value);
				set(Choosing(held, topic, null));
			};
		} else {
			var input = field("text", "e.g. the Krebs cycle", topic);
			form.appendChild(label("topic", "Topic", input));
			form.appendChild(button(problem == null ? "generate" : "try again"));
			form.onsubmit = event -> {
				event.preventDefault();
				generate(input.value, held);
			};
		}

		if (problem != null)
			form.appendChild(text("p", problem, "problem"));
		root.appendChild(form);

		if (held.length > 0) {
			root.appendChild(text("h2", "on this device"));
			var list = document.createUListElement();
			for (course in held) {
				var line = document.createLIElement();
				line.appendChild(link(course.topic, Outline(course.hash)));
				list.appendChild(line);
			}
			root.appendChild(list);
		}
		root.appendChild(link("stats", Stats));
	}

	static function working(root:Element, step:Int, total:Int) {
		root.appendChild(text("h1", "generating"));
		root.appendChild(text("p", total == 0 ? "Planning the outline…" : 'Writing lesson ${step + 1} of $total…'));
	}

	static function outlining(root:Element, hash:String, course:Null<Course>) {
		if (course == null) {
			root.appendChild(missing(hash));
			return;
		}

		root.appendChild(text("h1", course.title));
		root.appendChild(text("p", course.topic));
		for (unit in course.units) {
			root.appendChild(text("h2", unit.title));
			var list = document.createOListElement();
			for (lesson in unit.lessons) {
				var line = document.createLIElement();
				line.textContent = lesson.title;
				line.appendChild(text("span", count(lesson.items.length), "aside"));
				list.appendChild(line);
			}
			root.appendChild(list);
		}
		root.appendChild(link("new topic", Home));
	}

	/** Task 4.2 builds the session here. The route exists so the skeleton is walkable. **/
	static function studying(root:Element, hash:String, course:Null<Course>) {
		if (course == null) {
			root.appendChild(missing(hash));
			return;
		}
		root.appendChild(text("h1", course.title));
		root.appendChild(text("p", "The study session is not built yet."));
		root.appendChild(link("outline", Outline(hash)));
	}

	/** Task 4.3 adds the heatmap and export/import; the numbers are already a fold. **/
	static function stats(root:Element, summary:core.Stats.Summary) {
		root.appendChild(text("h1", "stats"));
		root.appendChild(text("p", summary.reviews == 1 ? "1 review" : '${summary.reviews} reviews'));
		root.appendChild(text("p", summary.streak == 1 ? "1 day streak" : '${summary.streak} day streak'));
		root.appendChild(link("home", Home));
	}

	// --- elements -----------------------------------------------------------

	static function missing(hash:String):Element {
		var p = text("p", "That course is not on this device.");
		p.appendChild(link(" start one", Home));
		return p;
	}

	static function count(items:Int):String {
		return items == 1 ? " 1 item" : ' $items items';
	}

	static function text(tag:String, content:String, ?className:String):Element {
		var element = document.createElement(tag);
		element.textContent = content;
		if (className != null)
			element.className = className;
		return element;
	}

	/** A real anchor, so the browser's own history and back button do the navigating. **/
	static function link(caption:String, route:Route):Element {
		var element = document.createAnchorElement();
		element.textContent = caption;
		element.href = Router.link(route);
		return element;
	}

	static function field(type:String, placeholder:String, value:String):InputElement {
		var input = document.createInputElement();
		input.type = type;
		input.placeholder = placeholder;
		input.value = value;
		input.autofocus = true;
		return input;
	}

	static function label(id:String, caption:String, input:InputElement):Element {
		input.id = id;
		var element = document.createLabelElement();
		element.htmlFor = id;
		element.textContent = caption;
		element.appendChild(input);
		return element;
	}

	static function button(caption:String):js.html.ButtonElement {
		var element = document.createButtonElement();
		element.textContent = caption;
		return element;
	}
}
