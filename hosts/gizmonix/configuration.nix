# NixOS system configuration for gizmonix: the Ryzen 9 3900X / RTX 3080 gaming desktop that
# dual-boots with Windows. User-level configuration still lives in home-manager
# (`home-manager switch --flake .#gizmonix`); this file only covers the system.
{
  config,
  pkgs,
  ...
}:

{
  imports = [ ./hardware-configuration.nix ];

  # --- Boot -------------------------------------------------------------------------------------
  # The EFI system partition is the 100MB one Windows created, which is too small to hold a
  # kernel + initrd per generation. GRUB keeps those on a separate /boot partition and only
  # puts its own small EFI binary on the shared ESP (mounted at /boot/efi).
  #
  # Which OS starts by default is set in the BIOS boot order (Windows Boot Manager first; NixOS is
  # picked with F8 at the ASUS logo). grub-install moves its "NixOS-boot" entry to the front when
  # GRUB is (re)installed -- at install time and on the rare GRUB package update -- so re-check
  # the BIOS order after those.
  boot.loader = {
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot/efi";
    };
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      # Adds a "Windows Boot Manager" entry to the GRUB menu.
      useOSProber = true;
      configurationLimit = 20;
      default = "saved";
    };
    timeout = 5;
  };

  # --- Hardware ---------------------------------------------------------------------------------
  hardware.graphics = {
    enable = true;
    # 32-bit userspace drivers are required by Steam and most Proton/Wine games.
    enable32Bit = true;
  };

  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    # The RTX 3080 (Ampere) is supported by NVIDIA's open kernel modules, which NVIDIA now
    # recommends over the proprietary ones for Turing and newer.
    open = true;
    modesetting.enable = true;
    # Saves/restores VRAM across suspend so games and the desktop survive sleep.
    powerManagement.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.production;
  };

  hardware.bluetooth.enable = true;

  # Windows keeps the hardware clock in local time; match it so the clock isn't off by the UTC
  # offset after switching between the two OSes.
  time.hardwareClockInLocalTime = true;

  # 32GB of RAM; compressed in-memory swap is plenty and avoids a swap partition.
  zramSwap.enable = true;

  # --- Desktop ----------------------------------------------------------------------------------
  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  services.printing.enable = true;

  # --- Gaming -----------------------------------------------------------------------------------
  programs.steam = {
    enable = true;
    # Shows up as "GE-Proton" in Steam > Properties > Compatibility.
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    # Lets games launched through Steam be wrapped in gamescope (e.g. for HDR / frame limiting).
    gamescopeSession.enable = true;
  };
  programs.gamemode.enable = true;
  programs.gamescope.enable = true;

  # Lets prebuilt Linux binaries that expect a normal FHS layout (e.g. downloaded game
  # launchers, editor-installed language servers) find their dynamic libraries.
  programs.nix-ld.enable = true;

  environment.systemPackages = with pkgs; [
    mangohud
    protonup-qt
    lutris
    heroic
    git
    vim
    pciutils
    usbutils
  ];

  # --- Networking / locale ----------------------------------------------------------------------
  networking = {
    hostName = "gizmonix";
    networkmanager.enable = true;
  };

  time.timeZone = "America/Denver";
  i18n.defaultLocale = "en_US.UTF-8";

  # --- Users ------------------------------------------------------------------------------------
  # The user's login shell config (zsh, neovim, etc.) comes from home-manager. NixOS still needs
  # zsh enabled system-wide for it to be usable as a login shell.
  programs.zsh.enable = true;

  users.users.gizmo = {
    isNormalUser = true;
    description = "gizmo";
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "networkmanager"
      "gamemode"
      "video"
      "audio"
    ];
  };

  # --- Nix --------------------------------------------------------------------------------------
  nixpkgs.config.allowUnfree = true;

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      trusted-users = [
        "root"
        "@wheel"
      ];
      auto-optimise-store = true;
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  # Set at install time and never changed afterwards; it is not the NixOS version in use.
  # Match whatever `nixos-generate-config` writes on the installer.
  system.stateVersion = "26.11";
}
