{ lib
, buildGo127Module
, buildNpmPackage
, fetchFromGitHub
, makeShellWrapper
, bun
,
}:

let
  pname = "vigolium";
  version = "0.5.4";

  src = fetchFromGitHub {
    owner = "vigolium";
    repo = "vigolium";
    rev = "v${version}";
    sha256 = "sha256-rGJvbuSgsksz08Lt2maG6ncRUwot8J2K1U/R2PuO2Sc=";
  };

  # Pre-generated package-lock.json (npm v3) for platform/vigolium-audit/.
  # The audit project ships only a bun.lock (which buildNpmPackage can't
  # parse); this lockfile was generated from package.json via
  # `npm install --package-lock-only` so buildNpmPackage's npmDeps
  # derivation can pre-fetch all dependencies reproducibly.
  npmLockfile = ./vigolium-audit-package-lock.json;

  # Same treatment for platform/jstangle/ (ships only bun.lock). Two files are
  # needed because jstangle's package.json contains npm `overrides` that pin
  # the @babel/* packages to exact versions while its direct dependencies use
  # ranges (e.g. "^7.29.7") — npm refuses to generate a lockfile for that
  # combination (EOVERRIDE). jstanglePkgJson is the package.json with those
  # five direct deps pinned to the exact override versions; the lockfile was
  # generated from that file, so both are copied in postPatch to keep
  # package.json and package-lock.json in sync for `npm ci`.
  jstanglePkgJson = ./vigolium-jstangle-package.json;
  jstangleLockfile = ./vigolium-jstangle-package-lock.json;

  # ---------------------------------------------------------------------------
  # vigolium-audit harness (embedded)
  # ---------------------------------------------------------------------------
  # The autonomous agentic security-audit engine lives in
  # platform/vigolium-audit/ — a TypeScript/Bun project whose CLI drives
  # Claude Code and OpenAI Codex through a multi-agent audit pipeline
  # (advisory gathering → candidate surfacing → attack-path debatability →
  # false-positive elimination → exploitability verdicts).
  #
  # Upstream ships the `_bin/vigolium-audit*` files in the .gitignore; the
  # binary is built via `bun run build` (build.ts), packed by blobpack into
  # pkg/audit/bin/_bin/vigolium-audit.{zst,pin}, which
  # pkg/audit/bin/embed.go picks up via `//go:embed all:_bin`. This
  # derivation reproduces that build so the audit engine is embedded into
  # the Go binary instead of an empty _bin, making `vigolium audit` /
  # `vigolium agent …` functional out of the box (packing happens in the Go
  # build's preBuild below).
  #
  # Dependency handling: `bun install` cannot reach the npm registry from
  # the Nix sandbox (bun's HTTP client is blocked), but `npm` works fine.
  # We therefore use buildNpmPackage — whose npmDeps derivation pre-fetches
  # every npm package into a hashed, reproducible cache — and copy the
  # pre-generated package-lock.json into the source tree during postPatch.
  # The npmConfigHook (a postPatchHook) then installs node_modules from the
  # cache, and our custom buildPhase compiles with `bun build --compile`,
  # which only reads from node_modules (no network needed).
  # ---------------------------------------------------------------------------
  vigoliumAudit = buildNpmPackage {
    pname = "vigolium-audit";
    version = "embedded";

    src = "${src}/platform/vigolium-audit";

    # Hash of the npmDeps (pre-fetched node_modules) cache.  Determined by
    # building once with lib.fakeSha256 and copying the reported hash.
    npmDepsHash = "sha256-wPm70Jud8QUpRT0ymc7uEEiYhmd5m76vaG4qbdLEPS0=";

    # buildNpmPackage nativelyBuildInputs npm+nodejs; add bun for the
    # actual compilation step.
    nativeBuildInputs = [ bun ];

    # The audit project ships only bun.lock, not package-lock.json.
    # Copy the pre-generated lockfile from the project source tree so
    # npmConfigHook's consistency check against npmDeps passes.
    # This runs in postPatch, before npmConfigHook (a postPatchHook).
    postPatch = ''
      cp ${npmLockfile} ./package-lock.json
    '';

    # Override the build phase: skip `npm run build` and compile the
    # standalone binary with bun instead.  node_modules is already
    # populated by npmConfigHook from the cached npmDeps.
    buildPhase = ''
      runHook preBuild

      # Generate SDK-neutral content variants from the Markdown sources
      # and the bundled content JSON. Both are consumed at compile time
      # by content-loader.ts so the standalone binary is self-contained.
      # transform-content.ts → src/content/sdk-variants/ (neutralises
      #   Claude-Code-flavoured markup for the codex CLI)
      # bundle-content.ts    → src/content-bundle.json (single JSON blob
      #   imported at compile time so the standalone binary is self-contained)
      bun run scripts/transform-content.ts
      bun run scripts/bundle-content.ts

      # Detect the host platform.  bun --compile --target can only emit
      # binaries for the current OS/arch — it cannot cross-compile, which
      # matches the single-host-blob go:embed model.
      arch=$(uname -m)
      os=$(uname -s | tr '[:upper:]' '[:lower:]')
      case "$arch" in
        x86_64)  arch=x64   ;;
        aarch64) arch=arm64 ;;
        *)       echo "unsupported arch: $arch"; exit 1 ;;
      esac

      if [ "$os" != "linux" ] && [ "$os" != "darwin" ]; then
        echo "unsupported os: $os"; exit 1
      fi

      mkdir -p dist
      VIGOLIUM_AUDIT_BUILD_NO_INSTALL=1 \
        bun build --compile \
          --target=bun-"$os"-"$arch" \
          src/index.ts \
          --outfile=dist/vigolium-audit-"$os"-"$arch"

      runHook postBuild
    '';

    # Override the install phase: copy the compiled binary to $out.
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp dist/vigolium-audit-* "$out/vigolium-audit"
      chmod +x "$out/vigolium-audit"
      runHook postInstall
    '';

    meta = with lib; {
      description = "vigolium-audit: autonomous agentic security audit harness (embedded into vigolium)";
      platforms = platforms.linux ++ platforms.darwin;
    };
  };

  # ---------------------------------------------------------------------------
  # jstangle host helper (embedded)
  # ---------------------------------------------------------------------------
  # The JavaScript intelligence engine (deobfuscate/beautify/AST-parse JS
  # bundles to extract hidden endpoints) lives in platform/jstangle/ — a
  # TypeScript/Bun project. The Go binary embeds the per-platform helper via
  # `//go:embed jstangle/jstangle-<os>-<arch>.{zst,pin}` in
  # internal/resources/deparos/; upstream builds it with `make
  # build-jstangle-current` (bun run scripts/build-binaries.ts --host) and
  # packs it (blobpack) into internal/resources/deparos/jstangle/. Without a real
  # helper (i.e. when building with `-tags jstangle_stub`) the embedded
  # binary is empty and `vigolium doctor` reports "unsupported platform for
  # jstangle".
  #
  # This derivation reproduces the upstream host-helper build (same sandbox
  # npm-via-buildNpmPackage trick as vigolium-audit). `--host` only targets
  # the current OS/arch — bun --compile cannot cross-compile, which matches
  # the single-host-blob go:embed model.
  # ---------------------------------------------------------------------------
  jstangle = buildNpmPackage {
    pname = "jstangle";
    version = "embedded";

    src = "${src}/platform/jstangle";

    # Hash of the npmDeps (pre-fetched node_modules) cache.  Determined by
    # building once with lib.fakeSha256 and copying the reported hash.
    npmDepsHash = "sha256-LOgahbR/PzBCCDzD7kSsIT/8XO3INeSNg54Dui2+IWU=";

    nativeBuildInputs = [ bun ];

    # Replace package.json (pin @babel/* direct deps to the exact override
    # versions — see jstanglePkgJson above) and add the pre-generated
    # package-lock.json so npmDeps/npm ci run against a consistent pair.
    # This runs in postPatch, which fetchNpmDeps also inherits, so the npm
    # cache is built from the lockfile too.
    postPatch = ''
      cp ${jstanglePkgJson} ./package.json
      cp ${jstangleLockfile} ./package-lock.json
    '';

    # Override the build phase: skip `npm run build` and compile the host
    # standalone binary with bun instead.  node_modules is already populated
    # by npmConfigHook from the cached npmDeps.
    buildPhase = ''
      runHook preBuild

      # Detect the host platform.  bun --compile --target can only emit
      # binaries for the current OS/arch — it cannot cross-compile.
      arch=$(uname -m)
      os=$(uname -s | tr '[:upper:]' '[:lower:]')
      case "$arch" in
        x86_64)  arch=x64   ;;
        aarch64) arch=arm64 ;;
        *)       echo "unsupported arch: $arch"; exit 1 ;;
      esac

      if [ "$os" != "linux" ] && [ "$os" != "darwin" ]; then
        echo "unsupported os: $os"; exit 1
      fi

      mkdir -p bin
      # build-binaries.ts fingerprints the source tree, embeds version/
      # timestamp/commit definitions, and runs `bun build src/cli.ts
      # --compile --target=bun-<os>-<arch>` producing bin/jstangle-<os>-<arch>
      # (e.g. bin/jstangle-linux-amd64 — the exact name go:embed expects).
      bun run scripts/build-binaries.ts --host

      runHook postBuild
    '';

    # Override the install phase: copy the compiled binary to $out.
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp bin/jstangle-* "$out/jstangle"
      chmod +x "$out/jstangle"
      runHook postInstall
    '';

    meta = with lib; {
      description = "jstangle: JavaScript deobfuscation/AST host helper (embedded into vigolium)";
      platforms = platforms.linux ++ platforms.darwin;
    };
  };

