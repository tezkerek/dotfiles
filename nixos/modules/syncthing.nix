{ config, lib, ... }:
let
  host = config.networking.hostName;

  allDevices = {
    andrei-desktop = {
      id = "ZRQDDHF-QM2RINI-DDHDABG-XQE2XOE-CQCJC3D-J67G745-X2D7PT4-TCWONAC";
    };
    andrei-laptop = {
      id = "EZUACFX-LP2KO5V-WXFOIXZ-E7PICDW-5SEODAJ-Q3KGCFT-VLI3635-37TVEAK";
    };
    andrei-phone = {
      id = "NPGCJ2U-UGNXY5L-HGOPWMY-W7HXQDG-U3BOWUL-PM5PU6T-V75N6YJ-PJLQVQV";
    };
  };
  otherDevices = lib.filterAttrs (name: _: name != host) allDevices;
in
{
  services.syncthing = {
    enable = true;
    openDefaultPorts = true;
    user = "andrei";
    group = "users";
    dataDir = "/home/andrei";
    configDir = "/home/andrei/.config/syncthing";

    cert = "${../assets/syncthing/${host}.pem}";
    key = config.sops.secrets."syncthing-key-${host}".path;

    settings = {
      gui.user = "andrei";
      devices = otherDevices;
      folders = {
        "doc" = {
          id = "hzrbk-qob6o";
          path = "/home/andrei/doc";
          devices = lib.attrNames otherDevices;
        };
      };
    };
  };
}
