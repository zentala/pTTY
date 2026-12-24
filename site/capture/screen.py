"""The laptop of the recordings: a terminal in a second tmux that looks at the stage."""
import json
import os
import time

from ansi import to_html_lines
from stage import DEMO, outer, tmux

FRAME_SECONDS = 0.4
PROMPT = "PS1=$'\\e[38;5;246myou@laptop\\e[0m:~$ '"
CONNECT = "ssh -t server ptty"
# While this file exists, the network of the stage is "gone".
LOST = DEMO / "lost"
# NOTE(intent): there is no sshd and no network on the stage. "ssh -t server ptty 3"
# runs the real ptty with the mark that login.sh and sshd leave, so leave.sh prints
# what it prints over ssh. One second stands for the time a real connection takes;
# OpenSSH prints nothing in that time when it logs in with a key. Without a
# network this ssh prints the line that OpenSSH prints when the connection is
# gone, and ends the way it ends then.
SSH = (f"ssh() {{ if [ -e {LOST} ]; then echo 'client_loop: send disconnect: Broken pipe'; return 255; fi; "
       'shift 2; sleep 1; PTTY_FROM_LOGIN=1 env -u TMUX "$@"; }')
# A terminal that was opened again still knows the last command: arrow up brings it back.
REMEMBER = f'history -s "{CONNECT}"'
KEY_SECONDS = 0.08
CONNECT_SECONDS = 2.5
# How long a program takes to draw its answer to a key.
KEY_SHOWS_SECONDS = 0.15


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

    def laptop(self, remember=False):
        """A clean laptop prompt."""
        self.press(f"{PROMPT}; {SSH}; {REMEMBER if remember else ':'}; clear", "Enter")

    def frame(self, at):
        """The screen with the place of its cursor: column, row."""
        column, row = outer("display-message", "-p", "-t", "view", "#{cursor_x} #{cursor_y}").split()
        return [at, self.grab(), [int(column), int(row)]]

    def enter(self, frames):
        """Enter, the moment before the connection is there, and then the connection."""
        self.press("Enter", wait=0.35)
        frames.append(self.frame(len(frames)))
        time.sleep(CONNECT_SECONDS)

    def type_connect(self, name="typing"):
        """The command typed key by key, one frame a key, then Enter."""
        frames = [self.frame(0)]
        for key in CONNECT:
            outer("send-keys", "-l", "-t", "view", key)
            time.sleep(KEY_SECONDS)
            frames.append(self.frame(len(frames)))
        self.enter(frames)
        self.screens[name] = frames

    def recall(self, name):
        """From a prompt: arrow up brings the command back, Enter runs it."""
        frames = [self.frame(0)]
        self.press("Up", wait=0.3)
        frames.append(self.frame(1))
        self.enter(frames)
        self.screens[name] = frames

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

    def film(self, name, seconds, keys=None):
        """Frames of what changes. `keys` are pressed at their second, as a visitor would."""
        frames, start, keys = [], time.time(), dict(keys or {})
        while (now := time.time() - start) < seconds:
            for second in [s for s in keys if s <= now]:
                self.press(keys.pop(second), wait=KEY_SHOWS_SECONDS)
                now = time.time() - start
            rows = self.grab()
            if not frames or frames[-1][1] != rows:
                frames.append([round(now, 2), rows])
            time.sleep(FRAME_SECONDS)
        self.screens[name] = frames

    def lose(self, remember=False):
        """A client that dies without saying goodbye is what a lost connection leaves. Then a clean laptop."""
        pid = tmux("list-clients", "-F", "#{client_pid}").split()[0]
        outer("send-keys", "-R", "-t", "view")
        os.kill(int(pid), 9)
        time.sleep(1)
        outer("respawn-pane", "-k", "-t", "view", "bash", "--norc")
        self.laptop(remember)

    def lost(self):
        """The laptop's own screen after a lost connection: the command that connected, what ssh said, the prompt."""
        self.lose()
        LOST.touch()
        self.press(CONNECT, "Enter")
        LOST.unlink()

    def drop(self):
        """The laptop after a lost connection, two ways back in, and a terminal that was closed and opened again."""
        self.lost()
        self.still("drop")
        self.type_connect("retype")
        self.lost()
        self.recall("again")
        self.lose(remember=True)
        self.recall("fresh")
        self.lose()

    def save(self, path):
        data = {"cols": self.cols, "rows": self.rows, "lines": self.lines, "list": self.list, "screens": self.screens}
        path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n")
        outer("kill-server", check=False)
