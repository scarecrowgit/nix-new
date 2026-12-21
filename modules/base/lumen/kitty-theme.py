# kitty `geninclude`: prints the extra settings of the current ashd theme. kitty runs it at
# start and on every config reload, which `ashd theme set` triggers (SIGUSR1).
import os

state = os.environ.get("ASHD_STATE_DIR") or os.path.join(
    os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "ashd"
)
try:
    with open(os.path.join(state, "theme")) as f:
        theme = f.read().strip()
except OSError:
    theme = ""
if theme == "lumen":
    print("include /etc/kitty/lumen.conf")
