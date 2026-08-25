{ lib, config, pkgs, ... }:
let cfg = config.services.piweb;
in {
  options.services.piweb = {
    enable = lib.mkEnableOption "Pi coding agent web ui";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./pi-web.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./pi-web.nix {}";
      description = "The pi-web package to use";
    };
    dataDir = lib.mkOption {
      type = lib.types.path;
      defaultText = lib.mdDoc "/home/kaja/.pi/web";
      default = "/home/kaja/.pi/web";
      description = "Directory for pi-web sessions and config files";
    };
    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Bind address for the pi web server";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 9002;
      description = "Port for the pi web server";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services = {
      "pi-web-sessiond" = {
        description = "PI WEB Session Daemon";
        after = [ "network.target" ];
        wantedBy = [ "default.target" ];
        path = [ "/run/current-system/sw" ];
        environment = {
          NODE_ENV = "production";
          PI_WEB_DATA_DIR = cfg.dataDir;
          NIX_PATH = (lib.concatStringsSep ":" config.nix.nixPath);
          ANTHROPIC_BASE_URL = config.environment.sessionVariables.ANTHROPIC_BASE_URL;
        };
        serviceConfig = {
          Type = "simple";
          User = "kaja";
          ExecStart = "${pkgs.bash}/bin/bash -c ${cfg.package}/bin/pi-web-sessiond";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };

      "pi-web-server" = {
        enable = true;
        description = "PI WEB Web/API";
        after = [ "pi-web-sessiond.service" ];
        requires = [ "pi-web-sessiond.service" ];
        wantedBy = [ "default.target" ];
        path = [ "/run/current-system/sw" ];
        environment = {
          NODE_ENV = "production";
          PI_WEB_DATA_DIR = cfg.dataDir;
          PI_WEB_HOST = cfg.host;
          PI_WEB_PORT = builtins.toString cfg.port;
          NIX_PATH = (lib.concatStringsSep ":" config.nix.nixPath);
          ANTHROPIC_BASE_URL = config.environment.sessionVariables.ANTHROPIC_BASE_URL;
        };
        serviceConfig = {
          Type = "simple";
          User = "kaja";
          ExecStart = "${pkgs.bash}/bin/bash -c ${cfg.package}/bin/pi-web-server";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };
    };
  };
}
