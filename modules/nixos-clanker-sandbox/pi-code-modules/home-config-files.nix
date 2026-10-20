{ lib, config, pkgs, ... }:

let
  cfg = config.services.homeConfigFiles;

  fileType = lib.types.submodule ({ name, config, ... }: {
    options = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to manage this file.";
      };

      user = lib.mkOption {
        type = lib.types.str;
        description = "Owner of the file. Its home directory is the base for relative paths.";
      };

      group = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Group of the file. Defaults to the user's primary group.";
      };

      path = lib.mkOption {
        type = lib.types.str;
        description = ''
          Destination path. Absolute paths are used as-is; relative paths are
          resolved against the user's home directory.
        '';
        example = ".codex/config.toml";
      };

      text = lib.mkOption {
        type = lib.types.nullOr lib.types.lines;
        default = null;
        description = "Literal file contents. Mutually exclusive with `source`.";
      };

      source = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Path whose contents are copied into place. Mutually exclusive with `text`.";
      };

      mode = lib.mkOption {
        type = lib.types.str;
        default = "0644";
        description = "Octal file mode applied to the destination.";
      };
    };

    config = {
      # Default the key to the path for convenience when using a list-like attrset.
      path = lib.mkDefault name;
    };
  });

  enabledFiles = lib.filterAttrs (_: f: f.enable) cfg.files;

  # Materialise each declared file into the nix store so we can copy it verbatim.
  storeFileFor = key: f:
    if f.source != null
    then f.source
    else pkgs.writeText "home-config-${builtins.hashString "sha256" key}" f.text;

  serviceFor = key: f:
    let
      storeFile = storeFileFor key f;
      # Resolve destination relative to the user's home when not absolute.
      dest =
        if lib.hasPrefix "/" f.path
        then f.path
        else ''$HOME/${f.path}'';
      group = if f.group != null then f.group else f.user;
      unitName = "home-config-${builtins.replaceStrings [ "/" " " ] [ "-" "-" ] key}";
    in
    lib.nameValuePair unitName {
      description = "Write managed config file for ${f.user}: ${f.path}";
      after = [ "local-fs.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = f.user;
        Group = group;
      };
      script = ''
        set -euo pipefail
        dest="${dest}"
        dir="$(${pkgs.coreutils}/bin/dirname "$dest")"
        ${pkgs.coreutils}/bin/mkdir -p "$dir"
        # Always overwrite: the file is fully managed by NixOS.
        ${pkgs.coreutils}/bin/install -m ${f.mode} ${storeFile} "$dest"
      '';
    };

in
{
  options.services.homeConfigFiles = {
    enable = lib.mkEnableOption "declarative config files written into users' home directories on every boot";

    files = lib.mkOption {
      type = lib.types.attrsOf fileType;
      default = { };
      description = ''
        Set of files to write into user home directories. The attribute name is
        used as the default relative path. Each file is rewritten on every host
        start, always overwriting any local modifications.
      '';
      example = lib.literalExpression ''
        {
          ".codex/config.toml" = {
            user = "kaja";
            text = '''
              model_provider = "aperture"
              model = "poolside/Laguna-S-2.1"
            ''';
          };
        }
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = lib.mapAttrsToList
      (key: f: {
        assertion = (f.text != null) != (f.source != null);
        message = "services.homeConfigFiles.files.\"${key}\": exactly one of `text` or `source` must be set.";
      })
      enabledFiles;

    systemd.services = lib.mapAttrs' serviceFor enabledFiles;
  };
}
