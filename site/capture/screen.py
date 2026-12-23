"""The laptop of the recordings: a terminal in a second tmux that looks at the stage."""
import json
import os
import time

from ansi import to_html_lines
from stage import outer, tmux

FRAME_SECONDS = 0.4
PROMPT = "PS1=$'\\e[38;5;246myou@laptop\\e[0m:~$ '"
# NOTE(intent): there is no sshd on the stage. "ssh -t server ptty 3" runs the real
# ptty with the mark that login.sh and sshd leave, so leave.sh prints what it
# prints over ssh.
SSH = 'ssh() { shift 2; PTTY_FROM_LOGIN=1 env -u TMUX "$@"; }'
CONNECT = "ssh -t server ptty"
# NOTE(intent): there is no network on the stage to lose. This ssh prints the line
# that OpenSSH prints when the connection is gone, and ends the way it ends then.
LOST_SSH = "ssh() { echo 'client_loop: send disconnect: Broken pipe'; return 255; }"


class Screen:
    """A client of the staged server, seen through a second tmux."""

    def __init__(self, cols, rows):
        self.cols, self.rows = cols, rows
        self.lines, self.index, self.screens = [], {}, {}
        self.list = {}
        outer("new-session", "-d", "-s", "view", "-x", str(cols), "-y", str(rows), "bash --norc")
        for option in ("status off", "default-terminal tmux-256color", "escape-time 0"):
            outer("set", "-g", *option.split(" "))
        self.laptop()

    def laptop(self):
        """A clean laptop prompt."""
        self.press(f"{PROMPT}; {SSH}; clear", "Enter")

    def press(self, *keys, wait=1.0):
        outer("send-keys", "-t", "view", *keys)
        time.sleep(wait)

    def grab(self):
        """The visible rows as numbers of unique lines; the last row is the bar."""
        raw = outer("capture-pane", "-e", "-N", "-p", "-t", "view")
        rows = to_html_lines(raw, self.rows)
        for row in rows:
            if row not in self.index:
                self.index[row] = len(self.lines)
                self.lines.append(row)
        return [self.index[row] for row in rows]

    def still(self, name):
        self.screens[name] = [[0, self.grab()]]

    def film(self, name, seconds):
        frames, start = [], time.time()
        while (now := time.time() - start) < seconds:
            rows = self.grab()
            if not frames or frames[-1][1] != rows:
                frames.append([round(now, 2), rows])
            time.sleep(FRAME_SECONDS)
        self.screens[name] = frames

    def drop(self):
        """A client that dies without saying goodbye is what a lost connection leaves."""
        pid = tmux("list-clients", "-F", "#{client_pid}").split()[0]
        outer("send-keys", "-R", "-t", "view")
        os.kill(int(pid), 9)
        time.sleep(1)
        outer("respawn-pane", "-k", "-t", "view", "bash", "--norc")
        # The laptop's own screen is back: the command that connected, what ssh said, the prompt.
        self.laptop()
        self.press(f"{LOST_SSH}; clear", "Enter")
        self.press(CONNECT, "Enter")
        self.still("drop")

    def save(self, path):
        data = {"cols": self.cols, "rows": self.rows, "lines": self.lines, "list": self.list, "screens": self.screens}
        path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n")
        outer("kill-server", check=False)
