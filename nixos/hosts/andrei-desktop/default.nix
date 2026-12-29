{
  imports = [ ../../modules/sops.nix ];

  networking.hostName = "andrei-desktop";
  networking.networkmanager.settings.connection."ethernet.wake-on-lan" = 64;

  services.tailscale.enable = true;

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
