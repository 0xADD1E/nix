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
  version = "1.202609.0";

  # Fetch the full source from GitHub (includes package-lock.json + src/).
  src = fetchFromGitHub {
    owner = "jmfederico";
    repo = "pi-web";
    rev = "v${version}";
    sha256 = "sha256-rmJDHCdcIoMyhTuJfAJOut/rwd4KoKQ8Qt3/HKGxfLM=";
  };

  # Some packages in the upstream lockfile are missing integrity
  # fields (npm omits them for nested peer packages it didn't
  # resolve itself); the npm fetcher rejects those. Apply them in
  # postPatch so the same fix is inherited by fetchNpmDeps, keeping
  # the cached and source lockfiles in sync.
  lockfileIntegrityPatch = ''
    ${jq}/bin/jq '
      .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/chord"].integrity = "sha512-VDlkEC3dhCzQ5fcyH1OhG19dq+6jCn+rqc/iXFivwDYGR5anwo2RCiXij9PpHhqNR5GuhhE+Er69Zi1Sn4eY6w=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-agent-core"].integrity = "sha512-hIXIP3eAWueAYiAl8aMvWCvvZ8Q5gT3Dip5bE5uJyIGh4+YlWRjtMLI4BaeoXoSs93zndjue61u1B/vhefLnuA=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-ai"].integrity = "sha512-+VgVIJDkDO2efYJKEEqvPTH4zmnIaXdAppGbO+vKFA9qy5PdhFiAenuFAkU+oiCSfOC4dMHDyrjdQeL4ZoC5CQ=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-telemetry"].integrity = "sha512-Bg/YN6kA7Swja/NQxka8xFdecb4E/auIEGF2G5A25EaQXhRnPj300/7/KpgsDDMYUzHTDAv4RyUxaQPJKW81Rw=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-tui"].integrity = "sha512-OIzw9efInmO4WOBnD4TxcTdBjmzvYJpzslkgoUro946nEGoYWg5rwv1p4fDt3/JvMx9QybryUCUwlm7j8Dreig=="
    ' package-lock.json > package-lock.json.tmp
    mv package-lock.json.tmp package-lock.json
  '';

  # npm dependency hash — recompute when package-lock.json changes:
  #   nix run .#update-npm-deps-hash
  npmDepsHash = "sha256-yK4qdnpYDKYLvXeIAs5SBQmO9UsKub/QMuTqXXqlWyw=";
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
