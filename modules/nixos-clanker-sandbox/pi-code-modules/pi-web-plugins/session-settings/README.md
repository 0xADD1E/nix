# session-settings (PI WEB plugin)

A **Session settings** workspace pane for the selected conversation. It lists
the Pi extensions offered to that session and lets you turn individual ones
off for that session only.

- **Apply and reload** saves the setting into the session (PI WEB private
  session state, namespace `pi-code-modules.session-settings`, marked
  inheritable) and reloads the session in place, like `/reload`. Reloading
  needs the session to be idle; otherwise the pane reports the error and
  **Reload session** retries later. A session that is not running picks the
  setting up when it is next opened.
- Forks and agent-spawned child sessions start with the same extensions off.
- PI WEB's own inline extensions are shown but always on.
- Extensions that failed to load are listed too, so their error can be
  silenced by turning them off.

## Requirements

The filtering itself is done by the pi-web session daemon, via
[`../../pi-web-session-extension-filter.patch`](../../pi-web-session-extension-filter.patch)
(applied by `pi-web.nix`). The daemon also publishes an in-process hook
(`Symbol.for("pi-code-modules.session-extension-filter.v1")` on `globalThis`)
that this plugin's server entry uses to list a session's extensions and
reload it; PI WEB's public plugin API has neither operation. Without the
patch the pane still saves settings but warns that they are not applied.

## Limits

- The SDK's `extensionsOverride` runs after extensions load, so a disabled
  extension's factory (top-level registration code) still runs once per load;
  its tools, commands, event handlers, renderers and queued provider
  registrations are dropped.
- Model providers are shared by the whole session daemon in PI WEB, so
  disabling a provider-registering extension does not remove its provider.
- Identities are extension paths, with `/nix/store/<hash>-<name>-<version>`
  normalized to `nix-store:<name>` so settings survive rebuilds. Moving an
  extension elsewhere makes its saved entry show up under "Disabled but not
  offered".

## Build and install

```
nix build .#pi-web-plugins.session-settings
```

Enable it with `services.piweb.plugins` (see [`../../pi-web-service.nix`](../../pi-web-service.nix)), restart
`pi-web-sessiond` when it is safe (this interrupts running sessions), then
reload the browser.
