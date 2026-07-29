{pkgs, config, ...}:
let piweb = pkgs.callPackage ./pi-code-modules/pi-web.nix {};
in {
  system.stateVersion = "26.05";
  nix.package = pkgs.lixPackageSets.stable.lix;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = ["kaja"];

  users.users.kaja={
    description="Karolina Liskova"; 
    extraGroups=["wheel"]; 
    isNormalUser=true;
    password = "kaja";
    openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILR333OUubuS2wE5PuvJz5HRlxyM0zfcVfOsrRGn1iKs kaja@fluttershy" ];
  };

  environment.systemPackages = [
    # Pi code
    pkgs.pi-coding-agent
    piweb
  ]++[
    # Needed for extensions
    pkgs.nodejs
  ]++[
    # Basic dev tools
    pkgs.python3
    pkgs.git
    pkgs.jq
    pkgs.htop
    pkgs.curlFull
    pkgs.watch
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
        User="kaja";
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
      enable=true;
      description = "PI WEB Web/API";
      after = [ "pi-web-sessiond.service" ];
      requires = [ "pi-web-sessiond.service" ];
      wantedBy = [ "default.target" ];
      path = config.environment.systemPackages;
      serviceConfig = {
        Type = "simple";
        User="kaja";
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