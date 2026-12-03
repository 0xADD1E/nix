{ lib, pkgs, ... }: {
  services.displayManager.plasma-login-manager.enable = lib.mkDefault true;
  services.desktopManager.plasma6.enable = true;
  environment.plasma6.excludePackages = with pkgs.kdePackages;[
    milou
    drkonqi
    elisa
    khelpcenter
  ];
  environment.systemPackages = [
    pkgs.kdePackages.konqueror
    pkgs.kdePackages.kio-gdrive
    pkgs.kdePackages.kio-zeroconf

    # Nextcloud Auth
    pkgs.kdePackages.kaccounts-providers
    pkgs.kdePackages.kaccounts-integration
    pkgs.kdePackages.qtwebengine
    pkgs.nextcloud-client
    pkgs.kdePackages.signond
    pkgs.kdePackages.signon-kwallet-extension

    # Organiser
    pkgs.kdePackages.zanshin
    pkgs.kdePackages.kontact

    # Desktop & Layout
    pkgs.kdePackages.dynamic-workspaces
    #pkgs.kdePackages.krohnkite #Tiling window manager

    pkgs.kdePackages.kleopatra
    pkgs.pinentry-all
  ];
  programs.kdeconnect.enable = true;
}
