{ inputs, config, pkgs, unstablePkgs, ... }:
let
  clankerPackages = {
    piweb = pkgs.callPackage ./pi-code-modules/pi-web.nix { };
    qmd = pkgs.callPackage ./pi-code-modules/qmd.nix { };
    vigolium = pkgs.callPackage ./pi-code-modules/vigolium.nix { };
    excel-mcp-server = pkgs.callPackage ./pi-code-modules/excel-mcp-server.nix { };
  };
in
{
  containers.clanker-sandbox = {
    ephemeral = true;
    autoStart = true;
    nixpkgs = inputs.nixpkgs;
    bindMounts = {
      "/home/kaja/Documents" = { hostPath = "/home/kaja/Documents/Sandbox/Documents"; isReadOnly = false; };
      "/home/kaja/.local" = { hostPath = "/home/kaja/Documents/Sandbox/.local"; isReadOnly = false; };
      "/home/kaja/.claude" = { hostPath = "/home/kaja/Documents/Sandbox/.claude"; isReadOnly = false; };
      "/home/kaja/.pi" = { hostPath = "/home/kaja/Documents/Sandbox/.pi"; isReadOnly = false; };
      "/home/kaja/.vigolium" = { hostPath = "/home/kaja/Documents/Sandbox/.vigolium"; isReadOnly = false; };
      "/home/kaja/.cache" = { hostPath = "/home/kaja/Documents/Sandbox/.cache"; isReadOnly = false; };
    };
    config = { pkgs, lib, ... }: {
      # Nix Setup
      boot.isNspawnContainer = true;
      console.enable = true;
      nix.nixPath = config.nix.nixPath;
      system.stateVersion = "26.05";
      nix.package = pkgs.lixPackageSets.stable.lix;
      nix.settings.experimental-features = [ "nix-command" "flakes" ];
      programs.nix-ld.enable = true;
      nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "claude-code" ];
      nix.settings.trusted-users = [ "kaja" ];
      users.users.kaja = {
        description = "Karolina Liskova";
        extraGroups = [ "wheel" ];
        isNormalUser = true;
        password = "kaja";
      };

      # Clanker Tools
      imports = [
        (import ./pi-code-modules/pi-web-service.nix)
        (import ./pi-code-modules/vigolium-service.nix)
      ];
      services.piweb = {
        enable = true;
        port = 8504;
        package = clankerPackages.piweb;
      };
      services.vigolium = {
        enable = true;
        port = 9002;
        package = clankerPackages.vigolium;
        #host = "0.0.0.0";
        #extraOptions = [ "--scan-on-receive"  ];
      };

      environment.sessionVariables = {
        ANTHROPIC_BASE_URL = "https://aperture.tail5410ad.ts.net";
      };
      environment.systemPackages = [
        unstablePkgs.pi-coding-agent
        clankerPackages.piweb
        clankerPackages.qmd
        clankerPackages.vigolium
        clankerPackages.excel-mcp-server
        # For login
        pkgs.claude-code
      ] ++ [
        # Extensions & Dev Tools
        pkgs.agent-browser
        pkgs.chromium
        pkgs.bun
        pkgs.nodejs
        pkgs.direnv
        pkgs.xxd
        pkgs.bintools
        pkgs.python3
        pkgs.git
        pkgs.jq
        pkgs.ripgrep
        pkgs.htop
        pkgs.curlFull
        pkgs.watch
        pkgs.file
        pkgs.neovim
        pkgs.findutils
      ];

      programs.direnv.enable = true;
    };
  };
}
