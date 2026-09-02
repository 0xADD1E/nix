# pi-extensions

Pi extensions for this machine, nix-managed and linked into
`~/.pi/agent/extensions/` (pi's global auto-discovery location).

## Contents

- [`minimalcc-pi/`](minimalcc-pi/) — vendored source of our
  [minimalcc-pi](https://github.com/5omeOtherGuy/minimalcc-pi) fork: a pi
  package that registers the `claude-subscription` native provider (Claude
  Code OAuth) plus its `/claude-subscription-*` commands. Loaded through its
  `package.json` `pi.extensions` manifest.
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

## Install (NixOS host config)

```nix
services.piExtensions.enable = true;
```

(With `nixosModules.piExtensions` imported from this flake.) The
`pi-extensions` service then symlinks:

```
/home/kaja/.pi/agent/extensions/minimalcc-pi    -> /nix/store/.../minimalcc-pi
/home/kaja/.pi/agent/extensions/session-headers -> /nix/store/.../session-headers
```

## Note: de-duplicating minimalcc-pi

`~/.pi/agent/settings.json` currently also lists
`git:github.com/5omeOtherGuy/minimalcc-pi` under `packages`, which loads the
same extension from `~/.pi/agent/git/`. Once the nix-linked copy is active,
remove that entry (`pi remove git:github.com/5omeOtherGuy/minimalcc-pi`) so
the extension is loaded exactly once.
