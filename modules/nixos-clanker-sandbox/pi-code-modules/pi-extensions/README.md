# pi-extensions

Pi extensions for this machine, nix-managed and linked into
`~/.pi/agent/extensions/` (pi's global auto-discovery location).

## Contents

- [`pi-advisor-flow/`](pi-advisor-flow/) — vendored copy of
  [pi-advisor-flow](https://github.com/philipbrembeck/pi-advisor) (the
  Executor/Advisor flow behind `ask_advisor`), carrying one local patch so an
  extension-registered provider can be used as the Advisor model. See
  [`pi-advisor-flow/LOCAL_CHANGES.md`](pi-advisor-flow/LOCAL_CHANGES.md) for
  provenance and the patch rationale.
- [`pi-extensions.nix`](pi-extensions.nix) — builds a store path whose
  top-level entries are the extension directories.
- [`pi-extensions-service.nix`](pi-extensions-service.nix) — NixOS module
  (`services.piExtensions`) with a oneshot systemd service that symlinks each
  extension directory into `~/.pi/agent/extensions/`, and removes links it
  created earlier for extensions that are no longer in the package.

## Build

```
nix build .#pi-extensions
```

`pi-advisor-flow` gets no `node_modules`: pi's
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
/home/kaja/.pi/agent/extensions/pi-advisor-flow  -> /nix/store/...-pi-extensions-.../pi-advisor-flow
```

Symlinks in that directory that point into an older `*-pi-extensions-*`
store path for an extension that is no longer packaged here (for example the
removed `minimalcc-pi` and `session-headers`) are deleted on the next run.
Run `/reload` in idle sessions afterwards.

## Note: de-duplicating vendored extensions

If `~/.pi/agent/settings.json` lists `npm:pi-advisor-flow` under `packages`,
pi loads that upstream copy as well as the vendored one here. Remove it so the
extension is loaded exactly once:

```
pi remove npm:pi-advisor-flow
```

Duplicates are not silent: pi refuses the second copy with
`Tool "ask_advisor" conflicts with ...`, and load order decides which copy
wins, so the unpatched npm copy may be the one that loads.
