{ writers, imagemagick, browser-agent-bridge }:

# MCP (stdio) front for the Browser Agent Bridge: upstream ships only a CLI and
# a Claude Code skill, so MCP clients get the same actions through this.
writers.writePython3Bin "browser-agent-bridge-mcp"
  {
    flakeIgnore = [ "E501" ];
    makeWrapperArgs = [
      "--set-default"
      "BROWSER_AGENT_BRIDGE_CLI"
      "${browser-agent-bridge}/bin/browser-agent-bridge"
      "--set-default"
      "BROWSER_AGENT_BRIDGE_MAGICK"
      "${imagemagick}/bin/magick"
    ];
  }
  (builtins.readFile ./server.py)
