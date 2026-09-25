{ config, lib, pkgs, unstablePkgs, ... }:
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
    gimp-with-plugins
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
  xdg.configFile."mimeapps.list".force = true;
  xdg.mimeApps = {
    enable = true;
    defaultApplications = let assocAllWith = application: mimeTypes: lib.genAttrs mimeTypes (_: application); in {
      "x-scheme-handler/bruno" = "bruno.desktop";
      "x-scheme-handler/jetbrains" = "jetbrains-toolbox.desktop";
      "x-scheme-handler/slack" = "slack.desktop";
      "x-scheme-handler/clickup" = "clickup.desktop";
    } // (assocAllWith "firefox.desktop" [
      "text/html"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "x-scheme-handler/about"
      "x-scheme-handler/unknown"
    ]) // (assocAllWith "thunderbird.desktop" [
      "application/rss+xml"
      "application/x-extension-ics"
      "application/x-extension-rss"
      "message/rfc822"
      "text/calendar"
      "x-scheme-handler/feed"
      "x-scheme-handler/mailto"
      "x-scheme-handler/mid"
      "x-scheme-handler/net.thunderbird"
      "x-scheme-handler/news"
      "x-scheme-handler/nntp"
      "x-scheme-handler/snews"
      "x-scheme-handler/webcal"
      "x-scheme-handler/webcals"
    ]) // (assocAllWith "org.telegram.desktop.desktop" [
      "x-scheme-handler/tg"
      "x-scheme-handler/tonsite"
    ]);
  };
}
