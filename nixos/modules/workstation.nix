{ pkgs, ... }:

{
  hardware.uinput.enable = true;

  services.udev.extraRules = ''
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="0913", MODE="0660", TAG+="uaccess", TAG+="udev-acl"

    SUBSYSTEMS=="usb", ATTRS{idVendor}=="0483", ATTRS{idProduct}=="df11", TAG+="uaccess"

    KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput"
    SUBSYSTEM=="input", ATTRS{name}=="AT Translated Set 2 keyboard", TAG+="uaccess", ENV{ID_INPUT_KEYBOARD}=="1", ENV{ID_SEAT}="seat0"
  '';

  boot.kernelPackages = pkgs.linuxPackages_latest;

  services.printing.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  users.defaultUserShell = pkgs.zsh;
  users.users.andrei = {
    isNormalUser = true;
    description = "Andrei";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
  };

  nixpkgs.config.allowUnfree = true;

  programs.chromium.enable = true;
  programs.firefox.enable = true;
  programs.git.enable = true;
  programs.niri.enable = true;
  programs.wayvnc.enable = true;
  programs.zsh.enable = true;

  environment.systemPackages = with pkgs; [
    age
    sops

    acpi
    bat
    btop
    delta
    difftastic
    dtach
    dotter
    dua
    duf
    eza
    fd
    fzf
    gitui
    jjui
    jq
    jujutsu
    mcfly
    nnn
    perl
    ripgrep
    tealdeer
    tmux
    usbutils
    wget
    yazi
    zoxide

    bemenu
    brightnessctl
    copyq
    kanata
    waybar
    wofi

    keepassxc
    kitty
    opencode
    syncthing

    cargo
    gcc
    haskell.compiler.ghc9103
    lua-language-server
    nixfmt
    python3
    rustc
    stylua

    tree-sitter
  ];

  fonts.packages = with pkgs; [
    nerd-fonts.symbols-only
  ];

  services.openssh.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  networking.firewall.allowedTCPPorts = [
    22
    5900
  ];
}
