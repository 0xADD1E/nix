{ config, lib, pkgs, ... }:

let
  cfg = config.services.vigolium;
in
{
  options.services.vigolium = {
    enable = lib.mkEnableOption "Vigolium vulnerability scanner server";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./vigolium.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./vigolium.nix {}";
      description = "The Vigolium package to use";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Bind address for the Vigolium API server";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 9002;
      description = "Port for the Vigolium REST API server";
    };

    apiKey = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        API key for authenticating requests. If null, the server falls back
        to auto-generated key handling (see Vigolium docs for
        `vigolium config ls server.auth_api_key --force`).
      '';
    };

    dataDir = lib.mkOption {
      type = lib.types.path;
      defaultText = lib.mdDoc "/var/lib/vigolium";
      default = "/var/lib/vigolium";
      description = "Directory for Vigolium database and config files";
    };

    logLevel = lib.mkOption {
      type = lib.types.enum [ "debug" "info" "warn" "error" ];
      default = "info";
      description = "Logging level (passed as --verbose for debug)";
    };

    extraOptions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "--scan-on-receive"
        "--passive-only"
        "--ingest-proxy-port 9003"
      ];
      description = "Extra command-line flags passed to `vigolium server`";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to open the firewall port for the Vigolium server";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.vigolium = {
      description = "Vigolium Vulnerability Scanner Server";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];
      path = [ "/run/current-system/sw" ];

      serviceConfig = {
        Type = "simple";
        User = "kaja";

        # Vigolium opens many concurrent connections
        LimitNOFILE = 65536;
        LimitNPROC = 4096;
      };

      environment = { };

      script =
        let
          authFlags = if cfg.apiKey != null then [ ] else [ "--no-auth" ];
          verbosityFlags = if cfg.logLevel == "debug" then [ "-v" ] else [ ];
          allFlags = [
            "--host"
            cfg.host
            "--service-port"
            (toString cfg.port)
          ] ++ authFlags ++ verbosityFlags ++ cfg.extraOptions;
          flagsStr = lib.concatStringsSep " " (map
            (f:
              if lib.hasInfix " " f then "\"${f}\"" else f
            )
            allFlags);
        in
        ''
          ${pkgs.bash}/bin/bash -c "${cfg.package}/bin/vigolium server ${flagsStr}"
        '';
    };

    networking.firewall = lib.mkIf cfg.openFirewall {
      allowedTCPPorts = [ cfg.port ];
    };
  };
}
