{ config, lib, ... }:

let
  host = config.networking.hostName;
  certPath = ../assets/syncthing/${host}.pem;
  secretName = "syncthing-key-${host}";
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
  devices = lib.filterAttrs (name: _: name != host) allDevices;
in
{
  sops.secrets.${secretName} = {
    mode = "0400";
    restartUnits = [ "syncthing.service" ];
  };

  services.syncthing = {
    enable = true;
    openDefaultPorts = true;
    user = "andrei";
    group = "users";
    dataDir = "/home/andrei";
    configDir = "/home/andrei/.config/syncthing";

    cert = "${certPath}";
    key = config.sops.secrets.${secretName}.path;

    settings = {
      gui.user = "andrei";
      inherit devices;
      folders.doc = {
        id = "hzrbk-qob6o";
        path = "/home/andrei/doc";
        devices = lib.attrNames devices;
      };
    };
  };
}
