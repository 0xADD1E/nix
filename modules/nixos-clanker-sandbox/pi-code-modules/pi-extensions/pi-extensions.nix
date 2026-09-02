{ lib
, pi-coding-agent
, stdenvNoCC
}:
# Assembles the pi extensions from this directory into a single store path
# whose top-level entries are the extension directories:
#
#   $out/minimalcc-pi/       pi package (package.json `pi.extensions` manifest)
#   $out/session-headers/    directory-with-index.ts extension
#
# minimalcc-pi's runtime imports are the pi packages
# (@earendil-works/pi-coding-agent, @earendil-works/pi-ai). Instead of
# running npm install at build time (network, 300MB+), we symlink them in
# from nixpkgs' pi-coding-agent package: the workspace build places the
# coding agent at lib/node_modules/pi-monorepo with pi-ai and friends in
# its own node_modules, so both imports resolve at stable store paths.
#
# session-headers has no runtime dependencies (its pi import is type-only
# and erased by jiti).

let
  piAgent = "${pi-coding-agent}/lib/node_modules/pi-monorepo";
in
stdenvNoCC.mkDerivation {
  pname = "pi-extensions";
  version = "2026-09-01";

  # cleanSource drops .git and .gitignored files (node_modules/ etc.).
  src = lib.cleanSource ./.;

  installPhase = ''
    mkdir -p $out

    cp -r minimalcc-pi $out/minimalcc-pi
    mkdir -p $out/minimalcc-pi/node_modules/@earendil-works
    ln -s ${piAgent} \
      $out/minimalcc-pi/node_modules/@earendil-works/pi-coding-agent
    ln -s ${piAgent}/node_modules/@earendil-works/pi-ai \
      $out/minimalcc-pi/node_modules/@earendil-works/pi-ai

    cp -r session-headers $out/session-headers
  '';

  meta = with lib; {
    description = "Pi extensions (minimalcc-pi fork, session-headers) linked into ~/.pi/agent/extensions";
    license = licenses.mit;
    platforms = platforms.linux;
  };
}
