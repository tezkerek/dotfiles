# NixOS configuration

| Host | Purpose |
| --- | --- |
| `andrei-laptop` | Laptop with Syncthing. |
| `andrei-desktop` | Desktop with hardware configuration generated at install time. |
| `andrei-pi` | Raspberry Pi. |

## Install NixOS from Linux

These steps apply to `andrei-desktop` and `andrei-laptop`. For `andrei-pi`,
follow the [Raspberry Pi guide](#raspberry-pi-andrei-pi).

1. Boot Linux in UEFI mode, connect to the network, and make sure Nix is
   installed. If Nix uses a systemd socket, run
   `sudo systemctl start nix-daemon.socket`. Back up your data and the EFI
   System Partition (ESP). Run the following steps from the repository root.

2. Use `lsblk -o PATH,SIZE,FSTYPE,PARTTYPE,UUID,MOUNTPOINTS` to identify the
   prepared NixOS Btrfs partition and the ESP. Use an unmounted `/mnt`.
   Set `root` to the NixOS partition and `esp` to the ESP mount point on
   the running system, such as `/boot` or `/boot/efi`.

   ```bash
   root=/dev/ROOT
   esp=/boot
   findmnt --mountpoint "$esp"
   ```

   Verify that `findmnt` shows the intended FAT ESP at that exact path. Use
   `swapon --show` to find active swap partitions and run
   `sudo swapoff /dev/SWAP` for each one. Swap files on the running system
   can stay active.

3. Use Btrfs subvolumes `@` for `/` and `@home` for `/home` on both hosts.
   On a fresh, empty Btrfs filesystem, create them with `btrfs-progs`.
   Skip this block if both subvolumes already exist. Stop if a command fails.

   ```bash
   sudo mount -o subvolid=5 "$root" /mnt && \
     sudo btrfs subvolume create /mnt/@ && \
     sudo btrfs subvolume create /mnt/@home && \
     sudo umount /mnt
   ```

   Mount both subvolumes.

   ```bash
   sudo mount -o subvol=@ "$root" /mnt && \
     sudo mkdir -p /mnt/home && \
     sudo mount -o subvol=@home "$root" /mnt/home
   ```

   Run exactly one ESP block below for your host.

   **Desktop (GRUB with rEFInd).** Stop if `EFI/NixOS-boot-efi` already
   exists on the shared ESP.

   ```bash
   host=andrei-desktop
   sudo mkdir -p /mnt/boot/efi && \
     sudo mount --bind "$esp" /mnt/boot/efi
   ```

   **Laptop (systemd-boot).** On a shared ESP, the install uses the shared
   systemd-boot loader settings and can replace the fallback loader at
   `EFI/BOOT/BOOTX64.EFI`. It can also change UEFI boot entries and boot order.

   ```bash
   host=andrei-laptop
   sudo mkdir -p /mnt/boot && \
     sudo mount --bind "$esp" /mnt/boot
   ```

4. Run `findmnt --submounts --mountpoint /mnt` and `df -h /mnt "$esp"`.
   Verify that the target mounts match the layout above, use the intended
   devices, and are read-write. Allow at least 18 GiB free on the root and
   16 MiB free on the desktop ESP. Check that the laptop ESP has space for
   the kernels and initrds.

   Copy the tracked `nixos` tree from the current commit into the target.

   ```bash
   sudo install -d /mnt/etc/nixos
   git archive HEAD:nixos | sudo tar -x -C /mnt/etc/nixos
   ```

   Install the sops age key before running `nixos-install` on the laptop.
   The desktop also uses this key if you enable Syncthing. See
   [New machine](#new-machine).

5. Open a root shell with the pinned installation tools.

   ```bash
   sudo env host="$host" nix --extra-experimental-features 'nix-command flakes' shell \
     --inputs-from path:/mnt/etc/nixos nixpkgs#nixos-install-tools --command bash
   ```

   Generate the hardware configuration and verify the devices, mount
   points, Btrfs subvolume options, and empty `swapDevices`.

   ```bash
   hardware="/mnt/etc/nixos/hosts/$host/hardware-configuration.nix"
   nixos-generate-config --root /mnt --show-hardware-config > "$hardware"
   cat "$hardware"
   ```

6. In the same shell, install NixOS, set the password for `andrei`, and exit.

   ```bash
   nixos-install --root /mnt --flake "path:/mnt/etc/nixos#$host" \
     --no-channel-copy --no-root-passwd
   nixos-enter --root /mnt -c '/nix/var/nix/profiles/system/sw/bin/passwd andrei'
   exit
   ```

   If a command fails, verify the mounts and retry it with the saved flake
   and pinned tools.

7. Run `sudo umount --recursive /mnt` and `sudo reboot`. On the desktop,
   select NixOS GRUB in rEFInd. GRUB uses `EFI/NixOS-boot-efi/grubx64.efi`
   on the shared ESP and keeps the kernel and boot menu on the NixOS root.
   On the laptop, select NixOS in systemd-boot.

## Rebuild

Use the installed flake on either workstation.

```bash
host=$(hostname)
sudo nixos-rebuild switch --flake "path:/etc/nixos#$host"
```

To build from a repository checkout, copy the installed file from
`/etc/nixos/hosts/$host/hardware-configuration.nix` to
`nixos/hosts/$host/hardware-configuration.nix` and add it to version control.
The desktop host appears when the flake source contains this file.

From the repository root, rebuild the current host or check the desktop
configuration with example filesystems.

```bash
sudo nixos-rebuild switch --flake "./nixos#$host"
nix build ./nixos#checks.x86_64-linux.andrei-desktop
```

## Secrets

Secrets are managed with [sops-nix](https://github.com/Mic92/sops-nix) and encrypted
with a single age key.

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

The laptop Syncthing key is stored as `syncthing-key-andrei-laptop` and matches
`assets/syncthing/andrei-laptop.pem`.

### Migrate the desktop Syncthing identity

Back up `cert.pem` and `key.pem` from the existing Linux installation to keep
the same device ID. Look in `~/.local/state/syncthing` or `~/.config/syncthing`.
Run `syncthing device-id` on that system and update the `andrei-desktop` entry
in `nixos/modules/syncthing.nix` if the ID differs.

From the repository root, copy the certificate to
`nixos/assets/syncthing/andrei-desktop.pem`. Use sops to add the contents of
`key.pem` to `nixos/secrets/secrets.yaml` under `syncthing-key-andrei-desktop`.
Install the age key for boot-time decryption. Add the certificate and your
configuration changes to version control.

Add `../../modules/syncthing.nix` to `imports` in
`nixos/hosts/andrei-desktop/default.nix`, then rebuild from the checkout with
`sudo nixos-rebuild switch --flake ./nixos#andrei-desktop`.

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
