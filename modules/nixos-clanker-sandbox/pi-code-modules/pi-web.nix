{ lib
, buildNpmPackage
, fetchFromGitHub
, jq
, nodejs
, python3
, gcc
, gnumake
, makeWrapper
, coreutils
,
}:
let
  version = "1.202611.7";

  # Fetch the full source from GitHub (includes package-lock.json + src/).
  src = fetchFromGitHub {
    owner = "jmfederico";
    repo = "pi-web";
    rev = "v${version}";
    sha256 = "sha256-32Qht6IEDMOmLrFBG7uD11Ilv0EoX1MWAYNUKpVpBXA=";
  };

  # Some packages in the upstream lockfile are missing integrity
  # fields (npm omits them for nested peer packages it didn't
  # resolve itself); the npm fetcher rejects those. Apply them in
  # postPatch so the same fix is inherited by fetchNpmDeps, keeping
  # the cached and source lockfiles in sync.
  lockfileIntegrityPatch = ''
    ${jq}/bin/jq '.' package-lock.json > package-lock.json.tmp
    mv package-lock.json.tmp package-lock.json
  '';

  # npm dependency hash — recompute when package-lock.json changes:
  #   nix run .#update-npm-deps-hash
  npmDepsHash = "sha256-zn86IwUDSZmM4sQMp3GOCmrqlYbYmQuXW8xXpI13qDg=";
in
buildNpmPackage {
  pname = "pi-web";
  inherit version src npmDepsHash;

  inherit nodejs;

  # dist/ is built from src/ via `npm run build` during the build phase.
  dontNpmBuild = false;

  # Several runtime imports (e.g. @earendil-works/pi-coding-agent) live in
  # devDependencies of the published package. Skip the default prune step
  # so they stay in the output; consistent with what the npm tarball ships.
  dontNpmPrune = true;

  # npm needs to write cache metadata during install; the default cache
  # location is the read-only npm-deps store path.
  makeCacheWritable = true;

  # Local patches (rebased onto new releases by ./update.sh):
  #   pi-web-session-extension-filter.patch — per-session Pi extension
  #     disabling, used by the session-settings PI WEB plugin
  #     (./pi-web-plugins/session-settings).
  patches = [ ./pi-web-session-extension-filter.patch ];

  # Add missing integrity hashes to the lockfile (inherited by fetchNpmDeps).
  inherit lockfileIntegrityPatch;
  postPatch = lockfileIntegrityPatch;

  # node-pty requires native C++ compilation via node-gyp during npm rebuild.
  nativeBuildInputs = [
    python3
    gcc
    gnumake
    makeWrapper
  ];

  # Since 1.202610.5 upstream's bins are POSIX-sh launchers (dist/bin/*.sh)
  # that select a node/bun runtime at startup rather than plain JS entrypoints.
  # npmInstallHook assumes every bin is JS and emits `exec node <target>`
  # wrappers, so invoking one dies with ERR_UNKNOWN_FILE_EXTENSION ".sh".
  # Re-wrap the shell launchers to be executed directly, with the pinned nodejs
  # first on PATH: the launcher only falls back to /usr/bin, /usr/local/bin and
  # /opt/homebrew/bin when node is absent from PATH, none of which exist here.
  # coreutils comes along because the launcher shells out to dirname/readlink
  # to resolve its own location, so it must not depend on the caller's PATH.
  #
  # makeWrapper leaves argv0 alone, so $0 inside the launcher stays the real
  # store path of the .sh — its SCRIPT_DIR/--print-launcher resolution (and
  # hence dist/server/index.js lookup) keeps working.
  postInstall = ''
    pkgDir="$out/lib/node_modules/@jmfederico/pi-web"
    wrapped=0
    while read -r name target; do
      rm -f "$out/bin/$name"
      makeWrapper "$pkgDir/$target" "$out/bin/$name" \
        --prefix PATH : ${lib.makeBinPath [ nodejs coreutils ]}
      wrapped=$((wrapped + 1))
    done < <(${jq}/bin/jq -r \
      '.bin | to_entries[] | select(.value | endswith(".sh")) | "\(.key) \(.value)"' \
      "$pkgDir/package.json")

    if [ "$wrapped" -eq 0 ]; then
      echo "pi-web: no shell launchers found in package.json bin; the upstream" \
           "layout changed, so this re-wrap is stale — re-check it." >&2
      exit 1
    fi
  '';

  # Catch a broken bin layout at build time rather than at systemd start.
  # --print-runtime exercises runtime discovery *and* the entrypoint existence
  # check, then exits without booting the server. Run it with PATH scrubbed so
  # the check fails if the wrappers ever stop being self-contained.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    for name in pi-web pi-web-server pi-web-sessiond; do
      echo "checking $name launcher..."
      runtime=$(${coreutils}/bin/env -i PATH=/nonexistent "$out/bin/$name" --print-runtime)
      [ "$runtime" = node ] || {
        echo "pi-web: $name selected runtime '$runtime', expected 'node'" >&2
        exit 1
      }
    done
    runHook postInstallCheck
  '';

  meta = with lib; {
    description = "Web UI for persistent Pi Coding Agent sessions in real workspaces";
    homepage = "https://pi-web.dev/";
    license = licenses.mit;
    platforms = platforms.linux ++ platforms.darwin;
    mainProgram = "pi-web-server";
  };
}
