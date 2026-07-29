{ inputs, pkgs, unstablePkgs, x86Pkgs, myFlakeRoot,myModulesRoot, myHomesRoot, myOverlaysRoot, system, kind, ... }: {
  containers.clanker-sandbox = {
    ephemeral = true;
    autoStart = true;
    nixpkgs=inputs.nixpkgs;
    bindMounts = {
      "/home/kaja/Documents"={hostPath="/home/kaja/Documents/Sandbox/Documents";isReadOnly=false;};
      "/home/kaja/.local"={hostPath="/home/kaja/Documents/Sandbox/.local";isReadOnly=false;};
      "/home/kaja/.cache"={hostPath="/home/kaja/Documents/Sandbox/.cache";isReadOnly=false;};
    };
    #flake = "${myFlakeRoot}";
    config = {config, pkgs, ...}: {
      #inherit pkgs;
      #specialArgs = { inherit system kind unstablePkgs x86Pkgs inputs myModulesRoot myHomesRoot myOverlaysRoot; hostname = "clanker-sandbox"; };
      boot.isNspawnContainer=true;
      imports = [
        #(import ./clanker-sandbox)
        #(import ./writable-store-overlay.nix)
      ];
     
    };
  };
}