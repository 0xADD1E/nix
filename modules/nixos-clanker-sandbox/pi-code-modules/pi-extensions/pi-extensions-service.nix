{ lib, pkgs, config, ... }:
# Links the extensions built by ./pi-extensions.nix into the user's
# ~/.pi/agent/extensions/ via symlinks, so pi auto-discovers them
# (both `extensions/<name>/index.ts` and package-with-manifest layouts are
# auto-discovered there) and they can be hot-reloaded with /reload.
#
# Links this service created earlier (symlinks into a `*-pi-extensions-*`
# store path) whose extension is no longer in the package are removed, so
# dropping an extension here also drops it from pi. Anything else in the
# directory (hand-made links, plain directories) is left alone.
let
  cfg = config.services.piExtensions;
in
{
  options.services.piExtensions = {
    enable = lib.mkEnableOption "pi extensions linked into the user's ~/.pi/agent/extensions";

    package = lib.mkOption {
      type = lib.types.package;
      # pi-coding-agent is auto-passed by callPackage from nixpkgs.
      default = pkgs.callPackage ./pi-extensions.nix { };
      defaultText = lib.literalExpression ''pkgs.callPackage ./pi-extensions.nix { }'';
      description = "Package whose top-level entries are the extension directories to link.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "kaja";
      description = "User whose home directory holds .pi/agent/extensions.";
    };

    targetDir = lib.mkOption {
      type = lib.types.path;
      default = "/home/kaja/.pi/agent/extensions";
      description = "Destination directory for the extension symlinks.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.pi-extensions = {
      description = "Link pi extensions into ${cfg.user}'s ${cfg.targetDir}";
      after = [ "local-fs.target" ];
      wantedBy = [ "multi-user.target" ];
      path = [ "/run/current-system/sw" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = cfg.user;
      };
      script = ''
        set -euo pipefail
        src="${cfg.package}"
        target="${cfg.targetDir}"
        ${pkgs.coreutils}/bin/mkdir -p "$target"
        for ext in "$src"/*; do
          name="$(${pkgs.coreutils}/bin/basename "$ext")"
          ${pkgs.coreutils}/bin/ln -sfn "$ext" "$target/$name"
        done
        for link in "$target"/*; do
          [ -L "$link" ] || continue
          name="$(${pkgs.coreutils}/bin/basename "$link")"
          [ -e "$src/$name" ] && continue
          case "$(${pkgs.coreutils}/bin/readlink "$link")" in
            /nix/store/*-pi-extensions-*/*)
              echo "removing stale extension link $link"
              ${pkgs.coreutils}/bin/rm -f "$link"
              ;;
          esac
        done
      '';
    };
  };
}
