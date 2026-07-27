package app;

import core.Content;
import core.Event;
import app.Store.Memory;
import gen.Pipeline;
import js.Browser.document;
import js.html.Element;
import js.html.InputElement;

/**
	What the app is doing, and nothing else. Impossible combinations — working while
	showing an error, an outline with no course behind it — cannot be expressed.
**/
enum State {
	Asking(topic:String, problem:Null<String>);
	Working(step:Int, total:Int);
	Showing(hash:String);
}

/**
	Entry point and view layer: `UI = f(state)`. One render call rebuilds the root from
	immutable state; there is no partial update to keep in sync with anything.

	Nothing is stored and no event is appended until a whole course has come back and
	passed the validator — a half-generated course would otherwise be sealed behind a
	permanent content address and studied as though it had been checked.
**/
class Main {
	static final store:Store = new Memory();
	static var state:State = Asking("", null);

	static function main() {
		render();
	}

	static function set(next:State) {
		state = next;
		render();
	}

	// --- generating ---------------------------------------------------------

	static function generate(topic:String) {
		var key = Config.key();
		if (key == null)
			return set(Asking(topic, "Enter a Cerebras API key first."));
		if (StringTools.trim(topic) == "")
			return set(Asking("", "Type a topic to generate a course about."));

		set(Working(0, 0));
		Pipeline.generate({apiKey: key, model: Config.model()}, Http.send, topic, Pipeline.DEFAULT_SHAPE,
			(step, total) -> set(Working(step, total)), result -> switch (result) {
				case Generated(course):
					var hash = store.keep(course);
					store.append(Date.now().getTime(), CourseGenerated(topic, Config.model(), hash));
					set(Showing(hash));
				case Stopped(error):
					set(Asking(topic, Pipeline.explain(error)));
			});
	}

	// --- views --------------------------------------------------------------

	static function render() {
		var root = document.getElementById("app");
		root.innerHTML = "";
		switch (state) {
			case Asking(topic, problem): asking(root, topic, problem);
			case Working(step, total): working(root, step, total);
			case Showing(hash): showing(root, hash);
		}
	}

	static function asking(root:Element, topic:String, problem:Null<String>) {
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
				set(Asking(topic, null));
			};
		} else {
			var input = field("text", "e.g. the Krebs cycle", topic);
			form.appendChild(label("topic", "Topic", input));
			form.appendChild(button(problem == null ? "generate" : "try again"));
			form.onsubmit = event -> {
				event.preventDefault();
				generate(input.value);
			};
		}

		if (problem != null)
			form.appendChild(text("p", problem, "problem"));
		root.appendChild(form);
	}

	static function working(root:Element, step:Int, total:Int) {
		root.appendChild(text("h1", "generating"));
		root.appendChild(text("p", total == 0 ? "Planning the outline…" : 'Writing lesson ${step + 1} of $total…'));
	}

	static function showing(root:Element, hash:String) {
		var course = store.course(hash);
		if (course == null) {
			root.appendChild(text("p", "That course is not on this device."));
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

		var again = button("new topic");
		again.type = "button";
		again.onclick = _ -> set(Asking("", null));
		root.appendChild(again);
	}

	// --- elements -----------------------------------------------------------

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
