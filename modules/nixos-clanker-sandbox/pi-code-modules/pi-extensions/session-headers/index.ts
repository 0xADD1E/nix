/**
 * session-headers — stamp pi's session UUID onto every provider request.
 *
 * pi sends no session identifier on LLM requests, so a provider proxy
 * cannot group a session's calls: every request looks like a random
 * one-off. This extension stamps two headers on every provider request via
 * pi's `before_provider_headers` hook:
 *
 *   X-Session-Id: <session uuid>
 *   X-Thread-Id:  <session uuid>
 *
 * The UUID is the session's own (the same one in the session filename under
 * `~/.pi/agent/sessions/`). For the moment the same UUID is used for both
 * headers; thread-level granularity can be split out later.
 *
 * The UUID goes to whatever provider the current model points at. Providers
 * can already correlate your calls by API key, so the marginal exposure is
 * the UUID itself.
 *
 * Adapted from @guygrigsby/pi-session (MIT, github.com/guygrigsby/pi-extensions),
 * which targets aperture's `X-Pi-Session-Id` header instead.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function sessionHeaders(pi: ExtensionAPI): void {
	pi.on("before_provider_headers", (event, ctx) => {
		const sessionId = ctx.sessionManager.getSessionId();
		event.headers["X-Session-Id"] = sessionId;
		event.headers["X-Thread-Id"] = sessionId;
	});
}
