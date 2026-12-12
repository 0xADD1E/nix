{ callPackage
, pi-web
}:
# PI WEB plugins, each a package whose output is a plugin package root
# (package.json with `piWeb.plugins`). Install them with the pi-web NixOS
# module's `services.piweb.plugins` option, which links them into
# $PI_WEB_DATA_DIR/plugins/<passthru.piWebPluginName>.
{
  pi-web-subagents = callPackage ./pi-web-subagents.nix { };
  session-settings = callPackage ./session-settings/package.nix { inherit pi-web; };
}
