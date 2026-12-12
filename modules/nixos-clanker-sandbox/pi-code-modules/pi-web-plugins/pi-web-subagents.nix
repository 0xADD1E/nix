{ lib
, stdenvNoCC
, fetchurl
}:
# @compn3rd/pi-web-subagents: PI WEB controls for a separately installed
# pi-subagents extension (npm:pi-subagents in ~/.pi/agent/settings.json).
#
# The npm tarball ships built dist/ and has no runtime dependencies (its
# server bundle inlines what it needs from pi-web), so the unpacked tarball
# is the plugin package root as-is.
#
# Upstream maps adapter versions to exact pi-subagents versions (0.88.1 here,
# see upstream-lock.json in the output); a newer installed engine is an
# untested combination.
#
# Bumped by ./update.sh: `version` and `hash` (npm's dist.integrity).
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "pi-web-subagents";
  version = "0.88.1";

  src = fetchurl {
    url = "https://registry.npmjs.org/@compn3rd/pi-web-subagents/-/pi-web-subagents-${finalAttrs.version}.tgz";
    hash = "sha512-PLHn5stm0youGG5KI1mKJiN6e+I+HjppewoctoLuMXMnKQmDbg4djPW0H4UnQ1qYG0L5DEnuJ12fUcr+xqOgdQ==";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    cp -r . $out
    runHook postInstall
  '';

  passthru = {
    # Directory name under $PI_WEB_DATA_DIR/plugins (must be a valid plugin id).
    piWebPluginName = "pi-web-subagents";
    npmName = "@compn3rd/pi-web-subagents";
  };

  meta = with lib; {
    description = "PI WEB adapter for a separately installed pi-subagents extension";
    homepage = "https://github.com/CompN3rd/pi-web-subagents";
    license = licenses.mit;
    platforms = platforms.all;
  };
})
