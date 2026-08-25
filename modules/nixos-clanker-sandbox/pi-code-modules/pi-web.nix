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
  version = "1.202608.1";

  # Fetch the full source from GitHub (includes package-lock.json + src/).
  src = fetchFromGitHub {
    owner = "jmfederico";
    repo = "pi-web";
    rev = "v${version}";
    sha256 = "sha256-Py60R6rzcn7KnX5f2jF341Qn8nNq1YuE6zUUpjknzK4=";
  };

  # Some packages in the upstream lockfile are missing integrity
  # fields (npm omits them for nested peer packages it didn't
  # resolve itself); the npm fetcher rejects those. Apply them in
  # postPatch so the same fix is inherited by fetchNpmDeps, keeping
  # the cached and source lockfiles in sync.
  lockfileIntegrityPatch = ''
    ${jq}/bin/jq '
      .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-agent-core"].integrity = "sha512-evyzXYWCLQGmcaBYHlmSku02r8qoN4SGI60GZABo6iV+H+nqX+P9ud8fEZ4GmRq9mUSREvvfX+w9dA9ThF9C6w=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-ai"].integrity = "sha512-wMsAdJMxuNri08vLqTyYVI201DQQezGhPSTkzYsHdw5dYX3rCNwEmSvpaAwhi7ELKI/2tE/CEgSWg/6iRxSgdQ=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-client"].integrity = "sha512-/V5hGHE4Zq+jG0GtwIB9PyBUOGd6gBLZ7lkQYFKchKnxYHeH3rmWC5xw4kpnZKKBuBuFTdLVbU9vEjlAGMMb2A=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-protocol"].integrity = "sha512-Ox1pciyeSPGEEUcxvR0/dJcrY7C6hrEGA8y71rOsvSIUlXN1Cbp/be/eoL71OGDBk5O97TeQPfWN6Ju/2Ehjww=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-telemetry"].integrity = "sha512-180/xGJtsq7IoR3p9EKWjRd0e9M4DkxInhlo9xyD7prDC7Qrhqq+nhvwrW0lFjPfXcEI2FSHmGCSyvSJE9GsaQ=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-tui"].integrity = "sha512-udeXFbgEhJ6JiB0uguwNVNkDy2FENfmtQwPcY+/iJ8GWeq18wkal1tKqa5YyeH0IqtX1vG0cGh8zfSYzyzVuLA=="
    ' package-lock.json > package-lock.json.tmp
    mv package-lock.json.tmp package-lock.json
  '';

  # npm dependency hash — recompute when package-lock.json changes:
  #   nix run .#update-npm-deps-hash
  npmDepsHash = "sha256-JIytuM2n9baARbFqQ0+6K5CF7L8r8q+Huy6UkU44XeU=";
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
