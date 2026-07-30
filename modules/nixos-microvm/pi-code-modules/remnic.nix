{ lib
, stdenv
, fetchFromGitHub
, fetchPnpmDeps
, makeWrapper
, nodejs_22
, pnpm_11
, pnpmConfigHook
, python3
, gcc
, gnumake
,
}:
let
  version = "9.38.1";

  src = fetchFromGitHub {
    owner = "joshuaswarren";
    repo = "remnic";
    rev = "v${version}";
    sha256 = "sha256-CiJON+FI0vRJRAw20m2JE+sBeFPlmeccvZDdNQGWnbM=";
  };

  pnpmDeps = fetchPnpmDeps {
    pname = "remnic";
    inherit src;
    pnpm = pnpm_11;
    fetcherVersion = 4;
    hash = "sha256-ApJDn5pxCB+kkvrI2qB1GEKwXrC//ppCGmZex5S26mk=";
    pnpmInstallFlags = [ "--config.auto-install-peers=false" ];
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "remnic";
  inherit version src;

  nativeBuildInputs = [
    nodejs_22
    pnpm_11
    pnpmConfigHook
    python3
    gcc
    gnumake
    makeWrapper
  ];

  inherit pnpmDeps;

  # Set autoInstallPeers to match the lockfile (pnpm 11 defaults to true,
  # but the lockfile was created with it set to false).
  prePnpmInstall = ''
    export pnpm_config_auto_install_peers=false
  '';

  # The pnpm build hook is too generic; use explicit build phase.
  dontNpmBuild = true;

  buildPhase = ''
    runHook preBuild

    # Build @remnic/core first (required by root workspace)
    cd packages/remnic-core
    NODE_OPTIONS="--max-old-space-size=8192" pnpm exec tsup
    cd ../..

    # Build root workspace (tsup)
    pnpm exec tsup

    # Copy admin console assets
    if [ -f scripts/copy-admin-console.mjs ]; then
      node scripts/copy-admin-console.mjs || true
    fi

    # Build CLI package
    cd packages/remnic-cli
    pnpm exec tsup
    cd ../..

    # Build standalone server package
    cd packages/remnic-server
    pnpm exec tsup
    cd ../..

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/remnic/bin" "$out/lib/remnic/dist"

    # CLI package bins - the launcher resolves ../dist/index.js relative to __dirname
    if [ -f packages/remnic-cli/bin/remnic.cjs ]; then
      cp packages/remnic-cli/bin/remnic.cjs "$out/lib/remnic/bin/remnic"
      chmod +x "$out/lib/remnic/bin/remnic"
    fi
    if [ -f packages/remnic-cli/bin/engram.cjs ]; then
      cp packages/remnic-cli/bin/engram.cjs "$out/lib/remnic/bin/engram"
      chmod +x "$out/lib/remnic/bin/engram"
    fi

    # Copy CLI dist/ next to the bins so ../dist/index.js resolves
    if [ -d packages/remnic-cli/dist ]; then
      cp -r packages/remnic-cli/dist/. "$out/lib/remnic/dist/"
    fi

    # Copy built dist/ from root (the library)
    cp -r dist/. "$out/dist/"

    # Copy built dist/ from workspace packages that have them
    mkdir -p "$out/packages"
    for pkg in packages/*/; do
      if [ -d "$pkg/dist" ]; then
        mkdir -p "$out/packages/$(basename "$pkg")"
        cp -r "$pkg/dist" "$out/packages/$(basename "$pkg")/"
      fi
    done

    # Copy openclaw plugin manifest
    if [ -f openclaw.plugin.json ]; then
      cp openclaw.plugin.json "$out/"
    fi

    # Copy admin-console/ so the symlink from packages/remnic-core/admin-console
    # (-> ../../admin-console) resolves correctly
    cp -a admin-console "$out/"

    # Copy packages/ first so pnpm workspace symlinks in node_modules resolve
    # Use cp -a to preserve symlinks (pnpm workspace links are relative)
    cp -a packages "$out/"
    cp -a node_modules "$out/"

    # Patch shebangs in CLI binaries so they find node in Nix
    patchShebangs "$out/lib/remnic/bin"

    # Wrap the CLI binaries so they're accessible from $out/bin/
    mkdir -p "$out/bin"
    for bin in "$out/lib/remnic/bin"/*; do
      base=$(basename "$bin")
      makeWrapper "${nodejs_22}/bin/node" "$out/bin/$base" \
        --add-flags "$bin"
    done

    # Install the standalone server binary (ESM, needs full packages/ on disk
    # for workspace imports). Wrap it so node is on PATH and CWD is set.
    if [ -f packages/remnic-server/bin/remnic-server.js ]; then
      makeWrapper "${nodejs_22}/bin/node" "$out/bin/remnic-server" \
        --add-flags "" \
        --add-flags "$out/packages/remnic-server/bin/remnic-server.js"
    fi
    if [ -f packages/remnic-server/bin/engram-server.js ]; then
      makeWrapper "${nodejs_22}/bin/node" "$out/bin/engram-server" \
        --add-flags "" \
        --add-flags "$out/packages/remnic-server/bin/engram-server.js"
    fi

    runHook postInstall
  '';

  meta = with lib; {
    description = "Local-first AI agent memory plugin for OpenClaw and other coding agents";
    homepage = "https://github.com/joshuaswarren/remnic";
    license = licenses.mit;
    platforms = platforms.linux ++ platforms.darwin;
    mainProgram = "remnic";
  };
})
