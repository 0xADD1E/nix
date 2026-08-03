{ config, inputs, lib, pkgs, unstablePkgs, myModulesRoot, ... }: {
  imports = [
    "${myModulesRoot}/nixos-baseline"
    "${myModulesRoot}/nixos-laptop"
    "${myModulesRoot}/gaming"
    "${myModulesRoot}/nixos-clanker-sandbox"
    ./hardware-configuration.nix
    ./hardware-extras.nix
  ];
  networking.hostName = "fluttershy";
  home-manager-custom = {
    homeModuleFlags = [ "linux" "desktop" "work" ];
    enabledUsers = [ "kaja" ];
  };

  environment.systemPackages = [
    unstablePkgs.llama-cpp-rocm
  ];
}
