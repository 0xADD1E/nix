/*
 * Example NixOS module for running remnic-server as a systemd service.
 *
 * Drop this into your configuration.nix or a separate module:
 *
 *   imports = [ ./remnic-service.nix ];
 *
 *   services.remnic = {
 *     enable = true;
 *     package = pkgs.callPackage ./remnic.nix { nodejs_22 = pkgs.nodejs_22; };
 *     authToken = "your-secret-token";
 *     port = 4318;
 *     host = "127.0.0.1";
 *     dataDir = "/var/lib/remnic";
 *     openAIApiKey = "sk-...";  # optional – for LLM-based extraction
 *   };
 */

{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.services.remnic;
in
{
  options.services.remnic = {
    enable = mkEnableOption "Remnic memory server";

    package = mkOption {
      type = types.package;
      defaultText = literalMD "``pkgs.callPackage ./remnic.nix { nodejs_22 = pkgs.nodejs_22; }``";
      description = ''
        The remnic package to use. Should expose ``$out/bin/remnic-server``.
      '';
    };

    authToken = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = ''
        Bearer token for API authentication.
        All requests are rejected when this is not set.
        Generate one with ``remnic token generate``.
      '';
    };

    port = mkOption {
      type = types.port;
      default = 4318;
      description = "Port the server listens on.";
    };

    host = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "Bind address.";
    };

    dataDir = mkOption {
      type = types.path;
      default = "/var/lib/remnic";
      description = "Directory for remnic memory data and config.";
    };

    configPath = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = ''
        Path to a remnic config file (``remnic.config.json``).
        When null, the server uses defaults and env vars.
      '';
    };

    openAIApiKey = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "OpenAI API key for LLM-based memory extraction. Optional.";
    };

    extraEnv = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = "Extra environment variables passed to the server.";
    };

    extraPath = mkOption {
      type = types.listOf types.path;
      default = [ ];
      description = "Extra paths to put on $PATH";
    };
  };

  config = mkIf cfg.enable {
    # Dedicated user for the remnic service


    systemd.services.remnic = {
      description = "Remnic memory server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      serviceConfig = {
        Type = "simple";
        User = "kaja";
        Restart = "on-failure";
        RestartSec = 5;

        # Security hardening
        PrivateTmp = true;
        NoNewPrivileges = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];

        # Node.js memory limit
        Environment = [
          "NODE_ENV=production"
        ];
      };

      path = cfg.extraPath;

      # Build the full Environment from options
      environment = {
        REMNIC_AUTH_TOKEN = cfg.authToken;
        REMNIC_PORT = toString cfg.port;
        REMNIC_HOST = cfg.host;
        REMNIC_MEMORY_DIR = "${cfg.dataDir}/memory";
        OPENAI_API_KEY = cfg.openAIApiKey;
        REMNIC_ADMIN_CONSOLE_ENABLED = "true";
      } // cfg.extraEnv;

      # Set up config path if provided
      preStart = (optionalString (cfg.configPath != null) ''
        mkdir -p "${cfg.dataDir}"
        cp -n "${cfg.configPath}" "${cfg.dataDir}/remnic.config.json"
      '') + ''
        mkdir -p "${cfg.dataDir}/memory"
      '';

      script = ''
        exec ${cfg.package}/bin/remnic-server \
          ${optionalString (cfg.authToken != null) "--auth-token \"$REMNIC_AUTH_TOKEN\""} \
          --host "${cfg.host}" \
          --port ${toString cfg.port}
      '';
    };

    # Open firewall port if host is "0.0.0.0"
    networking.firewall.allowedTCPPorts =
      mkIf (cfg.host == "0.0.0.0") [ cfg.port ];
  };
}
