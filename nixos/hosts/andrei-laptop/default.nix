{
  config,
  pkgs,
  kanata-src,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
  ];

  networking.hostName = "andrei-laptop";

  services.udev.extraRules = ''
    # Keychron V1 Max
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="0913", MODE="0660", TAG+="uaccess", TAG+="udev-acl"

    # STM32 DFU
    SUBSYSTEMS=="usb", ATTRS{idVendor}=="0483", ATTRS{idProduct}=="df11", TAG+="uaccess"

    # Kanata
    KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput"
    SUBSYSTEM=="input", ATTRS{name}=="AT Translated Set 2 keyboard", TAG+="uaccess", ENV{ID_INPUT_KEYBOARD}=="1", ENV{ID_SEAT}="seat0"
  '';

  system.stateVersion = "25.11";
}
