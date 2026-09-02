# session-headers

Stamp every pi provider request with `X-Session-Id` and `X-Thread-Id` HTTP
headers so a provider proxy can group a session's calls.

pi sends no session identifier on LLM requests, so a proxy cannot group a
session's calls: each request falls through to a random one-off session and
the sessions view is noise. This extension stamps two headers on every
provider request via pi's `before_provider_headers` hook:

```
X-Session-Id: 019faf31-be4e-741a-99cf-2d0fe746b827
X-Thread-Id:  019faf31-be4e-741a-99cf-2d0fe746b827
```

Both carry the session's UUID (the same one in the session filename under
`~/.pi/agent/sessions/`). For the moment the same UUID is used for both;
thread-level granularity can be split out later.

The headers go to whatever provider the current model points at. Providers
can already correlate your calls by API key, so the marginal exposure is the
UUID itself. If that bothers you, don't install this.

## Install

Auto-discovered when linked into `~/.pi/agent/extensions/` (directory with
`index.ts` layout):

```
~/.pi/agent/extensions/session-headers/index.ts
```

The nix service in this repo does that linking. No config. Retries reuse the
same headers (the hook fires once per request, not per attempt).

## Provenance

Adapted from [`@guygrigsby/pi-session`](https://github.com/guygrigsby/pi-extensions)
(MIT), which targets aperture's `X-Pi-Session-Id` header and an enriched
`User-Agent` instead.
