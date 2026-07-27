package app;

import gen.Cerebras.Call;
import gen.Pipeline.Fetched;
import js.Browser.navigator;
import js.html.XMLHttpRequest;

/**
	The one place in the app that touches the network, and the reason `Pipeline` takes
	transport as a parameter: everything upstream of here stays target-agnostic and
	testable without a key.

	A reply is handed back whatever its status. An HTTP error still carries the API's own
	error envelope, and `Cerebras.reply` reads that better than a status code does — only
	a request that never arrived is reported as no reply at all.
**/
class Http {
	/** Generation is slow by nature; a minute is patience, not a hang. **/
	static inline final TIMEOUT = 60000;

	public static function send(call:Call, done:(fetched:Fetched) -> Void):Void {
		var request = new XMLHttpRequest();
		request.open("POST", call.url, true);
		for (header in call.headers)
			request.setRequestHeader(header.name, header.value);
		request.timeout = TIMEOUT;
		request.onload = () -> done(Body(request.responseText));
		request.ontimeout = () -> done(NoReply("it took longer than a minute"));
		request.onerror = () -> done(NoReply(navigator.onLine ? "the request failed" : "this device is offline"));
		request.send(call.body);
	}
}
