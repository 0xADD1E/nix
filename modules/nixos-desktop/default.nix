{ lib, config, pkgs, myModulesRoot, ... }: {
  imports = [
    "${myModulesRoot}/nixos-metal"
    ./libvirt.nix
    ./plasma.nix
  ];

  programs.ghidra.enable = true;
  programs.ghidra.gdb = true;

  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
    plugins = [
      pkgs.obs-studio-plugins.obs-multi-rtmp
      pkgs.obs-studio-plugins.obs-teleport
    ];
  };

  # Graphical Things
  services.xserver.enable = true;

  # Audio
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    raopOpenFirewall = true;
    #extraConfig.pipewire = {
    #  "10-airplay" = {
    #    "context.modules" = [
    #      {
    #        name = "libpipewire-module-raop-discover";

    #        # increase the buffer size if you get dropouts/glitches
    #        args = {
    #          "raop.latency.ms" = 500;
    #          stream.rules = [
    #            {
    #              matches = [
    #                {
    #                  raop.ip = "~.*";
    #                  #raop.port = 1000
    #                  #raop.name = ""
    #                  #raop.hostname = ""
    #                  #raop.domain = ""
    #                  #raop.device = ""
    #                  #raop.transport = "udp" | "tcp"
    #                  #raop.encryption.type = "none" | "RSA" | "auth_setup" | "fp_sap25"
    #                  #raop.audio.codec = "PCM" | "ALAC" | "AAC" | "AAC-ELD"
    #                  #audio.channels = 2
    #                  #audio.format = "S16" | "S24" | "S32"
    #                  #audio.rate = 44100
    #                  #device.model = ""
    #                }
    #              ];
    #              #actions = {
    #              #  create-stream = {
    #              #    #raop.password = ""
    #              #    stream.props = {
    #              #      #target.object = ""
    #              #      #media.class = "Audio/Sink"
    #              #    };
    #              #  };
    #              #};
    #            }
    #          ];
    #        };
    #      }
    #    ];
    #  };
    #};
  };

  # Basic Services
  services.printing.enable = true;
  services.openssh = {
    enable = true;
  };
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    nssmdns6 = true;
    settings.publish = {
      publish-workstation = true;
      publish-addresses = true;
      disable-user-service-publishing = false;
    };
  };

  services.earlyoom = {
    enable = true;
    freeMemThreshold = 5;
  };

  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = config.home-manager-custom.enabledUsers;
  };
  services.tailscale = {
    enable = true;
    openFirewall = true;
    useRoutingFeatures = "client";
  };
  hardware.logitech.wireless.enable = true;
  programs.solaar.enable = true;
  services.cockpit = {
    enable = true;
    allowed-origins = [ "localhost" ];
    plugins = [
      pkgs.cockpit-machines
      pkgs.cockpit-files
    ];
    #TODO: Extra modules like https://fictionbecomesfact.com/notes/cockpit-machines-nixos-setup/ ?
  };

  virtualisation.docker = {
    enable = true;
    package = pkgs.docker_29;
    storageDriver = "btrfs";
    autoPrune.enable = true;
  };

  fonts = {
    enableDefaultPackages = true;
    fontconfig.enable = true;
    fontDir.enable = true;
    packages = import "${myModulesRoot}/fonts.nix" { inherit pkgs; };
  };

  services.pcscd = {
    enable = true;
    plugins = [ pkgs.ccid pkgs.pcsc-cyberjack ] ++ lib.optional pkgs.stdenv.hostPlatform.isx86_64 pkgs.pcsc-safenet;
  };

}
