{ ... }:

{
  config.gizmo = {
    username = "chris";
    ai.telemetry = true;

    languages = {
      rust = {
        toolchain = true;
        lsp = true;
        # For the Rust core of iPhone apps, such as Clickwheel.
        targets = [
          "aarch64-apple-ios"
          "aarch64-apple-ios-sim"
        ];
      };
    };
  };
}
