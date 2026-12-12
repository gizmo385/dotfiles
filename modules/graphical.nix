{
  config,
  lib,
  ...
}:

let
  inherit (lib) mkIf;
  inherit (config.gizmo) graphical;
in
{
  # User-level GUI configuration for graphical Linux hosts. The desktop environment, GPU drivers,
  # and Steam are configured at the system level (see hosts/gizmonix/configuration.nix).
  config = mkIf graphical {
    programs.terminator = {
      enable = true;
      config.profiles.default = {
        background_color = "#282828";
        font = "FiraCode Nerd Font Mono 12";
        foreground_color = "#ebdbb2";
        show_titlebar = false;
        use_system_font = false;
      };
    };

    fonts.fontconfig.enable = true;
  };
}
