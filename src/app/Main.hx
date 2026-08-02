package app;

import app.Route;
import app.Store.Memory;
import core.Bundle;
import core.Content;
import core.Event;
import core.EventLog;
import core.Library;
import core.Session;
import core.Stats.Summary;
import gen.CourseSchema;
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
	Studying(sitting:Sitting);
	/** A session is not open: either nothing was due (`null`) or this many were reviewed. **/
	Resting(hash:String, reviewed:Null<Int>);
	Reviewing(summary:Summary, said:Null<Said>);
}

/** What came of the last import — stated either way, since an import that changed nothing looks exactly like one that was never read. **/
enum Said {
	Added(events:Int, courses:Int);
	Refused(why:String);
}

/**
	Where a session has got to. The queue is settled when the session starts, so what is
	asked cannot drift as answers are appended underneath it.
**/
typedef Sitting = {
	final hash:String;
	final session:String;
	final cards:Array<Card>;
	final at:Int;
	final phase:Phase;
};

/**
	How far the current card has got. Each case carries what the learner did, because
	feedback is a rendering of that answer and of nothing else — there is no way to show
	a mark without the answer it marks.
**/
enum Phase {
	Asking;
	Revealed(response:String);
	Chose(option:Int, marked:Marked);
	Filled(written:Array<String>, marked:Marked);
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
		install();
		Browser.window.onhashchange = _ -> go();
		// Whether there is a network is part of what the generation view says, so a device
		// that loses or regains one redraws rather than leaving the claim stale.
		Browser.window.addEventListener("online", _ -> render());
		Browser.window.addEventListener("offline", _ -> render());
		Idb.open(reason -> {
			note = reason;
			render();
		}, opened -> {
			store = opened;
			go();
		});
	}

	/**
		Hands the shell to the service worker. Failing to register is not worth a word on
		screen — the app runs exactly as it did, it just will not open without a network —
		so this fails silently rather than crowding the view with a fact about caching.
	**/
	static function install() {
		if (Browser.navigator.serviceWorker == null)
			return;
		try
			Browser.navigator.serviceWorker.register("sw.js")
		catch (_:Dynamic) {}
	}

	/** Generation is the one thing here that needs the network. **/
	static inline final OFFLINE = "This device is offline. Generating needs a connection; courses already here can still be studied.";

	static function online():Bool {
		return try Browser.navigator.onLine catch (_:Dynamic) true;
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
				// A course that is not here reads the same whichever address asked for it.
				store.course(hash, course -> course == null ? set(Outlining(hash, null)) : start(hash, course));
			case Route.Stats:
				reviewing(null);
		}
	}

	/** The stats view is reached twice — by address, and again after an import. **/
	static function reviewing(said:Null<Said>) {
		store.log(entries -> set(Reviewing(core.Stats.of(entries, now(), -Date.now().getTimezoneOffset()), said)));
	}

	// --- generating ---------------------------------------------------------

	static function generate(topic:String, held:Array<Held>) {
		var key = Config.key();
		if (!online())
			return set(Choosing(held, topic, OFFLINE));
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

	// --- studying -----------------------------------------------------------

	static function now():Float {
		return Date.now().getTime();
	}

	/**
		Opens a session on whatever the scheduler says is due. Nothing is asked before
		`SessionStarted` is on disk, and the queue is read once — an answer appended
		during the session must not reshuffle what is left of it.
	**/
	static function start(hash:String, course:Course) {
		store.log(entries -> {
			var cards = Session.queue(entries, course, now());
			if (cards.length == 0)
				return set(Resting(hash, null));
			var session = 's' + now();
			store.append(now(), SessionStarted(session),
				() -> present({hash: hash, session: session, cards: cards, at: 0, phase: Asking}));
		});
	}

	/** Every card is announced before it can be answered, so the log shows what was seen. **/
	static function present(s:Sitting) {
		store.append(now(), ItemPresented(s.session, s.cards[s.at].hash), () -> set(Studying(s)));
	}

	static function step(s:Sitting, at:Int, phase:Phase):Sitting {
		return {hash: s.hash, session: s.session, cards: s.cards, at: at, phase: phase};
	}

	/** An answer the app graded: recorded, then shown, and the learner asks for the next. **/
	static function mark(s:Sitting, phase:Phase, marked:Marked) {
		store.append(now(), AnswerSubmitted(s.session, s.cards[s.at].hash, marked.response, marked.grade),
			() -> set(Studying(step(s, s.at, phase))));
	}

	/** An answer the learner graded: they have already seen it, so grading moves on. **/
	static function judge(s:Sitting, grade:Grade, response:String) {
		var marked = Session.judged(grade, response);
		store.append(now(), AnswerSubmitted(s.session, s.cards[s.at].hash, marked.response, marked.grade), () -> advance(s));
	}

	static function advance(s:Sitting) {
		if (s.at + 1 < s.cards.length)
			present(step(s, s.at + 1, Asking));
		else
			finish(s, s.cards.length);
	}

	/** Ends the session cleanly, whether the queue ran out or the learner stopped. **/
	static function finish(s:Sitting, reviewed:Int) {
		store.append(now(), SessionEnded(s.session), () -> set(Resting(s.hash, reviewed)));
	}

	// --- carrying it elsewhere ----------------------------------------------

	/**
		The whole of this device's learning as one file: every event, and every course
		those events point at. The log alone would back up the numbers and nothing that
		could be studied again, since events name items by address rather than by text.
	**/
	static function save() {
		store.log(entries -> courses([for (held in Library.of(entries)) held.hash],
			held -> download(Bundle.write(held, EventLog.merge(entries, []), CourseSchema.write))));
	}

	/** Reads courses one after another, because the store answers one at a time. **/
	static function courses(hashes:Array<String>, done:(Array<Course>) -> Void) {
		var held = [];
		function read(i:Int) {
			if (i == hashes.length)
				return done(held);
			store.course(hashes[i], course -> {
				if (course != null)
					held.push(course);
				read(i + 1);
			});
		}
		read(0);
	}

	/**
		An import is a union, never a replacement: the file's events that this device has
		not already recorded are appended, and its courses are kept under the addresses
		they already have. Importing the same file twice adds nothing the second time.
	**/
	static function load(file:String, summary:Summary) {
		var cargo = try Bundle.read(file, accept) catch (e:EventError) {
			return set(Reviewing(summary, Refused(trouble(e))));
		} catch (why:String) {
			return set(Reviewing(summary, Refused(why)));
		}
		store.log(entries -> {
			var added = EventLog.fresh(entries, cargo.entries);
			keep(cargo.courses, () -> append(added, () -> reviewing(Added(added.length, cargo.courses.length))));
		});
	}

	/** Reading a course out of a file is reading a generation: same validator, same refusal. **/
	static function accept(json:String):Course {
		return switch (CourseSchema.parse(json)) {
			case Ok(course): course;
			case Failed(errors): throw 'That file holds a course this app cannot accept: ' + [for (e in errors) Pipeline.fault(e)].join("; ") + ".";
		}
	}

	static function trouble(e:EventError):String {
		return switch (e) {
			case NotJson(line, _): 'Line $line of that file is not JSON.';
			case MissingField(line, field): 'Line $line of that file has no $field.';
		}
	}

	static function keep(held:Array<Course>, done:() -> Void) {
		function next(i:Int) {
			if (i == held.length)
				return done();
			store.keep(held[i], _ -> next(i + 1));
		}
		next(0);
	}

	static function append(entries:Array<Entry>, done:() -> Void) {
		function next(i:Int) {
			if (i == entries.length)
				return done();
			store.append(entries[i].at, entries[i].event, () -> next(i + 1));
		}
		next(0);
	}

	/** Hands the file to the browser, which is the only part of this that is not the app's. **/
	static function download(file:String) {
		var url = js.html.URL.createObjectURL(new js.html.Blob([file], {type: "application/x-ndjson"}));
		var link = document.createAnchorElement();
		link.href = url;
		link.download = "study-log.jsonl";
		link.click();
		js.html.URL.revokeObjectURL(url);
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
			case Studying(sitting): studying(root, sitting);
			case Resting(hash, reviewed): resting(root, hash, reviewed);
			case Reviewing(summary, said): stats(root, summary, said);
		}
		document.onkeydown = keys();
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
			var go = button(problem == null ? "generate" : "try again");
			go.disabled = !online();
			form.appendChild(go);
			if (!online() && problem != OFFLINE)
				form.appendChild(text("p", OFFLINE, "aside"));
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
		root.appendChild(link("stats", Route.Stats));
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
		root.appendChild(link("study", Study(hash)));
		root.appendChild(link("new topic", Home));
	}

	/**
		One card, filling the screen. The position is stated rather than drawn, because a
		progress bar would be a picture of a number the learner can simply read.
	**/
	static function studying(root:Element, s:Sitting) {
		root.appendChild(text("p", '${s.at + 1} of ${s.cards.length}', "aside"));
		switch (s.cards[s.at].item) {
			case MultipleChoice(prompt, options, correct): choosing(root, s, prompt, options, correct);
			case Cloze(body, gaps): filling(root, s, body, gaps);
			case Flashcard(front, back): flashcard(root, s, front, back);
			case FreeRecall(prompt, rubric): recalling(root, s, prompt, rubric);
		}
		var stop = button("stop");
		stop.onclick = _ -> finish(s, s.at);
		root.appendChild(stop);
	}

	/**
		Once answered, the options stop being controls and become the reading: the right
		one in full weight, a wrong choice struck through. Nothing is hidden — the learner
		sees their answer and the expected one in the same glance.
	**/
	static function choosing(root:Element, s:Sitting, prompt:String, options:Array<String>, correct:Int) {
		root.appendChild(text("p", prompt, "prompt"));
		var list = document.createOListElement();
		for (i in 0...options.length) {
			var line = document.createLIElement();
			switch (s.phase) {
				case Chose(option, _):
					line.appendChild(text("span", options[i], i == correct ? "correct" : (i == option ? "incorrect" : null)));
				default:
					var pick = button(options[i]);
					pick.onclick = _ -> choose(s, options, correct, i);
					line.appendChild(pick);
			}
			list.appendChild(line);
		}
		root.appendChild(list);
		if (s.phase.match(Chose(_, _)))
			root.appendChild(next(s));
	}

	static function choose(s:Sitting, options:Array<String>, correct:Int, option:Int) {
		var marked = Session.chose(options, correct, option);
		mark(s, Chose(option, marked), marked);
	}

	/** The gaps are answered in the sentence, and marked in the sentence. **/
	static function filling(root:Element, s:Sitting, body:String, gaps:Array<String>) {
		var segments = Session.segments(body, gaps.length);
		var sentence = text("p", "", "prompt");
		var inputs:Array<InputElement> = [];
		for (i in 0...gaps.length) {
			sentence.appendChild(document.createTextNode(segments[i]));
			switch (s.phase) {
				case Filled(written, _):
					var right = Session.matches(gaps[i], written[i]);
					sentence.appendChild(text("span", written[i] == "" ? "—" : written[i], right ? "correct" : "incorrect"));
					if (!right)
						sentence.appendChild(text("span", ' ${gaps[i]}', "correct"));
				default:
					var gap = field("text", "", "");
					gap.className = "gap";
					inputs.push(gap);
					sentence.appendChild(gap);
			}
		}
		sentence.appendChild(document.createTextNode(segments[gaps.length]));

		switch (s.phase) {
			case Filled(_, _):
				root.appendChild(sentence);
				root.appendChild(next(s));
			default:
				var form = document.createFormElement();
				form.appendChild(sentence);
				form.appendChild(button("check"));
				form.onsubmit = event -> {
					event.preventDefault();
					var written = [for (gap in inputs) gap.value];
					var marked = Session.filled(gaps, written);
					mark(s, Filled(written, marked), marked);
				};
				root.appendChild(form);
		}
	}

	/** Front, then back, then the learner's own verdict — no one else can grade recall. **/
	static function flashcard(root:Element, s:Sitting, front:String, back:String) {
		root.appendChild(text("p", front, "prompt"));
		switch (s.phase) {
			case Revealed(_):
				root.appendChild(text("p", back, "answer"));
				root.appendChild(grades(s, ""));
			default:
				var show = button("reveal");
				show.onclick = _ -> reveal(s, "");
				root.appendChild(show);
		}
	}

	/**
		Free recall is written before the rubric appears, so the rubric grades the answer
		instead of writing it.
	**/
	static function recalling(root:Element, s:Sitting, prompt:String, rubric:String) {
		root.appendChild(text("p", prompt, "prompt"));
		switch (s.phase) {
			case Revealed(response):
				root.appendChild(text("p", response == "" ? "—" : response));
				root.appendChild(text("p", 'A good answer: $rubric', "answer"));
				root.appendChild(grades(s, response));
			default:
				var written = document.createTextAreaElement();
				written.rows = 4;
				written.autofocus = true;
				var form = document.createFormElement();
				form.appendChild(written);
				form.appendChild(button("reveal"));
				form.onsubmit = event -> {
					event.preventDefault();
					reveal(s, written.value);
				};
				root.appendChild(form);
		}
	}

	static function reveal(s:Sitting, response:String) {
		set(Studying(step(s, s.at, Revealed(response))));
	}

	static function grades(s:Sitting, response:String):Element {
		var row = document.createDivElement();
		row.className = "grades";
		for (i => grade in [Again, Good, Easy]) {
			var pick = button('${i + 1} ${grade.getName().toLowerCase()}');
			pick.onclick = _ -> judge(s, grade, response);
			row.appendChild(pick);
		}
		return row;
	}

	static function next(s:Sitting):Element {
		var go = button("next");
		go.onclick = _ -> advance(s);
		return go;
	}

	static function resting(root:Element, hash:String, reviewed:Null<Int>) {
		root.appendChild(text("h1", "done"));
		root.appendChild(text("p", reviewed == null ? "Nothing is due in this course right now." : (reviewed == 1 ? "1 item reviewed." : '$reviewed items reviewed.')));
		root.appendChild(link("outline", Outline(hash)));
		root.appendChild(link("stats", Route.Stats));
		root.appendChild(link("home", Home));
	}

	// --- keyboard -----------------------------------------------------------

	/**
		The whole session runs from the keys, because that is how anyone doing more than a
		handful of cards will actually work: digits pick an option or a grade, space or
		enter reveals and moves on. While gaps are being typed the keys belong to the
		inputs, and there is nothing to intercept.
	**/
	static function keys():Null<(js.html.KeyboardEvent) -> Void> {
		return switch (state) {
			case Studying(s):
				switch (s.phase) {
					case Asking:
						switch (s.cards[s.at].item) {
							case MultipleChoice(_, options, correct):
								event -> {
									var i = digit(event.key);
									if (i >= 0 && i < options.length) {
										event.preventDefault();
										choose(s, options, correct, i);
									}
								};
							case Flashcard(_, _):
								event -> if (onward(event.key)) {
									event.preventDefault();
									reveal(s, "");
								};
							default: null;
						}
					case Revealed(response):
						event -> {
							var i = digit(event.key);
							if (i >= 0 && i < 3) {
								event.preventDefault();
								judge(s, [Again, Good, Easy][i], response);
							}
						};
					case Chose(_, _) | Filled(_, _):
						event -> if (onward(event.key)) {
							event.preventDefault();
							advance(s);
						};
				}
			default: null;
		}
	}

	/** The 1-based number keys, as a 0-based index; -1 for anything else. **/
	static function digit(key:String):Int {
		return key.length == 1 ? "123456789".indexOf(key) : -1;
	}

	static function onward(key:String):Bool {
		return key == " " || key == "Enter";
	}

	static inline final WEEKS = 12;

	/**
		Everything here is folded from the log at the moment it is shown — there is no
		counter anywhere that could drift from it. The file below is the same log, which is
		why the numbers survive being carried to another device.
	**/
	static function stats(root:Element, summary:Summary, said:Null<Said>) {
		root.appendChild(text("h1", "stats"));
		root.appendChild(text("p", summary.reviews == 1 ? "1 review" : '${summary.reviews} reviews'));
		root.appendChild(text("p", summary.streak == 1 ? "1 day streak" : '${summary.streak} day streak'));

		root.appendChild(heatmap(summary));
		root.appendChild(text("p", 'the last $WEEKS weeks, ending today', "aside"));

		root.appendChild(text("h2", "this log as a file"));
		root.appendChild(text("p", "Everything above and every course behind it. Importing a file adds what this device has not seen and changes nothing else."));

		var out = button("export");
		out.onclick = _ -> save();
		root.appendChild(out);

		var file = field("file", "", "");
		file.accept = ".jsonl,application/x-ndjson";
		file.onchange = _ -> read(file, text -> load(text, summary));
		root.appendChild(label("import", "Import a log", file));

		switch (said) {
			case null:
			case Added(events, courses):
				root.appendChild(text("p", events == 0 ? "That log held nothing this device had not already recorded." : '$events events and ${courses == 1 ? "1 course" : '$courses courses'} taken in.',
					"aside"));
			case Refused(why):
				root.appendChild(text("p", why, "problem"));
		}
		root.appendChild(link("home", Home));
	}

	/**
		The days as a grid of weeks, densest where the most was reviewed. A count per day
		is a number nobody reads; the shape of the last three months is the point, so the
		exact figures stay in the lines above and this stays a shape.
	**/
	static function heatmap(summary:Summary):Element {
		var grid = document.createDivElement();
		grid.className = "heatmap";
		grid.setAttribute("role", "img");
		grid.setAttribute("aria-label", 'Reviews on each of the last ${WEEKS * 7} days');
		for (day in core.Stats.window(summary, WEEKS * 7)) {
			var cell = document.createSpanElement();
			cell.className = "level-" + core.Stats.level(day.count);
			grid.appendChild(cell);
		}
		return grid;
	}

	/** The chosen file's text, or nothing if the picker was dismissed. **/
	static function read(input:InputElement, done:(String) -> Void) {
		var file = input.files.length > 0 ? input.files[0] : null;
		if (file == null)
			return;
		var reader = new js.html.FileReader();
		reader.onload = _ -> done(Std.string(reader.result));
		reader.readAsText(file);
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