in
buildGo127Module (finalAttrs: {
  pname = "vigolium";
  version = "0.5.4";

  src = src;

  # Only the vigolium CLI (what upstream's goreleaser ships). Without this
  # buildGoModule installs every main package in the tree, which since v0.5
  # includes build tools like blobpack and a ~200 MB swaggergen next to the
  # dev-only covmerge/secretgen.
  subPackages = [ "cmd/vigolium" ];

  # Local patch: adds a cookie_jar (string) parameter to the web_fetch agent
  # tool (pkg/olium/tool/web.go). Naming a jar attaches an in-memory
  # cookie jar (via a per-call client shallow copy, so cookies set on
  # intermediate redirect hops are captured too) that persists cookies
  # across fetches for the lifetime of the agent run — e.g. a login's
  # Set-Cookie is carried into later authenticated fetches under the same
  # name. In-memory only: no disk writes, IsReadOnly semantics unchanged.
  # Also adds unit tests (pkg/olium/tool/web_test.go) and updates the
  # tool table in docs/agentic-scan/olium-agent.md.
  patches = [ ./vigolium-cookie-jar.patch ];

  # The audit harness and jstangle host helper are built separately above and
  # staged into their go:embed paths before the Go build proceeds.
  #
  # Since v0.5 upstream embeds both helpers zstd-compressed: go:embed expects
  # <base>.zst plus a <base>.pin JSON pin (sha256/size/platform of the
  # UNCOMPRESSED executable), both written by the in-tree packer
  # internal/tools/blobpack — the same tool upstream's `make
  # build-jstangle-current` / build/scripts/stage-audit-blob.sh run. The raw
  # executables are never staged: `go:embed all:_bin` would embed the raw
  # audit binary too, and the runtime only reads the .zst/.pin pair.
  # blobpack's -platform check refuses a helper built for another os/arch.
  # It runs here (after configurePhase has linked vendor/), never in the
  # goModules derivation — see overrideModAttrs below.
  preBuild = ''
    platform="$(go env GOOS)/$(go env GOARCH)"
    go build -o "$TMPDIR/blobpack" ./internal/tools/blobpack

    # vigolium-audit -> pkg/audit/bin/_bin/vigolium-audit.{zst,pin}
    mkdir -p pkg/audit/bin/_bin
    "$TMPDIR/blobpack" -in ${vigoliumAudit}/vigolium-audit \
      -out pkg/audit/bin/_bin/vigolium-audit -platform "$platform"

    # jstangle -> internal/resources/deparos/jstangle/jstangle-<os>-<arch>.{zst,pin}
    # (the platform-specific go:embed path; gitignored upstream, so it does
    # not exist in the source tree).
    mkdir -p internal/resources/deparos/jstangle
    "$TMPDIR/blobpack" -in ${jstangle}/jstangle \
      -out "internal/resources/deparos/jstangle/jstangle-$(go env GOOS)-$(go env GOARCH)" \
      -platform "$platform"
  '';

  # buildGoModule's goModules (vendor) derivation inherits preBuild. The
  # staging above needs vendor/ (go build -mod=vendor) and the helper builds,
  # neither of which the vendoring step has or needs, so drop it there.
  overrideModAttrs = _: _: { preBuild = ""; };

  vendorHash = "sha256-qKeOhYv8q4hYs7d7ikVkVbe/QdKPLYeHZ3uqRGJs+7s=";

  ldflags = [
    "-s"
    "-w"
    "-X"
    "github.com/vigolium/vigolium/pkg/cli.Version=v${finalAttrs.version}"
  ];

  doCheck = false;

  # Default PI_CODING_AGENT_DIR to $HOME/.vigolium/pi-agent. 
  nativeBuildInputs = [ makeShellWrapper ];
  postFixup = ''
    wrapProgram "$out/bin/vigolium" \
      --run '[ -n "$PI_CODING_AGENT_DIR" ] || export PI_CODING_AGENT_DIR="$HOME/.vigolium/pi/agent" && [ -n "$PIOLIUM_HOME" ] || export PIOLIUM_HOME="$HOME/.vigolium/pi"'
  '';

  meta = with lib; {
    description = "High-fidelity web vulnerability scanner with native and agentic AI scanning";
    homepage = "https://github.com/vigolium/vigolium";
    changelog = "https://github.com/vigolium/vigolium/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = licenses.agpl3Plus;
    platforms = platforms.linux ++ platforms.darwin;
    mainProgram = "vigolium";
  };
})
