package gen;

import core.Content;
import gen.Cerebras.Call;
import gen.Cerebras.Config;
import gen.CourseSchema.Outcome;
import gen.CourseSchema.Outline;
import gen.CourseSchema.SchemaError;

/** What a transport did with one request. Nothing here knows how it did it. **/
enum Fetched {
	Body(text:String);
	NoReply(reason:String);
}

/** Perform a request, hand back what came of it. `src/app` supplies the real one. **/
typedef Transport = (call:Call, done:(fetched:Fetched) -> Void) -> Void;

/** Why a generation produced no course. `stage` names the step in the user's terms. **/
enum GenError {
	Unreachable(stage:String, reason:String);
	Refused(stage:String, reason:String);
	Invalid(stage:String, errors:Array<SchemaError>);
}

/** A whole generation, once. There is no partial course — either all of it or none. **/
enum Result {
	Generated(course:Course);
	Stopped(at:GenError);
}

/** How much course to ask for. **/
typedef Shape = {
	final units:Int;
	final lessonsPerUnit:Int;
	final itemsPerLesson:Int;
};

/**
	Two-stage generation: plan the outline, then write each lesson's items against it.

	The pipeline is pure orchestration — it builds requests, reads replies, and decides
	what to do next, but performs nothing. Transport arrives as a parameter, which is
	both what keeps `src/gen` target-agnostic and what makes every decision below
	testable from a scripted script of replies.

	A rejected reply is retried exactly once, with the validator's own complaint appended
	to the prompt. Once, not until it works: a model that cannot satisfy the schema twice
	will not satisfy it on the fifth attempt, and the user is owed the error rather than
	a spinner. A refusal is never retried — the API already said no.

	Failure is total. A course with one lesson missing would be sealed behind a content
	address as though it were whole, so nothing is stored until every lesson is written.
**/
class Pipeline {
	/** Small enough that any single reply stays short, large enough to be a course. **/
	public static final DEFAULT_SHAPE:Shape = {units: 3, lessonsPerUnit: 3, itemsPerLesson: 5};

	static inline final RETRIES = 1;

	public static function generate(config:Config, transport:Transport, topic:String, shape:Shape,
			progress:(step:Int, total:Int) -> Void, done:(result:Result) -> Void):Void {
		attempt(config, transport, Prompts.outlineSystem(), Prompts.outlineUser(topic, shape.units, shape.lessonsPerUnit),
			CourseSchema.parseOutline, "outline", RETRIES, outline -> lessons(config, transport, outline, shape, progress, done),
			error -> done(Stopped(error)));
	}

	/** Sequential, not parallel: one lesson at a time keeps ordering, rate limits, and the failure report simple. **/
	static function lessons(config:Config, transport:Transport, outline:Outline, shape:Shape, progress:(step:Int, total:Int) -> Void,
			done:(result:Result) -> Void):Void {
		var work = [for (u in 0...outline.units.length) for (l in outline.units[u].lessons) {unit: u, title: l}];
		var written = [];

		function next(step:Int):Void {
			progress(step, work.length);
			if (step == work.length)
				return done(Generated(assemble(outline, written)));
			var w = work[step];
			attempt(config, transport, Prompts.itemsSystem(),
				Prompts.itemsUser(outline.title, outline.units[w.unit].title, w.title, shape.itemsPerLesson), CourseSchema.parseItems,
				'lesson "${w.title}"', RETRIES, items -> {
					written.push(items);
					next(step + 1);
				}, error -> done(Stopped(error)));
		}

		next(0);
	}

	static function attempt<T>(config:Config, transport:Transport, system:String, user:String, parse:(json:String) -> Outcome<T>, stage:String,
			retries:Int, ok:(value:T) -> Void, fail:(error:GenError) -> Void):Void {
		transport(Cerebras.call(config, system, user), fetched -> switch (fetched) {
			case NoReply(reason):
				fail(Unreachable(stage, reason));
			case Body(text):
				switch (Cerebras.reply(text)) {
					case Refused(reason):
						fail(Refused(stage, reason));
					case Content(json):
						switch (parse(json)) {
							case Ok(value):
								ok(value);
							case Failed(errors) if (retries > 0):
								attempt(config, transport, system, user + "\n\n" + Prompts.retry(errors), parse, stage, retries - 1, ok, fail);
							case Failed(errors):
								fail(Invalid(stage, errors));
						}
				}
		});
	}

	/** Lessons come back in the order they were asked for, so the outline reassembles by walking it again. **/
	static function assemble(outline:Outline, written:Array<Array<Item>>):Course {
		var step = 0;
		return {
			title: outline.title,
			topic: outline.topic,
			units: [
				for (u in outline.units)
					{title: u.title, lessons: [for (title in u.lessons) {title: title, items: written[step++]}]}
			]
		};
	}

	/** One sentence a user can act on. The view shows this and offers retry; it invents nothing. **/
	public static function explain(e:GenError):String {
		return switch (e) {
			case Unreachable(stage, reason): 'Could not reach the API while planning the $stage: $reason.';
			case Refused(stage, reason): 'The API refused the $stage: $reason.';
			case Invalid(stage, errors): 'The model\'s $stage did not fit the schema: ' + [for (e in errors) fault(e)].join("; ") + ".";
		}
	}

	/** One schema fault in plain words. Public because an import is validated the same way. **/
	public static function fault(e:SchemaError):String {
		return switch (e) {
			case NotJson: "the reply was not JSON";
			case Missing(path): '$path is missing';
			case WrongType(path, expected): '$path is not a $expected';
			case Blank(path): '$path was empty';
			case TooFew(path, min): '$path needs at least $min entries';
			case OutOfRange(path, value, max): '$path was $value, past the last index $max';
			case UnknownKind(path, kind): '$path used unknown kind "$kind"';
		}
	}
}
