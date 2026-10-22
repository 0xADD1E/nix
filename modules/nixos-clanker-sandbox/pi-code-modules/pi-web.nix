{ lib
, buildNpmPackage
, fetchFromGitHub
, jq
, nodejs
, python3
, gcc
, gnumake
,
}:
let
  version = "1.202610.4";

  # Fetch the full source from GitHub (includes package-lock.json + src/).
  src = fetchFromGitHub {
    owner = "jmfederico";
    repo = "pi-web";
    rev = "v${version}";
    sha256 = "sha256-vais01tSik8UfF31nYnDSdhMbYnjMphT2oz3S+giaP4=";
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
  npmDepsHash = "sha256-D81YfrSik6wNOC7srN5XyedwukQs7DHZm/71v/HelMw=";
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

  # Add missing integrity hashes to the lockfile (inherited by fetchNpmDeps).
  inherit lockfileIntegrityPatch;
  postPatch = lockfileIntegrityPatch;

  # node-pty requires native C++ compilation via node-gyp during npm rebuild.
  nativeBuildInputs = [
    python3
    gcc
    gnumake
  ];

  meta = with lib; {
    description = "Web UI for persistent Pi Coding Agent sessions in real workspaces";
    homepage = "https://pi-web.dev/";
    license = licenses.mit;
    platforms = platforms.linux ++ platforms.darwin;
    mainProgram = "pi-web-server";
  };
}
