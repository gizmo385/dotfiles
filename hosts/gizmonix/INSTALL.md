# Installing NixOS on gizmonix

Dual-boot install alongside Windows on the Samsung 990 PRO 4TB. Windows keeps its existing
partitions; NixOS goes into the free space left behind by Bazzite.

## Disk layout (Samsung 990 PRO, GPT)

| Partition | Size | Use | Touch it? |
|---|---|---|---|
| *(free)* | ~10.5 GB at the start of the disk | → `nixboot`, 2 GB ext4, mounted at `/boot` | **create** |
| 1 | 16 MB | Microsoft Reserved | no |
| 2 | 2.94 TB | Windows `C:` | **no** |
| 3 | 100 MB | EFI System (FAT serial `66EF-214B`), mounted at `/boot/efi` | mount only, **never format** |
| *(free)* | ~976 GiB | → `nixos`, ext4, mounted at `/` | **create** |
| 4 | 754 MB | Windows Recovery | no |

## Before you start

- Secure Boot is already off (checked from Windows), so the installer will boot without extra steps.
- If `C:` uses BitLocker, have the recovery key ready (account.microsoft.com → Devices). Booting
  Windows through a new bootloader can occasionally trigger a recovery-key prompt.
- Push the `nixos-gizmonix` branch to GitHub so the installer can clone it.

## 1. Make the USB stick

1. Download the **NixOS 26.11 Graphical ISO (Plasma)** from <https://nixos.org/download/#nixos-iso>.
2. Write it with Rufus (choose **DD Image mode** when asked) or balenaEtcher.

## 2. Boot the installer

1. Restart and tap **F8** at the ASUS logo, then pick the **UEFI:** entry for the USB stick.
2. In the live Plasma desktop, close the graphical installer (Calamares) if it opens — this guide
   installs from the flake instead.
3. Connect to the network (the network icon in the panel), then open **Konsole**.

You can open this file in the live session's Firefox at
`https://github.com/gizmo385/dotfiles/blob/nixos-gizmonix/hosts/gizmonix/INSTALL.md` and copy
commands from there.

## 3. Find the Samsung drive

```bash
sudo -i
lsblk -d -o NAME,MODEL,SIZE
```

Find the line with **Samsung SSD 990 PRO 4TB** (most likely `nvme0n1`, since it's the only NVMe
drive) and set it for the rest of the session:

```bash
DISK=/dev/nvme0n1   # ← change if the Samsung is listed under a different name
sgdisk -p "$DISK"
```

The printout should show **exactly four partitions**: ~16 MiB Microsoft reserved, ~2.7 TiB
Microsoft basic data, 100 MiB EFI system, ~754 MiB Windows recovery. **If it doesn't match, stop.**

## 4. Create the two NixOS partitions

```bash
# Root filesystem: a start/end of 0 means "the largest free block", i.e. the ~976 GiB gap
sgdisk -n 0:0:0 -t 0:8304 -c 0:nixos "$DISK"

# 2 GB /boot at the very start of the disk (sector 2048 = 1 MiB, where Bazzite's /boot was)
sgdisk -n 0:2048:+2G -t 0:8300 -c 0:nixboot "$DISK"

partprobe "$DISK"
sgdisk -p "$DISK"
```

The printout should now also show `nixboot` (2.0 GiB, near the start) and `nixos` (~976 GiB,
between the EFI and recovery partitions), with the four Windows partitions unchanged.

## 5. Format and mount

Only the two new partitions are formatted, by their names. The EFI partition is mounted as-is.

```bash
mkfs.ext4 -L nixboot /dev/disk/by-partlabel/nixboot
mkfs.ext4 -L nixos   /dev/disk/by-partlabel/nixos

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount /dev/disk/by-label/nixboot /mnt/boot
mkdir -p /mnt/boot/efi
mount /dev/disk/by-uuid/66EF-214B /mnt/boot/efi

ls /mnt/boot/efi/EFI    # should list: Boot  Microsoft
df -h /mnt/boot/efi     # GRUB needs a few MB free here
```

## 6. Get the config and check the hardware file

```bash
export NIX_CONFIG="experimental-features = nix-command flakes"
nix-shell -p git --run "git clone -b nixos-gizmonix https://github.com/gizmo385/dotfiles /mnt/etc/dotfiles"
cd /mnt/etc/dotfiles

nixos-generate-config --root /mnt --show-hardware-config > /tmp/hardware-generated.nix
diff hosts/gizmonix/hardware-configuration.nix /tmp/hardware-generated.nix
```

The generated file refers to partitions by UUID instead of label, and its comments differ — that's
expected. What matters is the list of `availableKernelModules` and `kernelModules`. If the
generated file has modules the checked-in one doesn't, use the generated one:

```bash
cp /tmp/hardware-generated.nix hosts/gizmonix/hardware-configuration.nix
# flakes only see files tracked by git
nix-shell -p git --run "git add hosts/gizmonix/hardware-configuration.nix"
```

## 7. Install

```bash
nixos-install --flake /mnt/etc/dotfiles#gizmonix
```

This takes a while (the NVIDIA driver is built locally). At the end it asks for a **root**
password. Then set your user's password:

```bash
nixos-enter --root /mnt -c 'passwd gizmo'
reboot
```

Remove the USB stick when the screen goes dark.

## 8. First boot

GRUB adds itself to the front of the firmware boot order, so the PC now starts at a GRUB menu.
Windows may not be in that menu yet (os-prober can't always see it from inside the installer); that
is fixed by the rebuild below. Until then, **F8 → Windows Boot Manager** still reaches Windows.

Log in at the SDDM screen, open Konsole, and:

```bash
# Move the config somewhere you own and apply the system config once more (adds Windows to GRUB)
mkdir -p ~/workspace
sudo mv /etc/dotfiles ~/workspace/dotfiles
sudo chown -R gizmo:users ~/workspace/dotfiles
cd ~/workspace/dotfiles
sudo nixos-rebuild switch --flake .#gizmonix

# Apply the user config (zsh, neovim, git, ...)
nix run .#setupDotfiles

# Sanity checks
nvidia-smi                 # should show the RTX 3080 and the driver version
```

Then log out and back in so the zsh config applies, and launch Steam. To use GE-Proton for a
game: **Properties → Compatibility → Force the use of a specific Steam Play compatibility tool →
GE-Proton**.

## Day-to-day

- System changes: edit `hosts/gizmonix/configuration.nix`, then `sudo nixos-rebuild switch --flake .#gizmonix`.
- User changes: edit `modules/` or `options/gizmonix.nix`, then `nix run .#setupDotfiles`.
- Updates: `nix flake update`, then both commands above.
- Something broke after an update: reboot, choose an older entry under **NixOS → Configuration
  #…** in GRUB, then fix the config or revert `flake.lock`.

## If something goes wrong

- **No GRUB, boots straight to Windows:** Windows sometimes moves itself back to the front of
  the boot order. Use F8 → the "NixOS-boot" entry, or reorder in the BIOS (Boot → Boot Option
  Priorities).
- **Black screen after login:** at the GRUB menu, boot an older configuration; or press
  Ctrl+Alt+F3 for a text console and check `journalctl -b -p err`.
- **Need to get back into the live USB:** F8 at the ASUS logo, then mount as in step 5 (skip
  the `mkfs` lines!) and `nixos-enter --root /mnt`.
