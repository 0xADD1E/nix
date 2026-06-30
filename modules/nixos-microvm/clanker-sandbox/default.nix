{ lib, config, myModulesRoot, pkgs, unstablePkgs, ... }:
let runAsUser = "kaja"; in {
  imports = [
    "${myModulesRoot}/nixos-baseline"
  ];
  home-manager-custom = {
    homeModuleFlags = [ "linux" "clanker-sandbox" ];
    enabledUsers = [ "${runAsUser}" ];
  };
  environment.systemPackages = [
    unstablePkgs.opencode
  ];
  systemd.services.opencode = {
    description = "OpenCode Clanker Manager";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    environment = {
      OPENCODE_SERVER_PASSWORD = "opencode";
      NIX_PATH = (lib.concatStringsSep ":" config.nix.nixPath);
    };
    path = [
      "/home/${runAsUser}/.nix-profile"
      "/run/current-system/sw"
      pkgs.git
      pkgs.direnv
      pkgs.nodejs
    ];
    serviceConfig = {
      User = runAsUser;
      ExecStart = "${pkgs.bash}/bin/bash -c 'opencode serve --hostname 0.0.0.0 --print-logs'";
    };
  };

}
