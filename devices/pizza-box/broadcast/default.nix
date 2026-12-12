{ config, pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    cameractrls
  ];

  networking.firewall.enable = false;
  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins;[
      distroav
      obs-multi-rtmp
      obs-source-record
      obs-pipewire-audio-capture
    ];
  };
}
