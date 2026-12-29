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
      mkHost =
        hostname:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit kanata-src; };
          modules = [
            sops.nixosModules.sops
            ./modules/common-configuration.nix
            ./hosts/${hostname}
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.andrei = ./home.nix;
            }
          ];
        };
    in
    {
      nixosConfigurations.andrei-laptop = mkHost "andrei-laptop";
      nixosConfigurations.andrei-pi = nixpkgs-pi.lib.nixosSystem {
        modules = [ ./hosts/andrei-pi ];
      };
    };
}
