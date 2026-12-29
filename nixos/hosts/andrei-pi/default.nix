{ pkgs, ... }:

{
  nixpkgs.hostPlatform = "aarch64-linux";

  networking.hostName = "andrei-pi";
  time.timeZone = "Europe/Bucharest";
  system.stateVersion = "26.11";

  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible = {
    enable = true;
    configurationLimit = 5;
  };
  hardware.enableRedistributableFirmware = true;

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
  };

  zramSwap.enable = true;
  services.journald.settings.Journal.SystemMaxUse = "50M";
  systemd.settings.Manager.RuntimeWatchdogSec = "30s";

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      trusted-users = [ "@wheel" ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };

  networking.networkmanager = {
    enable = true;
    wifi.powersave = false;
  };

  users.users.andrei = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC9FYPXs5I8GdCe+T1l4jSBY+3dm0Baa0jEjpIXvID3o andrei-desktop"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDcq4r3Uygpvl3Uhuf2rFokermu0cWKYFK9iFEl2XMlm0rIioyGcBmlsc21jk6gF/YqZJXSKaKc7Koz/occVFXZWGbFcUCBJ19HS2kmHToYk02NspVu23fjtLzw8X2Hq/q37iliqRocX1Sr7LotBBsLcykFxgpJA+Q+kTmTzCKBMx1N8Cgq4ut0thRH3PiVpR6XHwLp0+/liR6utZ/bspSsoTn5ufr+j2dlCPYlS6WSCg8aoI7fOOyguR37WWh1zeNjynLyZNkKqCNOAVRMwfb2veWxJ/14o7+uZBSAq1GMiM7UirqV1bLYQehGoMRry5eK27anwaXq1LzJqSd8tT5vNmxeYAN29aTE5rlQ1E1xYPAYMGlnJQNhz0OSlkuWbH6MAzBvKx92JS8RfDovJFvbynsvnblJNO9AZRP+UoTUpq79I3WS5dDB/jinDbTvgwUCAsHBu1YS5wj2gpKCUD+txneZiUAhCFgQX4LfcujlnYbBe5E3fngCp3hbrOzHRCKAvrO9p7jXfKRaQQPWk7jtZ5+wCfW+/dmTTE+r0Qz1FaWdyHYJ8wDfzu5TMWU0+xj+cppPCB4neSeDIL0X6hq/KpZHSOaTGqt4Uw9Moms7cRJu+HfIkaOb/RxNMMOsEbNQFf0T1K01rv9zo4hpzVL5HOXBF3CMN3xdsxoYVienjQ== andrei@andrei-desktop"
    ];
  };
  security.sudo.wheelNeedsPassword = false;

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
  services.avahi = {
    enable = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };
  services.tailscale.enable = true;
  networking.firewall.enable = true;

  environment.systemPackages = [
    (pkgs.writeShellScriptBin "wakepc" ''
      exec ${pkgs.wol}/bin/wol --ipaddr=192.168.1.255 70:85:c2:77:6f:c8
    '')
  ];
}
