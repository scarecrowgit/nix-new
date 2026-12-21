"""MCP server (stdio) over the Browser Agent Bridge CLI.

Each tool call runs `browser <action> '<json>'` against the logged-in Zen that
the bridge extension is connected to. Only the standard library is used: the
protocol is newline-delimited JSON-RPC 2.0 on stdin/stdout.
"""

import base64
import json
import os
import subprocess
import sys

BROWSER = os.environ.get("BROWSER_AGENT_BRIDGE_CLI", "browser")
MAGICK = os.environ.get("BROWSER_AGENT_BRIDGE_MAGICK", "magick")
TIMEOUT = int(os.environ.get("BROWSER_AGENT_BRIDGE_TIMEOUT", "120"))
SUPPORTED = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
DEFAULT_MAX_CHARS = 60000


def obj(props=None, required=None):
    schema = {"type": "object", "properties": props or {}}
    if required:
        schema["required"] = required
    return schema


STR = {"type": "string"}
INT = {"type": "integer"}
BOOL = {"type": "boolean"}
NUM = {"type": "number"}

# name -> (bridge action, description, input schema)
TOOLS = {
    "list_tabs": (
        "listTabs",
        "List every open tab in every window of the user's Zen browser "
        "(tabId, url, title, active).",
        obj(),
    ),
    "new_tab": (
        "newSession",
        "Open a new tab to work in and make it the agent's tab. Returns the "
        "page content. sandbox=true opens a private window without cookies.",
        obj({"url": STR, "sandbox": BOOL}),
    ),
    "switch_tab": (
        "setActiveTab",
        "Make an existing tab (tabId from list_tabs) the one later calls "
        "act on. focus=true also brings it to the front.",
        obj({"tabId": INT, "focus": BOOL}, ["tabId"]),
    ),
    "active_tab": (
        "getActiveTab",
        "The tab later calls act on: tabId, url, title.",
        obj(),
    ),
    "navigate": (
        "navigate",
        "Go to a URL in the agent's tab (newTab=true opens it in a new one). "
        "Returns the page content.",
        obj({"url": STR, "newTab": BOOL, "wait": BOOL}, ["url"]),
    ),
    "get_content": (
        "getContent",
        "Read the page. format 'annotated' (default) marks every clickable "
        "element and input inline with a selector to use in click/type; "
        "'text' is plain text, 'html' the full HTML. max_chars caps the "
        "result (default 60000).",
        obj({"format": {"type": "string",
                        "enum": ["annotated", "text", "html"]},
             "max_chars": INT}),
    ),
    "interactables": (
        "getInteractables",
        "List clickable elements and inputs, optionally inside a selector.",
        obj({"selector": STR}),
    ),
    "click": (
        "click",
        "Click an element by CSS selector, by visible text, or at x/y "
        "viewport coordinates.",
        obj({"selector": STR, "text": STR, "x": NUM, "y": NUM}),
    ),
    "type": (
        "type",
        "Type text into an input (selector, or the focused one). "
        "submit=true presses Enter after, clear=true empties it first.",
        obj({"selector": STR, "text": STR, "submit": BOOL, "clear": BOOL},
            ["text"]),
    ),
    "fill_form": (
        "fillForm",
        "Fill several fields at once: inputs, textareas, selects, "
        "checkboxes, radios and rich text editors.",
        obj({"fields": {"type": "array", "items": obj(
            {"selector": STR, "value": {}}, ["selector", "value"])}},
            ["fields"]),
    ),
    "scroll": (
        "scroll",
        "Scroll the page or an element: by x/y pixels, or to position "
        "'top'/'bottom'.",
        obj({"x": NUM, "y": NUM, "selector": STR, "position": STR}),
    ),
    "wait_for": (
        "waitFor",
        "Wait until a selector or text appears (timeout in ms).",
        obj({"selector": STR, "text": STR, "timeout": INT}),
    ),
    "screenshot": (
        "screenshot",
        "Screenshot of the visible part of the agent's tab, as an image.",
        obj(),
    ),
    "evaluate": (
        "evaluate",
        "Run JavaScript in the page and return its result (use `return`). "
        "pageWorld=true runs in the page's own JS context (app globals).",
        obj({"script": STR, "pageWorld": BOOL}, ["script"]),
    ),
    "action": (
        None,
        "Any other bridge action with raw JSON params: reload, "
        "uploadFile {selector,path}, dropFile, batch {commands[]}, "
        "fork {paths[]}, killFork, listForks, tryUntil, parallel, newWindow, "
        "getAuthContext. See `browser docs`.",
        obj({"action": STR, "params": {"type": "object"}}, ["action"]),
    ),
}


