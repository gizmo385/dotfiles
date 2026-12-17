# Hardware configuration for gizmonix.
#
# This is a hand-written stand-in for what `nixos-generate-config` produces, so the flake can be
# evaluated before NixOS is installed. During installation, compare it against the generated
# /mnt/etc/nixos/hardware-configuration.nix and replace this file if they differ.
#
# Filesystems are referenced by label (`nixos` for /, `nixboot` for /boot), which must be set on
# the partitions at install time. The EFI partition is the existing Windows one (FAT serial
# 66EF-214B), which must never be formatted.
{
  lib,
  modulesPath,
  ...
}:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/nixboot";
    fsType = "ext4";
  };

  fileSystems."/boot/efi" = {
    device = "/dev/disk/by-uuid/66EF-214B";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;
}
