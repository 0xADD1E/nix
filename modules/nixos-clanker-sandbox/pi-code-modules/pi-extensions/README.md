# pi-extensions

Pi extensions for this machine, nix-managed and linked into
`~/.pi/agent/extensions/` (pi's global auto-discovery location).

## Contents

- [`minimalcc-pi/`](minimalcc-pi/) — vendored source of our
  [minimalcc-pi](https://github.com/5omeOtherGuy/minimalcc-pi) fork: a pi
  package that registers the `claude-subscription` native provider (Claude
  Code OAuth) plus its `/claude-subscription-*` commands. Loaded through its
  `package.json` `pi.extensions` manifest. Its native Anthropic requests
  bypass Pi's `before_provider_headers` hook, so `session-headers` below does
  not reach them; it stamps its own `X-Claude-Code-Session-Id` and
  `X-Session-Id` headers directly with Pi's session id instead, when one is
  supplied (the latter matching `session-headers`' header name so a proxy can
  key off one name across providers).
- [`pi-advisor-flow/`](pi-advisor-flow/) — vendored copy of
  [pi-advisor-flow](https://github.com/philipbrembeck/pi-advisor) (the
  Executor/Advisor flow behind `ask_advisor`), carrying one local patch so an
  extension-registered provider such as `claude-subscription` can be used as
  the Advisor model. See
  [`pi-advisor-flow/LOCAL_CHANGES.md`](pi-advisor-flow/LOCAL_CHANGES.md) for
  provenance and the patch rationale.
- [`session-headers/`](session-headers/) — extension that stamps every
  provider request with `X-Session-Id` and `X-Thread-Id` HTTP headers (both
  currently the pi session UUID) so the provider proxy can track pi sessions.
  Adapted from `@guygrigsby/pi-session` (MIT).
- [`pi-extensions.nix`](pi-extensions.nix) — builds a store path whose
  top-level entries are the extension directories.
- [`pi-extensions-service.nix`](pi-extensions-service.nix) — NixOS module
  (`services.piExtensions`) with a oneshot systemd service that symlinks each
  extension directory into `~/.pi/agent/extensions/`.

## Build

```
nix build .#pi-extensions
```

`minimalcc-pi`'s runtime imports (`@earendil-works/pi-coding-agent`,
`@earendil-works/pi-ai`) are symlinked into its `node_modules/` from
nixpkgs' `pi-coding-agent` package (the workspace build places the coding
agent at `lib/node_modules/pi-monorepo` with pi-ai in its
`node_modules/`) — no npm install at build time.

`pi-advisor-flow` gets no `node_modules` either, for a different reason: pi's
extension loader aliases `@earendil-works/*` and `typebox` to the *running*
agent's own module instances, so vendoring those deps would only risk a
version-skewed second copy.

Its dependencies are needed solely to run the vendored test suite, so the
build materializes them in the sandbox (`checkPhase`, symlinked from nixpkgs'
`pi-coding-agent`), runs `bun test`, and removes them again before
`installPhase` — no `node_modules` in the source tree, none in the result:

```
nix build .#pi-extensions -L   # ... 211 pass, 0 fail
```

The suite needs `@earendil-works/pi-coding-agent >= 0.84.1`
(pi-advisor-flow's `peerDependencies`; older pi-tui lacks exports the tests
import), which is why `flake.lock`'s nixpkgs was bumped to a revision
carrying pi 0.84.4. A future nixpkgs bump that regresses below that floor
fails the build here rather than silently dropping coverage.

`bunx tsc --noEmit` and `bunx ultracite check` are not part of the build: they
additionally need `bun-types` and biome from the npm registry, so run them in
a scratch checkout (`bun install --frozen-lockfile --ignore-scripts`) rather
than installing into this tree.

Because this is a git flake, only **tracked** files reach the store: `git add`
new extension files before `nix build`, or they are silently missing from the
result.

## Install (NixOS host config)

```nix
services.piExtensions.enable = true;
```

(With `nixosModules.piExtensions` imported from this flake.) The
`pi-extensions` service then symlinks:

```
/home/kaja/.pi/agent/extensions/minimalcc-pi     -> /nix/store/.../minimalcc-pi
/home/kaja/.pi/agent/extensions/pi-advisor-flow  -> /nix/store/.../pi-advisor-flow
/home/kaja/.pi/agent/extensions/session-headers  -> /nix/store/.../session-headers
```

## Note: de-duplicating vendored extensions

`~/.pi/agent/settings.json` lists upstream copies of two extensions vendored
here under `packages`, which load them a second time from `~/.pi/agent/git/`
and `~/.pi/agent/npm/`. Once the nix-linked copies are active, remove those
entries so each extension is loaded exactly once:

```
pi remove git:github.com/5omeOtherGuy/minimalcc-pi
pi remove npm:pi-advisor-flow
```

Duplicates are not silent: pi refuses the second copy with
`Tool "ask_advisor" conflicts with ...`, and load order decides which copy
wins. Until `npm:pi-advisor-flow` is removed, the unpatched npm copy may be
the one that loads, in which case `ask_advisor` keeps failing with
`No API provider registered for api: claude-subscription-native`.
