{ lib
, stdenvNoCC
, nodejs
, esbuild
, pi-web
}:
# The session-settings PI WEB plugin. Its output is the plugin package root
# (package.json with the `piWeb.plugins` manifest, plus built dist/).
#
# It only works with a pi-web carrying ../../pi-web-session-extension-filter.patch;
# without it the pane still saves settings but warns that they are not applied.
#
# No npm dependencies of its own: type checking uses the TypeScript compiler,
# @types/node and the plugin API declarations that ship inside the pi-web
# package this is built against, and esbuild bundles the two entries (the
# server bundle inlines pi-web's small capability-token module, since an
# installed plugin cannot resolve @jmfederico/pi-web at runtime).
let
  piWebRoot = "${pi-web}/lib/node_modules/@jmfederico/pi-web";
in
stdenvNoCC.mkDerivation {
  pname = "pi-web-session-settings";
  version = "0.1.0";

  # As a git flake only tracked files reach the store: `git add` new files.
  src = lib.cleanSource ./.;

  nativeBuildInputs = [ nodejs esbuild ];

  buildPhase = ''
    runHook preBuild

    mkdir -p node_modules/@jmfederico
    ln -s ${piWebRoot} node_modules/@jmfederico/pi-web
    ln -s ${piWebRoot}/node_modules/@types node_modules/@types

    node ${piWebRoot}/node_modules/@typescript/native/bin/tsc -p tsconfig.json

    esbuild src/server.ts --bundle --format=esm --platform=node --target=node22 \
      --outfile=dist/server.js --log-level=warning
    esbuild src/browser/index.ts --bundle --format=esm --platform=browser --target=es2022 \
      --outfile=dist/browser/index.js --log-level=warning

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r package.json README.md dist $out/
    runHook postInstall
  '';

  passthru = {
    # Directory name under $PI_WEB_DATA_DIR/plugins (must be a valid plugin id).
    piWebPluginName = "session-settings";
  };

  meta = with lib; {
    description = "PI WEB pane to disable Pi extensions per session";
    license = licenses.mit;
    platforms = platforms.linux ++ platforms.darwin;
  };
}
