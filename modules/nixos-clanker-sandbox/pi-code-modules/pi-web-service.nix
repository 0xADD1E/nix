{ lib, config, pkgs, ... }:
let
  cfg = config.services.piweb;

  pluginName = pkg: pkg.piWebPluginName or (lib.getName pkg);
  pluginNames = map pluginName cfg.plugins;
  pluginDir = "${cfg.dataDir}/plugins";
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
    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression ''
        with config.services.piweb.availablePlugins; [ pi-web-subagents session-settings ]
      '';
      description = ''
        PI WEB plugin packages (each output a plugin package root) to link
        into ''${dataDir}/plugins/<passthru.piWebPluginName>, PI WEB's local
        plugin directory. Links are refreshed by pi-web-plugins.service;
        links it created for plugins no longer listed are removed.

        pi-web-sessiond is deliberately not restarted when this changes,
        because a restart interrupts every running session and terminal.
        Server-backed plugins activate on the next manual
        `systemctl restart pi-web-sessiond`, browser-only ones on a page
        reload. Enablement stays in Settings, PI WEB plugins.
      '';
    };
    availablePlugins = lib.mkOption {
      type = lib.types.attrsOf lib.types.package;
      readOnly = true;
      default = pkgs.callPackage ./pi-web-plugins { pi-web = cfg.package; };
      defaultText = lib.literalExpression "pkgs.callPackage ./pi-web-plugins { pi-web = config.services.piweb.package; }";
      description = "Plugins packaged in this repository, built against `package`.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.all (name: builtins.match "[a-z][a-z0-9.-]*" name != null) pluginNames;
        message = "services.piweb.plugins: plugin directory names must match [a-z][a-z0-9.-]* (got: ${toString pluginNames})";
      }
      {
        assertion = lib.allUnique pluginNames;
        message = "services.piweb.plugins: duplicate plugin directory names (${toString pluginNames})";
      }
    ];

    systemd.services = {
      "pi-web-plugins" = {
        description = "Link PI WEB plugins into ${pluginDir}";
        after = [ "local-fs.target" ];
        before = [ "pi-web-sessiond.service" ];
        wantedBy = [ "pi-web-sessiond.service" "default.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          User = "kaja";
        };
        script = ''
          set -euo pipefail
          dir=${lib.escapeShellArg pluginDir}
          manifest="$dir/.nix-managed"
          ${pkgs.coreutils}/bin/mkdir -p "$dir"
          wanted=(${lib.escapeShellArgs pluginNames})

          # Remove links this service created earlier for plugins no longer listed.
          if [ -f "$manifest" ]; then
            while IFS= read -r name; do
              [ -n "$name" ] || continue
              for keep in "''${wanted[@]}"; do [ "$name" = "$keep" ] && continue 2; done
              link="$dir/$name"
              if [ -L "$link" ] && [[ "$(${pkgs.coreutils}/bin/readlink "$link")" == /nix/store/* ]]; then
                echo "removing plugin link $link"
                ${pkgs.coreutils}/bin/rm -f "$link"
              fi
            done < "$manifest"
          fi

          managed=()
          ${lib.concatMapStrings (pkg: ''
            link="$dir/${pluginName pkg}"
            if [ -e "$link" ] && [ ! -L "$link" ]; then
              echo "warning: $link exists and is not a symlink; leaving it alone" >&2
            else
              ${pkgs.coreutils}/bin/ln -sfn ${pkg} "$link"
              managed+=(${lib.escapeShellArg (pluginName pkg)})
            fi
          '') cfg.plugins}
          printf '%s\n' "''${managed[@]}" > "$manifest.tmp"
          ${pkgs.coreutils}/bin/mv "$manifest.tmp" "$manifest"
        '';
      };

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
