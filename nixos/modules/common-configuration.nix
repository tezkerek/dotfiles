{
  config,
  pkgs,
  kanata-src,
  ...
}:

{
  imports = [
    ./sops.nix
    ../modules/syncthing.nix
  ];

  hardware.uinput.enable = true;

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.networkmanager.enable = true;

  time.timeZone = "Europe/Bucharest";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ro_RO.UTF-8";
    LC_IDENTIFICATION = "ro_RO.UTF-8";
    LC_MEASUREMENT = "ro_RO.UTF-8";
    LC_MONETARY = "ro_RO.UTF-8";
    LC_NAME = "ro_RO.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "ro_RO.UTF-8";
    LC_TELEPHONE = "ro_RO.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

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
  programs.neovim.enable = true;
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

  environment.variables.EDITOR = "nvim";

  services.openssh.enable = true;

  networking.firewall.allowedTCPPorts = [
    22
    5900
  ];
}