def run_bridge(action, params):
    try:
        proc = subprocess.run(
            [BROWSER, action, json.dumps(params)],
            capture_output=True,
            text=True,
            timeout=TIMEOUT,
            stdin=subprocess.DEVNULL,
        )
    except subprocess.TimeoutExpired:
        return False, f"browser {action}: no answer in {TIMEOUT}s"
    except OSError as e:
        return False, f"cannot run {BROWSER}: {e}"
    out = proc.stdout.strip()
    if proc.returncode != 0:
        err = proc.stderr.strip()
        return False, "\n".join(x for x in (out, err) if x) or \
            f"browser {action} exited {proc.returncode}"
    return True, out


def shrink(png_path):
    """HiDPI PNG screenshots run to megabytes: send a JPEG no wider than
    the model sees anyway. Falls back to the PNG without ImageMagick."""
    try:
        proc = subprocess.run(
            [MAGICK, png_path, "-resize", "1568x1568>", "-quality", "80",
             "jpeg:-"],
            capture_output=True, timeout=30, stdin=subprocess.DEVNULL)
        if proc.returncode == 0 and proc.stdout:
            return proc.stdout, "image/jpeg"
    except (OSError, subprocess.TimeoutExpired):
        pass
    with open(png_path, "rb") as f:
        return f.read(), "image/png"


def text_content(text, is_error=False):
    return {"content": [{"type": "text", "text": text}], "isError": is_error}


def call_tool(name, args):
    if name not in TOOLS:
        raise KeyError(name)
    action, _, _ = TOOLS[name]
    args = dict(args or {})
    max_chars = DEFAULT_MAX_CHARS
    if name == "action":
        action = args.get("action")
        if not action:
            return text_content("action is required", True)
        args = args.get("params") or {}
    elif name == "get_content":
        max_chars = int(args.pop("max_chars", DEFAULT_MAX_CHARS))

    ok, out = run_bridge(action, args)
    if not ok:
        return text_content(out, True)

    if action == "screenshot":
        try:
            saved = json.loads(out).get("saved")
        except ValueError:
            saved = None
        if saved and os.path.isfile(saved):
            data, mime = shrink(saved)
            os.unlink(saved)
            return {"content": [{"type": "image",
                                 "data": base64.b64encode(data).decode(),
                                 "mimeType": mime}],
                    "isError": False}

    if len(out) > max_chars:
        out = out[:max_chars] + \
            f"\n\n[truncated: {len(out)} chars, raise max_chars for more]"
    return text_content(out)


def handle(msg):
    method = msg.get("method")
    params = msg.get("params") or {}
    if method == "initialize":
        asked = params.get("protocolVersion")
        return {
            "protocolVersion": asked if asked in SUPPORTED else SUPPORTED[0],
            "capabilities": {"tools": {}},
            "serverInfo": {"name": "browser-agent-bridge", "version": "1.0"},
            "instructions": (
                "Drives the user's real, logged-in Zen browser through the "
                "Browser Agent Bridge extension. Prefer new_tab over taking "
                "over the user's tabs; read pages with get_content "
                "(annotated) and act with the selectors it gives."
            ),
        }
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": [
            {"name": n, "description": d, "inputSchema": s}
            for n, (_, d, s) in TOOLS.items()
        ]}
    if method == "tools/call":
        return call_tool(params.get("name"), params.get("arguments"))
    raise LookupError(method)


def send(obj_):
    sys.stdout.write(json.dumps(obj_) + "\n")
    sys.stdout.flush()


def main():
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            msg = json.loads(line)
        except ValueError:
            send({"jsonrpc": "2.0", "id": None,
                  "error": {"code": -32700, "message": "parse error"}})
            continue
        if "id" not in msg:  # notification
            continue
        try:
            result = handle(msg)
            send({"jsonrpc": "2.0", "id": msg["id"], "result": result})
        except KeyError as e:
            send({"jsonrpc": "2.0", "id": msg["id"],
                  "error": {"code": -32602, "message": f"unknown tool {e}"}})
        except LookupError as e:
            send({"jsonrpc": "2.0", "id": msg["id"],
                  "error": {"code": -32601, "message": f"no method {e}"}})
        except Exception as e:  # keep the server alive on any tool bug
            send({"jsonrpc": "2.0", "id": msg["id"],
                  "result": text_content(f"{type(e).__name__}: {e}", True)})


if __name__ == "__main__":
    main()
