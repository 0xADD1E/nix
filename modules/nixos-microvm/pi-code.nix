{ pkgs, config, ... }:
let
  piweb = pkgs.callPackage ./pi-code-modules/pi-web.nix { };
  qmd = pkgs.callPackage ./pi-code-modules/qmd.nix { };
  remnic = pkgs.callPackage ./pi-code-modules/remnic.nix { };
  excel-mcp-server = pkgs.callPackage ./pi-code-modules/excel-mcp-server.nix { };
in
{
  system.stateVersion = "26.05";
  nix.package = pkgs.lixPackageSets.stable.lix;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "kaja" ];

  users.users.kaja = {
    description = "Karolina Liskova";
    extraGroups = [ "wheel" ];
    isNormalUser = true;
    password = "kaja";
    openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILR333OUubuS2wE5PuvJz5HRlxyM0zfcVfOsrRGn1iKs kaja@fluttershy" ];
  };

  imports = [
    (import ./pi-code-modules/remnic-service.nix)
  ];
  services.remnic = {
    enable = true;
    package = remnic;

    # Auth is required — generate with: remnic token generate
    authToken = "remnic_xx_885254520c458b938ed1433d947c0c5f784dcf77191a2761";

    dataDir = "/home/kaja/.pi/remnic";
    extraPath = [ qmd ];
  };

  environment.systemPackages = [
    # Pi code and extensions
    pkgs.pi-coding-agent
    piweb
    qmd
    remnic
    excel-mcp-server
  ] ++ [
    # Needed for extensions
    pkgs.nodejs
  ] ++ [
    # Basic dev tools
    pkgs.python3
    pkgs.git
    pkgs.jq
    pkgs.htop
    pkgs.curlFull
    pkgs.watch
    pkgs.file
    pkgs.neovim
  ];

  systemd.services = {
    "pi-web-sessiond" = {
      description = "PI WEB Session Daemon";
      after = [ "network.target" ];
      wantedBy = [ "default.target" ];
      path = config.environment.systemPackages;
      serviceConfig = {
        Type = "simple";
        User = "kaja";
        Environment = [
          "NODE_ENV=production"
          "PI_WEB_DATA_DIR=/home/kaja/.pi/web"
        ];
        ExecStart = "${pkgs.bash}/bin/bash -c ${piweb}/bin/pi-web-sessiond";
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
      path = config.environment.systemPackages;
      serviceConfig = {
        Type = "simple";
        User = "kaja";
        Environment = [
          "NODE_ENV=production"
          "PI_WEB_HOST=127.0.0.1"
          "PI_WEB_PORT=8504"
          "PI_WEB_DATA_DIR=/home/kaja/.pi/web"
        ];
        ExecStart = "${pkgs.bash}/bin/bash -c ${piweb}/bin/pi-web-server";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
