{ lib
, buildNpmPackage
, fetchFromGitHub
, nodejs
, python3
, gcc
, gnumake
,
}:
let
  version = "2.9.0";

  repoSrc = fetchFromGitHub {
    owner = "tobi";
    repo = "qmd";
    rev = "v${version}";
    sha256 = "sha256-EMBy/6UJQhp0C/kTwnxc0eXnb4iDH6TEK/FaZH4fhRU=";
  };

  # package-lock.json generated locally from v2.5.3 source:
  #   curl -sL https://github.com/tobi/qmd/archive/refs/tags/v2.5.3.tar.gz | tar xz
  #   cd qmd-2.5.3 && rm -f pnpm-lock.yaml bun.lock bun.lockb
  #   npm install --package-lock-only
  npmLockfile = ./qmd-package-lock.json;
in
buildNpmPackage {
  pname = "qmd";
  inherit version nodejs;

  src = repoSrc;

  nativeBuildInputs = [
    python3
    gcc
    gnumake
  ];

  # Replace the pnpm/bun lockfiles with the npm lockfile.
  prePatch = ''
    rm -f pnpm-lock.yaml bun.lock bun.lockb
    cp ${npmLockfile} package-lock.json
  '';

  # The build script runs `tsc -p tsconfig.build.json` then patches the
  # CLI shebang. Native addons (better-sqlite3, node-llama-cpp, sqlite-vec,
  # tree-sitter-*) are compiled via node-gyp during npm rebuild.
  buildPhase = ''
    node scripts/build.mjs
  '';

  # Set this to the hash printed by the build error, or leave as "" to
  # get a placeholder derivation that prints the correct hash.
  npmDepsHash = "sha256-DyQphzSeU9Lw+ySUgXPebnn8wfpOC43suOmYwJEDXYs=";

  meta = with lib; {
    description = "On-device hybrid search for markdown files with BM25, vector search, and LLM reranking";
    homepage = "https://github.com/tobi/qmd";
    license = licenses.mit;
    platforms = platforms.linux ++ platforms.darwin;
    mainProgram = "qmd";
  };
}
