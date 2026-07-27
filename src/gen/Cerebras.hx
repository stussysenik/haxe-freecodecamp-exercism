package gen;

import core.Canonical;
import core.Canonical.Canon;

typedef Config = {
	final apiKey:String;
	final model:String;
};

/** A request as plain data. Performing it is the app layer's job, not this module's. **/
typedef Call = {
	final url:String;
	final headers:Array<Header>;
	final body:String;
};

typedef Header = {
	final name:String;
	final value:String;
};

/** What came back, once. Transport failures are the caller's to report. **/
enum Reply {
	Content(text:String);
	Refused(reason:String);
}

/**
	The Cerebras chat-completions contract, expressed as pure data.

	Building the request and reading the response are separable from performing it, and
	keeping them apart is what lets the whole generation contract be unit-tested with no
	network and no key. It is also required: `src/gen` is target-agnostic, so it cannot
	reach for `fetch` or `XMLHttpRequest` — `src/app` owns the transport.

	`response_format: json_object` makes well-formed JSON likely, never certain. The
	reply still goes through `CourseSchema`, which is the authority.
**/
class Cerebras {
	public static final ENDPOINT = "https://api.cerebras.ai/v1/chat/completions";

	/** A starting point, not a verdict — the design calls for choosing by validator pass-rate. **/
	public static final DEFAULT_MODEL = "llama-3.3-70b";

	/** Low but non-zero: schema adherence wants determinism, item wording wants a little air. **/
	static inline final TEMPERATURE = 0.2;

	public static function call(config:Config, system:String, user:String):Call {
		return {
			url: ENDPOINT,
			headers: [
				{name: "Content-Type", value: "application/json"},
				{name: "Authorization", value: "Bearer " + config.apiKey}
			],
			body: Canonical.write(CObj([
				{k: "model", v: CStr(config.model)},
				{k: "temperature", v: CNum(TEMPERATURE)},
				{k: "stream", v: CBool(false)},
				{k: "response_format", v: CObj([{k: "type", v: CStr("json_object")}])},
				{
					k: "messages",
					v: CList([message("system", system), message("user", user)])
				}
			]))
		};
	}

	public static function reply(json:String):Reply {
		var data:Dynamic = try haxe.Json.parse(json) catch (_:Dynamic) return Refused("response was not JSON");

		switch (Reflect.field(data, "error")) {
			case null:
			case e:
				var message = Reflect.field(e, "message");
				return Refused(Std.isOfType(message, String) ? message : "the API reported an error");
		}

		var choices:Dynamic = Reflect.field(data, "choices");
		if (!Std.isOfType(choices, Array) || (choices : Array<Dynamic>).length == 0)
			return Refused("response carried no choices");

		var text = Reflect.field(Reflect.field((choices : Array<Dynamic>)[0], "message"), "content");
		return Std.isOfType(text, String) ? Content(text) : Refused("response carried no message content");
	}

	static function message(role:String, content:String):Canon {
		return CObj([{k: "role", v: CStr(role)}, {k: "content", v: CStr(content)}]);
	}
}
