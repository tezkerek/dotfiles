{
  description = "Main NixOS flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    nixpkgs-pi.url = "github:nixos/nixpkgs?ref=nixos-26.11";
    kanata-src.url = "github:jtroo/kanata";
    kanata-src.flake = false;
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    sops.url = "github:mic92/sops-nix";
    sops.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-pi,
      home-manager,
      kanata-src,
      sops,
    }:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;

      mkWorkstation =
        hostModules:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules =
            [
              sops.nixosModules.sops
              ./modules/common-configuration.nix
              ./modules/workstation.nix
              home-manager.nixosModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.users.andrei = ./home.nix;
              }
            ]
            ++ hostModules;
        };

      desktopHardware = ./hosts/andrei-desktop/hardware-configuration.nix;
      mkDesktop = hardware: mkWorkstation [ ./hosts/andrei-desktop hardware ];
    in
    {
      nixosConfigurations =
        {
          andrei-laptop = mkWorkstation [ ./hosts/andrei-laptop ];
          andrei-pi = nixpkgs-pi.lib.nixosSystem {
            modules = [ ./hosts/andrei-pi ];
          };
        }
        // lib.optionalAttrs (builtins.pathExists desktopHardware) {
          andrei-desktop = mkDesktop desktopHardware;
        };

      checks.${system}.andrei-desktop =
        (mkDesktop {
          fileSystems."/" = {
            device = "/dev/disk/by-label/nixos";
            fsType = "btrfs";
            options = [ "subvol=@" ];
          };
          fileSystems."/home" = {
            device = "/dev/disk/by-label/nixos";
            fsType = "btrfs";
            options = [ "subvol=@home" ];
          };
          fileSystems."/boot/efi" = {
            device = "/dev/disk/by-label/esp";
            fsType = "vfat";
          };
        }).config.system.build.toplevel;
    };
}
