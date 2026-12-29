{
  imports = [ ../../modules/sops.nix ];

  networking.hostName = "andrei-desktop";

  boot.loader = {
    efi = {
      canTouchEfiVariables = false;
      efiSysMountPoint = "/boot/efi";
    };
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      efiInstallAsRemovable = false;
      configurationLimit = 3;
    };
  };

  system.stateVersion = "25.11";
}
