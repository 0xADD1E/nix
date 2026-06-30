{ config, pkgs, unstablePkgs, ... }:
{
  imports = [
    ./backups.nix
    ./chat.nix
    ./firefops.nix
    ./fonts.nix
    ./mail.nix
    ./squashfs-handler.nix
    ./vscode.nix
    ./wezterm
  ];
  home.packages = with pkgs;[
    openscad
    neovide
    unstablePkgs.yt-dlp
    chromium
    seafile-client
    kdenlive-plugin-compatible
    remmina
    libreoffice
    jetbrains-toolbox
    moonlight-qt
  ];
  programs.mpv.enable = true;
  services.kdeconnect = {
    enable = true;
    indicator = true;
  };
  services.nextcloud-client = {
    enable = true;
    startInBackground = true;
  };
}
