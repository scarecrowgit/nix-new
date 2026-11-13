{ hostVars, ... }:

{
  rice = {
    enable = true;
    theme = "ash";
    # Flip to true once `nix build .#rice` succeeds (the Rust workspace may not build yet).
    shell.enable = false;

    input = {
      xkb = {
        layout = builtins.concatStringsSep "," hostVars.kbdLayouts;
        options = hostVars.xkbOptions;
      };
      mouse = {
        accelProfile = "flat";
        naturalScroll = true;
      };
      focusFollowsMouse = true;
    };

    outputs = hostVars.outputs;

    cursor = {
      name = "Bibata-Modern-Ice";
      size = 24;
    };

    apps = {
      terminal = hostVars.terminal;
      browser = hostVars.browser;
      fileManager = hostVars.fileManager;
    };
  };
}
