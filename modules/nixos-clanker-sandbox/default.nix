{ inputs, config, pkgs, unstablePkgs, ... }:
let
  clankerPackages = {
    # To sync over new clanker-generated changes
    # rsync --exclude flake.lock --exclude flake.nix --exclude update.sh --exclude .gitignore -r ~/Documents/Sandbox/Documents/pi-code-modules/ ./modules/nixos-clanker-sandbox/pi-code-modules/
    qmd = pkgs.callPackage ./pi-code-modules/qmd.nix { };
    vigolium = pkgs.callPackage ./pi-code-modules/vigolium.nix { };
    excel-mcp-server = pkgs.callPackage ./pi-code-modules/excel-mcp-server.nix { };
    piweb = unstablePkgs.callPackage ./pi-code-modules/pi-web.nix { };
    pi-extensions = unstablePkgs.callPackage ./pi-code-modules/pi-extensions/pi-extensions.nix { };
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
      "/home/kaja/nuclei-templates" = { hostPath = "/home/kaja/Documents/Sandbox/.nuclei-templates"; isReadOnly = false; };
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
        (import ./pi-code-modules/home-config-files.nix)
        (import ./pi-code-modules/pi-extensions/pi-extensions-service.nix)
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
      services.piExtensions = {
        enable = true;
        package = clankerPackages.pi-extensions;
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
        # For vigolium audit w/ self-hosted only
        pkgs.codex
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
        pkgs.git-lfs
        pkgs.jq
        pkgs.ripgrep
        pkgs.htop
        pkgs.curlFull
        pkgs.watch
        pkgs.file
        pkgs.neovim
        pkgs.findutils
      ];

      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
      };

      services.homeConfigFiles = {
        enable = true;
        files.".codex/config.toml" = {
          user = "kaja";
          group = "users";
          text = ''
            model_provider = "aperture"
            model = "poolside/Laguna-S-2.1"

            [model_providers.aperture]
            name = "Aperture Proxy"
            base_url = "https://aperture.tail5410ad.ts.net/v1"
            wire_api = "responses"
          '';
        };
        files.".claude.json" = {
          user = "kaja";
          group = "users";
          text = ''
            {
              "firstStartTime": "2026-08-28T11:01:39.581Z",
              "machineID": "b2c671a5619a2e0524df4c8bdcf8f619f8e498e88c6c3e5d599717a60524d4ff",
              "opusProMigrationComplete": true,
              "sonnet1m45MigrationComplete": true,
              "seenNotifications": {},
              "migrationVersion": 13,
              "userID": "e93dbf4829664fdfe7119c386ede2d9f3ae4515a7a2a0b43ef82bcb3cae6684e",
              "oauthAccount": {
                "accountUuid": "70f05a98-4069-4598-95df-9e5d14bc9424",
                "emailAddress": "kaja.liskova@alchemymarkets.com",
                "organizationUuid": "8f0ea04c-eb11-4ce5-ba00-aa611448ed42",
                "hasExtraUsageEnabled": true,
                "billingType": "stripe_subscription",
                "accountCreatedAt": "2026-06-12T13:13:02.132064Z",
                "subscriptionCreatedAt": "2026-01-21T15:35:34.540637Z",
                "ccOnboardingFlags": {},
                "claudeCodeTrialEndsAt": null,
                "claudeCodeTrialDurationDays": null,
                "seatTier": "team_tier_1",
                "displayName": "Kaja",
                "profileFetchedAt": 1787916125347,
                "organizationRole": "owner",
                "workspaceRole": null,
                "organizationName": "Alchemymarkets",
                "organizationType": "claude_team",
                "organizationRateLimitTier": "default_raven",
                "userRateLimitTier": "default_claude_max_5x"
              },
              "claudeCodeFirstTokenDate": "2026-07-29T13:37:18.444078Z",
              "clientDataCacheSlots": {
                "bi1-19e00ccf09ea3d3d": {
                  "data": {
                    "cedar_lagoon": {
                      "claude-fable": true,
                      "claude-mythos": true
                    },
                    "cedar_basin": "2027-08-31"
                  },
                  "at": 1787916126098
                }
              },
              "additionalModelOptionsCache": [
                {
                  "value": "claude-fable-5[1m]",
                  "label": "Fable",
                  "description": "Fable 5 · Most capable for your hardest and longest-running tasks · Uses your limits ~2× faster than Opus"
                }
              ],
              "additionalModelCostsCache": {},
              "modelAccessCache": [],
              "autoCompactWindowsCache": null,
              "hasCompletedOnboarding": true,
              "lastOnboardingVersion": "2.1.187"
            }
          '';
        };
      };
    };
  };
}
