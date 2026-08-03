{ inputs, pkgs, unstablePkgs, x86Pkgs, myFlakeRoot, myModulesRoot, myHomesRoot, myOverlaysRoot, system, kind, config, ... }: {
  containers.clanker-sandbox = {
    ephemeral = true;
    autoStart = true;
    nixpkgs = inputs.nixpkgs;
    bindMounts = {
      "/home/kaja/Documents" = { hostPath = "/home/kaja/Documents/Sandbox/Documents"; isReadOnly = false; };
      "/home/kaja/.local" = { hostPath = "/home/kaja/Documents/Sandbox/.local"; isReadOnly = false; };
      "/home/kaja/.claude" = { hostPath = "/home/kaja/Documents/Sandbox/.claude"; isReadOnly = false; };
      "/home/kaja/.pi" = { hostPath = "/home/kaja/Documents/Sandbox/.pi"; isReadOnly = false; };
      "/home/kaja/.vigolium" = { hostPath = "/home/kaja/Documents/Sandbox/.vigolium"; isReadOnly = false; };
      "/home/kaja/.cache" = { hostPath = "/home/kaja/Documents/Sandbox/.cache"; isReadOnly = false; };
    };
    #flake = "${myFlakeRoot}";
    config = { pkgs, ... }: {
      boot.isNspawnContainer = true;
      console.enable = true;
      nix.nixPath = config.nix.nixPath;
      imports = [
        (import ./pi-code.nix)
      ];
      environment.systemPackages = [
        unstablePkgs.pi-coding-agent
      ];

    };
  };
}
