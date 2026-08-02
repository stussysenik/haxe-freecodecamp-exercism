import core.Bundle;
import core.Content;
import core.ContentHash;
import core.Event;
import gen.CourseSchema;

/**
	Writes a demo bundle — a small hand-written course plus a few days of reviews —
	so the app can be walked without a Cerebras key.

	`haxe demo.hxml > /tmp/demo.jsonl`, then import it from the stats view. It goes in
	through exactly the reader an export uses, so nothing here is a special case: the
	course is validated by `CourseSchema` like any generation, and the events are the
	same lines the app itself appends.
**/
class Demo {
	static final COURSE:Course = {
		title: "The Krebs cycle",
		topic: "the Krebs cycle",
		units: [
			{
				title: "What it is",
				lessons: [
					{
						title: "Where it happens",
						items: [
							Flashcard("Where in the cell does the Krebs cycle take place?", "The mitochondrial matrix."),
							MultipleChoice("What enters the cycle to begin each turn?", ["Pyruvate", "Acetyl-CoA", "Glucose", "Lactate"], 1),
							Cloze("Each turn of the cycle releases _ molecules of carbon dioxide.", ["two"])
						]
					},
					{
						title: "What it yields",
						items: [
							Flashcard("How many NADH does one turn of the cycle produce?", "Three."),
							Cloze("One turn produces 3 NADH, 1 _, and 1 GTP.", ["FADH2"]),
							FreeRecall("Explain why the cycle is called a cycle.",
								"Names oxaloacetate as both the starting acceptor and the regenerated product, closing the loop.")
						]
					}
				]
			},
			{
				title: "Why it matters",
				lessons: [
					{
						title: "Feeding the electron transport chain",
						items: [
							MultipleChoice("What do NADH and FADH2 carry to the electron transport chain?", ["Protons only", "Electrons", "Carbon dioxide", "Water"], 1),
							Flashcard("Which molecule is regenerated at the end of every turn?", "Oxaloacetate.")
						]
					}
				]
			}
		]
	};

	static function main() {
		var root = ContentHash.ofCourse(COURSE);
		var day = 86400000.0;
		// Anchored so the last session is today: a streak and a heatmap are claims about
		// recent days, and a demo dated last year would show them empty and prove nothing.
		var start = Date.now().getTime() - 3 * day;
		var entries:Array<Entry> = [{at: start, event: CourseGenerated(COURSE.topic, "llama-3.3-70b", root)}];

		// Four consecutive days of study, so the streak and the heatmap have something true to fold.
		var items = [for (u in COURSE.units) for (l in u.lessons) for (i in l.items) ContentHash.ofItem(i)];
		for (d in 0...4) {
			var at = start + d * day;
			var session = 's$at';
			entries.push({at: at, event: SessionStarted(session)});
			for (n in 0...3) {
				var item = items[(d * 3 + n) % items.length];
				entries.push({at: at + n * 1000, event: ItemPresented(session, item)});
				entries.push({
					at: at + n * 1000 + 500,
					event: AnswerSubmitted(session, item, "…", n == 0 ? Again : (d > 1 ? Easy : Good))
				});
			}
			entries.push({at: at + 4000, event: SessionEnded(session)});
		}

		Sys.print(Bundle.write([COURSE], entries, CourseSchema.write));
	}
}
