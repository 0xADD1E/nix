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
  version = "1.202607.3";

  # Fetch the full source from GitHub (includes package-lock.json + src/).
  src = fetchFromGitHub {
    owner = "jmfederico";
    repo = "pi-web";
    rev = "v${version}";
    sha256 = "sha256-sy3V0Z0Ft2ECyAX1y29OKxD7bi1guNn5OF9eOW2kY3E=";
  };

  # Three nested @earendil-works packages inside pi-coding-agent are missing
  # integrity fields in the lockfile (npm omits them for nested peer packages
  # it didn't resolve itself). Apply them in postPatch so the same fix is
  # inherited by fetchNpmDeps, keeping the cached and source lockfiles in sync.
  lockfileIntegrityPatch = ''
    ${jq}/bin/jq '
      .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-agent-core"].integrity
        = "sha512-Z3kloziJIE2dmrisRckZX8zDca/gIv9/YdFAzeoqpHiLV2wsni6bL4hInNSjVKLbqT+4kqLIkph2JQLKvSepjg=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-ai"].integrity
        = "sha512-3WFYRhEp3lQB3444EhPMBcM7zSaEUE3eJgHOR7s4081NLqbw/FsWilIKWXSua0Gv3sRr7m9xMidR3pPDE7jI/A=="
      | .packages["node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-tui"].integrity
        = "sha512-9yN8hALfKaxZq7n54EMxqhFCWnMi6LHkraMJ/1YjHiATq75XrI6XDMVppn9EDtiK7Fks8hUe1SDXUTrIvwRWfQ=="
    ' package-lock.json > package-lock.json.tmp
    mv package-lock.json.tmp package-lock.json
  '';

  # npm dependency hash — recompute when package-lock.json changes:
  #   nix run .#update-npm-deps-hash
  npmDepsHash = "sha256-L0tZCzEB33wKsgP44e9eQ/YawONsuUl7QYK538umJUw=";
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
