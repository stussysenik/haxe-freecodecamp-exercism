package app;

import gen.Cerebras;
import js.Browser.window;

/**
	The Cerebras key and model, held in this browser's localStorage and nowhere else.

	Runtime configuration rather than a build-time constant, because a key compiled into
	`app.js` would be a key committed — the spec forbids both. The consequence is honest
	and stated in the UI: on a single-user local app the key is readable by whoever holds
	the device, which is the same person who typed it.

	Storage can throw outright in a locked-down browser, so every access fails soft to
	"not configured" rather than taking the app down with it.
**/
class Config {
	static inline final KEY = "cerebras.key";
	static inline final MODEL = "cerebras.model";

	public static function key():Null<String> {
		return read(KEY);
	}

	public static function setKey(value:String):Void {
		try
			window.localStorage.setItem(KEY, StringTools.trim(value))
		catch (_:Dynamic) {}
	}

	public static function model():String {
		var stored = read(MODEL);
		return stored == null ? Cerebras.DEFAULT_MODEL : stored;
	}

	static function read(name:String):Null<String> {
		var value = try window.localStorage.getItem(name) catch (_:Dynamic) null;
		return value == null || StringTools.trim(value) == "" ? null : value;
	}
}
