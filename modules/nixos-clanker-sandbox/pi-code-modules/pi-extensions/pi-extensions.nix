{ bun
, git
, lib
, pi-coding-agent
, stdenvNoCC
}:
# Assembles the pi extensions from this directory into a single store path
# whose top-level entries are the extension directories:
#
#   $out/minimalcc-pi/       pi package (package.json `pi.extensions` manifest)
#   $out/pi-advisor-flow/    pi package (package.json `pi.extensions` manifest)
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
#
# pi-advisor-flow ships no node_modules: pi's extension loader aliases the
# bare specifiers `@earendil-works/*` and `typebox` to the *running* agent's
# own module instances (see getAliases() in the loader), so a vendored copy
# would be ignored at best and a second, version-skewed module instance at
# worst.
#
# Its dependencies exist only to run the vendored test suite, so they are
# materialized inside the build sandbox by checkPhase and removed again
# before installPhase. Nothing is ever written into the source tree and
# nothing lands in $out.

let
  piAgent = "${pi-coding-agent}/lib/node_modules/pi-monorepo";
in
stdenvNoCC.mkDerivation {
  pname = "pi-extensions";
  version = "2026-09-02";

  # cleanSource drops .git and editor junk; as a git flake, the source only
  # ever contains tracked files anyway (so gitignored node_modules/ and
  # untracked new files never reach the store -- `git add` first).
  src = lib.cleanSource ./.;

  # git is required by the suite itself: the repository-context tests build
  # throwaway repositories and shell out to git.
  nativeBuildInputs = [ bun git ];

  # Runs the vendored pi-advisor-flow suite, including the regression test for
  # our local patch. bun needs a real node_modules layout, so it is built in
  # the sandbox copy of the source and torn down before installPhase copies
  # the tree; the checked-in tree and $out both stay free of dependencies.
  #
  # This requires nixpkgs' pi-coding-agent to satisfy pi-advisor-flow's
  # peerDependencies floor of 0.84.1 (its suite imports pi-tui symbols older
  # versions do not export). If a nixpkgs bump ever regresses below that, the
  # build fails here instead of silently skipping coverage.
  doCheck = true;
  checkPhase = ''
    runHook preCheck

    mkdir -p pi-advisor-flow/node_modules/@earendil-works
    ln -s ${piAgent} \
      pi-advisor-flow/node_modules/@earendil-works/pi-coding-agent
    for dep in pi-ai pi-tui; do
      ln -s ${piAgent}/node_modules/@earendil-works/$dep \
        pi-advisor-flow/node_modules/@earendil-works/$dep
    done
    ln -s ${piAgent}/node_modules/typebox pi-advisor-flow/node_modules/typebox

    # bun wants a writable home for its cache and must not reach the network.
    HOME=$(mktemp -d) BUN_INSTALL_CACHE_DIR=$(mktemp -d) \
      bun test --cwd pi-advisor-flow

    rm -rf pi-advisor-flow/node_modules

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out

    cp -r minimalcc-pi $out/minimalcc-pi
    mkdir -p $out/minimalcc-pi/node_modules/@earendil-works
    ln -s ${piAgent} \
      $out/minimalcc-pi/node_modules/@earendil-works/pi-coding-agent
    ln -s ${piAgent}/node_modules/@earendil-works/pi-ai \
      $out/minimalcc-pi/node_modules/@earendil-works/pi-ai

    cp -r pi-advisor-flow $out/pi-advisor-flow

    cp -r session-headers $out/session-headers

    runHook postInstall
  '';

  meta = with lib; {
    description = "Pi extensions (minimalcc-pi fork, pi-advisor-flow fork, session-headers) linked into ~/.pi/agent/extensions";
    license = licenses.mit;
    platforms = platforms.linux;
  };
}
