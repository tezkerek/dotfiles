{
  imports = [
    ./hardware-configuration.nix
    ../../modules/sops.nix
    ../../modules/syncthing.nix
  ];

  networking.hostName = "andrei-laptop";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  system.stateVersion = "25.11";
}
