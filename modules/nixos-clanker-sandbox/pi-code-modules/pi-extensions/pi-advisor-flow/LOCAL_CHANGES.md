# Vendoring notes

Vendored copy of [pi-advisor-flow](https://github.com/philipbrembeck/pi-advisor)
(MIT, Philip Brembeck).

## Provenance

| | |
| --- | --- |
| Upstream | `https://github.com/philipbrembeck/pi-advisor` |
| Commit | `3390ba8c8cbe44e36ed147c8951c1d3840cfc5dd` |
| Version | `0.5.0` (+ 10 post-tag commits, of which one touches `src/`: `fb5705f fix(stream): forward configured effort`) |
| Vendored | 2026-09-02 |

Not vendored from the upstream tree (not needed to run or test the extension):
`.git/`, `.github/`, `.husky/`, `bench/` (benchmark harness; `npm run bench:*`
and `docs/benchmark.md` therefore refer to files that are absent here) and
`assets/` (the `pi.image` hero PNG, still fetched from GitHub at runtime).

This tree deliberately has **no `node_modules`**. At runtime pi's extension
loader **aliases** `@earendil-works/*` and `typebox` to the host agent's own
copies (`dist/core/extensions/loader.js`, `getAliases()`), so the extension
always shares the running agent's module instances regardless of what is
installed here.

The test suite's dependencies are provided by the nix build instead:
[`../pi-extensions.nix`](../pi-extensions.nix) links them into the sandbox
copy of this directory in `checkPhase`, runs `bun test`, and removes them
before `installPhase`.

```
nix build .#pi-extensions -L      # from the repository root
```

This requires nixpkgs' `pi-coding-agent` to satisfy this package's
`peerDependencies` floor of 0.84.1, because the suite imports pi-tui symbols
older versions do not export. The repository's `flake.lock` was updated for
that (nixpkgs 2026-08-31, pi 0.84.4); a bump that regresses below the floor
fails the build instead of skipping tests.

`tsc --noEmit` and `ultracite check` additionally need `bun-types` and biome
from the npm registry, so they are not part of the build; run them in a
scratch checkout:

```
bun install --frozen-lockfile --ignore-scripts
bunx tsc --noEmit && bunx ultracite check
```

## Local patch: stream through the owning registry provider

`patches/0001-stream-via-owning-registry-provider.patch` (already applied to
this tree; kept as a file so it can be re-applied after an upstream refresh and
offered upstream).

### Problem

Any extension-registered provider was unusable as the Advisor (or Scout) model:

```
ask_advisor → No API provider registered for api: claude-subscription-native
```

`pi.registerProvider(id, { api, streamSimple })` — used by e.g.
`minimalcc-pi` (vendored here until 2026-12-11), which registers `claude-subscription` on the
custom API id `claude-subscription-native` — is composed into the agent's
`ModelRuntime` only (`provider-composer.js`, `streamWith()`). The custom API id
is never added to pi-ai's *global* API-provider registry. `collectTextStream`
called the module-level `stream()` from `@earendil-works/pi-ai/compat`, which
resolves `model.api` against exactly that global registry and throws for
anything it does not own. The interactive session was unaffected because it
streams via `ModelRuntime`.

### Fix

`resolveConfiguredModel` now also resolves the owning provider via
`ctx.modelRegistry.getProvider()`, and `collectTextStream` streams through
`provider.stream()` when one exists, falling back to pi-ai's `stream()`
otherwise. The composed provider dispatches to the extension's `streamSimple`
for a matching API and to the built-in API provider otherwise, so both provider
kinds work through one path.

Two adjacent bugs fixed by the same change:

- `auth.baseUrl` from `getApiKeyAndHeaders()` was dropped, ignoring relay and
  regional endpoint redirects that `ModelRuntime.prepareRequest` honors.
- The hard `No API key for <ref>` precondition rejected providers that
  authenticate themselves (subscription OAuth, dummy-key native transports).
  It now applies only when no registry provider owns the model.

`getProvider` is called optionally, so a host registry that predates it keeps
the previous pi-ai-only behavior. The transport is chosen once, before
streaming: a resolved provider is never "rescued" by falling back to pi-ai
after it fails, so a provider-side failure stays visible instead of turning
into a confusing API-key error.

### Known limitation

Calling `provider.stream()` directly still bypasses the agent session's
`before_provider_request` / `before_provider_headers` hooks, so extensions that
stamp outgoing requests (e.g. the former `session-headers` extension) do not
see Advisor traffic. Fixing that needs pi to expose a streaming equivalent of
`ModelRegistry.complete()` — the registry facade currently exposes only the
non-streaming `complete()`, which the Advisor cannot use because it renders
live deltas.

### Validation

(Recorded 2026-09-02, when `minimalcc-pi` was still vendored next to this
directory; it has since been removed, so the command below no longer runs
as-is.)

End-to-end, against the real `claude-subscription` provider registered by
`minimalcc-pi` (Advisor model `claude-subscription/claude-fable-5`), with only
these two extensions loaded:

```
cd ..   # pi-extensions/
pi -p --no-session --no-extensions --no-skills --no-context-files \
  --no-prompt-templates \
  -e minimalcc-pi/extensions/minimalcc-pi/index.ts \
  -e pi-advisor-flow/extensions/index.ts \
  --provider claude-subscription --model claude-opus-5 \
  "Call the ask_advisor tool once with question: 'Connectivity check: reply
   with exactly ADVISOR OK'. Then report the tool's exact result verbatim."
```

Patched copy: `ADVISOR OK`. Same command with the pristine upstream tree
swapped in for `-e pi-advisor-flow/extensions/index.ts`:
`<error>No API provider registered for api: claude-subscription-native</error>`.

### Coverage

`test/model-stream.test.ts` — routes through the owning provider (asserting
pi-ai's `stream()` is not called, and that the provider receives the model
carrying the auth-supplied `baseUrl`), tolerates a registry without
`getProvider`, accepts a keyless owning provider, applies `auth.baseUrl`
without mutating the registry model, and still throws `No API key` when
nothing owns the model.

### Double loading is host-enforced

If the upstream npm copy is also installed, pi refuses the second registration
rather than silently picking one:

```
Error: Failed to load extension ".../extensions/index.ts": Tool "ask_advisor"
conflicts with .../pi-advisor-flow/extensions/index.ts
```

So no in-tree guard is needed; remove `npm:pi-advisor-flow` from
`~/.pi/agent/settings.json` (`pi remove npm:pi-advisor-flow`) and only the
patched copy loads. Load order decides which copy wins, so leaving both
installed is not a safe way to keep the patch active.
