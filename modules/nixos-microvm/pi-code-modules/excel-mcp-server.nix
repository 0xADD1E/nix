{ lib
, buildGoModule
, fetchFromGitHub
,
}:
let
  version = "0.12.0";

  src = fetchFromGitHub {
    owner = "negokaz";
    repo = "excel-mcp-server";
    rev = "v${version}";
    hash = "sha256-ESHzC4AFGDSXr7taUpXx0JGP4nO4ic2RRfU4xGArLiE=";
  };
in
buildGoModule {
  pname = "excel-mcp-server";
  inherit version src;

  # vendorHash computed via:
  #   nix build .#excel-mcp-server  (with vendorHash = "dummy" first)
  vendorHash = "sha256-LHAarv4u0serc13Go1cTmBYFhWJPL3mBfxHnSimAwRs=";

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
  ];

  meta = with lib; {
    description = "MCP server that reads and writes spreadsheet data to MS Excel files";
    homepage = "https://github.com/negokaz/excel-mcp-server";
    license = licenses.mit;
    platforms = platforms.linux ++ platforms.darwin;
    mainProgram = "excel-mcp-server";
  };
}
