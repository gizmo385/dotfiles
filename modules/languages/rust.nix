{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:

let
  inherit (lib.lists) optionals;
  inherit (config.gizmo.languages) rust;

  # nixpkgs' rustc builds only for this machine. For other targets, take the
  # official stable toolchain from fenix and add each target's standard library.
  fenix = inputs.fenix.packages.${pkgs.stdenv.hostPlatform.system};
  crossToolchain = fenix.combine (
    [
      fenix.stable.cargo
      fenix.stable.clippy
      fenix.stable.rustc
      fenix.stable.rustfmt
      fenix.stable.rust-src
    ]
    ++ map (target: fenix.targets.${target}.stable.rust-std) rust.targets
  );
in
{
  config = {
    home = {
      packages = builtins.concatLists [
        # Install the cargo toolchain
        (optionals rust.toolchain (
          [ pkgs.rust-analyzer ]
          ++ (
            if rust.targets == [ ] then
              [
                pkgs.cargo
                pkgs.clippy
                pkgs.rustc
                pkgs.rustfmt
              ]
            else
              [ crossToolchain ]
          )
        ))
      ];
    };
    # Setup nix tooling for rust
    programs = {
      nixvim.plugins = {
        lsp.servers = {
          rust_analyzer = {
            enable = rust.lsp;
            installRustc = false;
            installCargo = false;
            onAttach.function = ''
              vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
              if vim.g.lsp_on_attach ~= nil then
                vim.g.lsp_on_attach(client, bufnr)
              end
            '';
          };
        };
      };
    };
  };
}
