# NixOS configuration

## Secrets

Secrets are managed with [sops-nix](https://github.com/Mic92/sops-nix) and encrypted
with a single age key.

Key locations:

| Purpose | Path | Owner / mode |
| --- | --- | --- |
| Boot-time decryption | `/var/lib/sops-nix/key.txt` | `root:root`, `0600` |
| Editing secrets | `~/.config/sops/age/keys.txt` | your user, `0600` |

Because the key is shared, every machine with it can decrypt every secret.

### New machine

If you have the key, place it in the target before `nixos-install` runs activation:

```bash
sudo install -Dm600 age-key.txt /mnt/var/lib/sops-nix/key.txt
```

After boot, install it for your user so you can edit secrets:

```bash
install -Dm600 age-key.txt ~/.config/sops/age/keys.txt
```

That is the only setup needed — the rest of the configuration is self-contained.

### Generate or rotate the key

```bash
mkdir -p ~/.config/sops/age
nix shell nixpkgs#age --command age-keygen -o ~/.config/sops/age/keys.txt
sudo install -Dm600 ~/.config/sops/age/keys.txt /var/lib/sops-nix/key.txt
```

Add the public key to `.sops.yaml` at the repository root, replacing the existing
recipient (or add another entry under `age:`):

```bash
age-keygen -y ~/.config/sops/age/keys.txt
```

Then re-encrypt the secrets for the new recipient. The key that was used to
encrypt the file must still be available:

```bash
nix shell nixpkgs#sops --command sops updatekeys nixos/secrets/secrets.yaml
```

### Edit secrets

```bash
nix shell nixpkgs#sops --command sops nixos/secrets/secrets.yaml
```

Current secrets:

- `syncthing-key-<host>` — private key matching `assets/syncthing/<host>.pem`,
  one entry per host. The age key is shared, so every machine with it can decrypt
  every host's key.

### Add a host's Syncthing identity

```bash
syncthing generate --config /tmp/syncthing
```

Commit `/tmp/syncthing/cert.pem` as `assets/syncthing/<host>.pem`, add the
contents of `/tmp/syncthing/key.pem` as `syncthing-key-<host>` in the sops file,
then put the device ID printed by `syncthing device-id --config /tmp/syncthing`
into `allDevices` in `modules/syncthing.nix`.

### Rebuild

```bash
git add nixos .sops.yaml
sudo nixos-rebuild switch --flake nixos#andrei-laptop
```

The flake only sees files tracked by Git, so new files must be added before building.

## Raspberry Pi (`andrei-pi`)

The Pi runs a separate config from the stable `nixpkgs-pi` input, without sops or home-manager.

1. Flash the official `nixos-26.11` aarch64 SD image and boot it.
2. On the console, run `nmtui` to join Wi-Fi. The saved profile survives later switches.
3. Set a password with `passwd` for the `nixos` user, or add a public key to `~/.ssh/authorized_keys`. SSH rejects the empty default password.
4. From a machine with Nix, build on the Pi and switch (the build must run on aarch64):

```bash
nixos-rebuild switch --flake nixos#andrei-pi \
  --build-host nixos@<pi-ip> --target-host nixos@<pi-ip> --sudo
```

After the first switch, log in as `andrei` and use `andrei@andrei-pi` as host. Set a console password with `sudo passwd andrei`.
