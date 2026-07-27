package app;

import js.Browser.document;

/**
	Entry point. The view layer is `UI = f(state)`: one render call over immutable
	state. Until the core model exists (tasks 2.x), state is the empty course list.
**/
class Main {
	static function main() {
		render(document.getElementById("app"));
	}

	static function render(root:js.html.Element) {
		root.innerHTML = "";
		var h1 = document.createElement("h1");
		h1.textContent = "no courses yet";
		var p = document.createElement("p");
		p.textContent = "Type a topic to generate one.";
		root.appendChild(h1);
		root.appendChild(p);
	}
}
