{
  lib,
  ...
}:

let
  inherit (lib) mkOption types;

  soundFiles = lib.attrNames (
    lib.filterAttrs (_: t: t == "regular") (builtins.readDir ../assets/sounds)
  );
  soundNames = map (f: lib.removeSuffix ".wav" (lib.removeSuffix ".mp3" f)) soundFiles;
in
{
  options.gizmo = {
    username = mkOption {
      type = types.str;
      default = "gizmo";
      description = "The username for the system";
    };

    work = mkOption {
      type = types.bool;
      default = false;
      description = "Enable work configs";
    };

    ai = {
      tools = mkOption {
        type = types.bool;
        default = true;
        description = "Enable AI tool installations";
      };
      configs = mkOption {
        type = types.bool;
        default = true;
        description = "Setup Claude and AI tooling configs";
      };
      mux = mkOption {
        type = types.bool;
        default = true;
        description = "Setup my custom agent-mux tool";
      };
      telemetry = mkOption {
        type = types.bool;
        default = false;
        description = "Send Claude Code telemetry to my self-hosted SigNoz (needs the tailnet)";
      };
      muxChime = mkOption {
        type = types.enum soundNames;
        default = "airplane-chime";
        description = "Which notification sound (from assets/sounds/) agent-mux should play";
      };
    };

    graphical = mkOption {
      type = types.bool;
      default = false;
      description = "Install UI packages";
    };

    fonts = mkOption {
      type = types.bool;
      default = true;
      description = "Setup fonts";
    };

    languages = {
      c = mkOption {
        type = types.bool;
        default = true;
        description = "Enable the installation of gcc";
      };

      setupClint = mkOption {
        type = types.bool;
        default = false;
        description = "Enable the Discord clint LSP tooling";
      };

      clojure = mkOption {
        type = types.bool;
        default = false;
        description = "Enable Clojure language tooling and plugins";
      };

      javascript = mkOption {
        type = types.bool;
        default = true;
        description = "Enable Javascript language tooling and plugins";
      };

      nix = {
        lsp = mkOption {
          type = types.bool;
          default = true;
          description = "Enable the nix LSP tooling";
        };
        formatter = mkOption {
          type = types.bool;
          default = true;
          description = "Whether to install the formatter";
        };
      };

      python = {
        interpreter = mkOption {
          type = types.bool;
          default = true;
          description = "Install the Python interpreter (some machines have this preinstalled)";
        };

        linters = {
          ruff = mkOption {
            type = types.bool;
            default = true;
            description = "Enable ruff LSP";
          };

          ty = mkOption {
            type = types.bool;
            default = false;
            description = "Enable ty LSP";
          };

          pyrefly = mkOption {
            type = types.bool;
            default = true;
            description = "Enable pyrefly LSP";
          };
        };
      };

      rust = {
        toolchain = mkOption {
          type = types.bool;
          default = false;
          description = "Enable the cargo build tool for Rust";
        };

        targets = mkOption {
          type = types.listOf types.str;
          default = [ ];
          example = [ "aarch64-apple-ios" ];
          description = ''
            Extra targets cargo can build for, besides this machine. When set,
            the toolchain comes from fenix's stable release, not nixpkgs.
          '';
        };

        lsp = mkOption {
          type = types.bool;
          default = false;
          description = "Enable the rust LSP tooling (like ra-multiplexer)";
        };
      };
    };
  };
}
