{ pkgs, unstablePkgs, ... }: {
  programs.element-desktop.enable = true;
  home.packages = [
    pkgs.signal-desktop # Requires regular updates
    pkgs.telegram-desktop
    pkgs.whatsapp-electron
  ];
}
