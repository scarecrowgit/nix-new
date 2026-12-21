{
  fetchFromGitHub,
  python3Packages,
}:

# MCP server for Cisco Packet Tracer (github.com/Mats2208/MCP-Packet-Tracer): plans,
# validates and live-deploys topologies into a running PT through the project's own
# "MCP Control Center" .pts extension, over a token-guarded bridge on 127.0.0.1:54321.
# Upstream runs it with `uvx`; built here instead, since uv's downloaded Python does not
# fit NixOS. `pt-mcp install-skill` copies its Agent Skill into ~/.claude/skills.
python3Packages.buildPythonApplication rec {
  pname = "packet-tracer-mcp";
  version = "0.12.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mats2208";
    repo = "MCP-Packet-Tracer";
    rev = "v${version}";
    hash = "sha256-EcFNyLV2KoT7GmYLqSKmvjtLkIy7nkVhy39rxzyZ3ZY=";
  };

  build-system = [ python3Packages.hatchling ];

  dependencies = with python3Packages; [
    mcp
    pydantic
  ];

  pythonImportsCheck = [ "packet_tracer_mcp" ];

  meta.mainProgram = "pt-mcp";
}
