{ config, ... }:
let
  host = config.networking.hostName;
in
{
  sops = {
    defaultSopsFile = ../secrets/secrets.yaml;
    defaultSopsFormat = "yaml";
    age.keyFile = "/var/lib/sops-nix/key.txt";

    secrets."syncthing-key-${host}" = {
      mode = "0400";
      restartUnits = [ "syncthing.service" ];
    };
  };
}
