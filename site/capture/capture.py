#!/usr/bin/env python3
"""Record the screens the website replays, from the real program.

usage: python3 site/capture/capture.py        (Linux: tmux 3.4+, fzf, gum)

Starts this checkout on a private stage (stage.py), with the stand-in agents of
tools/demo, attaches a real client inside a second tmux and reads that client's
screen with `capture-pane -e`. Your own sessions are not touched.
Writes site/src/data/screens-80.json, screens-48.json and remote.json.
"""
import json
import os
import subprocess
import time

from ansi import to_html_lines
from stage import APP, ENV, HOME, INNER, ROOT, clean_up, outer, prepare, run, tmux

DATA = ROOT / "site/src/data"
FRAME_SECONDS = 0.4
ALL_TEN = range(1, 11)
# The page opens with two consoles asleep, whatever setup.sh starts.
ASLEEP = (9, 10)


def type_in(console, command, folder="~"):
    """Type a command after a clean prompt, so the screen shows both."""
    for text in (f"cd {folder}; clear", command):
        tmux("send-keys", "-t", f"console-{console}", text, "Enter")
        time.sleep(0.5)


def start_consoles():
    run("bash", str(APP / "setup.sh"))
    there = tmux("list-sessions", "-F", "#{session_name}").split()
    for number in ALL_TEN:
        name = f"console-{number}"
        if number in ASLEEP and name in there:
            tmux("kill-session", "-t", f"={name}")
        elif number not in ASLEEP and name not in there:
            tmux("new-session", "-d", "-s", name, "-n", "main")


class Screen:
    """A client of the staged server, seen through a second tmux."""

    def __init__(self, cols, rows):
        self.cols, self.rows = cols, rows
        self.lines, self.index, self.screens = [], {}, {}
        self.list = {}
        outer("new-session", "-d", "-s", "view", "-x", str(cols), "-y", str(rows), "bash --norc")
        for option in ("status off", "default-terminal tmux-256color", "escape-time 0"):
            outer("set", "-g", *option.split(" "))
        outer("send-keys", "-t", "view", "PS1=$'\\e[38;5;246myou@laptop\\e[0m:~$ '; clear", "Enter")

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
                frames.append([round(now, 1), rows])
            time.sleep(FRAME_SECONDS)
        self.screens[name] = frames

    def save(self):
        data = {"cols": self.cols, "rows": self.rows, "lines": self.lines, "list": self.list, "screens": self.screens}
        text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        (DATA / f"screens-{self.cols}.json").write_text(text + "\n")


def fill_consoles():
    type_in(3, "git log --oneline --no-merges -9 -- src", "~/pTTY")
    type_in(7, "bash tests/unit/test-session-list.sh", "~/pTTY")
    type_in(8, "less src/popup.sh", "~/pTTY")
    type_in(2, "codex", "~/billing")
    type_in(4, "vite")
    type_in(1, "claude", "~/api")
    time.sleep(4)


def record_list(screen):
    """The manager as it opens, then the row of every console in its other states.

    The page puts the rows together, so that the list agrees with the tabs after
    any order of keys: `here` is the row under the cursor, `seen` the row of a
    console that was opened and left again.
    """
    views = {}
    for number in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 1):
        screen.press(f"C-F{number}", wait=0.4)
        screen.press("C-F11", wait=1.4)
        views["last" if number in views else number] = screen.grab()
        screen.press("Escape", wait=0.4)
    top = next(i for i, line in enumerate(views[1]) if "F1 " in screen.lines[line])
    screen.screens["11"] = [[0, views[1]]]
    screen.list = {
        "top": top,
        "here": [views[n][top + n - 1] for n in ALL_TEN],
        "seen": [views[2 if n == 1 else "last"][top + n - 1] for n in ALL_TEN],
    }


def record(cols, rows):
    prepare()
    start_consoles()
    screen = Screen(cols, rows)
    screen.press(f"env -u TMUX tmux -S {INNER} -u attach -t console-1", "Enter")
    # A console takes the size of the client that looks at it.
    for number in (2, 3, 4, 5, 6, 7, 8, 1):
        screen.press(f"C-F{number}", wait=0.3)
    fill_consoles()
    type_in(5, "ptty list")
    record_list(screen)
    screen.press("C-F12", wait=1.5)
    screen.still("12")
    screen.press("q")
    # Films start with a restarted program, so both share the clock of the page.
    tmux("respawn-pane", "-k", "-t", "console-1", "-c", str(HOME / "api"), "claude")
    screen.film("1", 100)
    tmux("respawn-pane", "-k", "-t", "console-4", "vite")
    screen.press("C-F4", wait=0.2)
    screen.film("4", 100)
    for number in ("2", "3", "5", "7", "8", "9", "10"):
        screen.press(f"C-F{number}", wait=1.5)
        screen.still(number)
    screen.press("C-F6")
    screen.press("exit", "Enter", wait=1.5)
    screen.still("6")
    # A client that dies without saying goodbye is what a lost connection leaves.
    pid = tmux("list-clients", "-F", "#{client_pid}").split()[0]
    outer("send-keys", "-R", "-t", "view")
    os.kill(int(pid), 9)
    time.sleep(1)
    outer("respawn-pane", "-k", "-t", "view", "bash", "--norc")
    message = "client_loop: send disconnect: Broken pipe"
    prompt = "PS1=$'\\e[38;5;246myou@laptop\\e[0m:~$ '"
    screen.press(f"{prompt}; clear; echo '{message}'", "Enter")
    screen.still("drop")
    screen.save()
    outer("kill-server", check=False)


def record_remote():
    """What `ssh server ptty ...` prints. ssh itself is left out of the staging."""
    steps = [
        ["list"],
        ["send", "5", "bash", "pTTY/tests/unit/test-ptty.sh"],
        ["wait", "5"],
        ["read", "5", "--new"],
    ]
    prepare()
    start_consoles()
    fill_consoles()
    run("ptty", "read", "5", "--new")
    result = []
    for step in steps:
        done = subprocess.run(["ptty", *step], env=ENV, cwd=HOME, text=True, capture_output=True)
        result.append({"args": step, "out": done.stdout, "code": done.returncode})
    (DATA / "remote.json").write_text(json.dumps(result, ensure_ascii=False, indent=1) + "\n")


DATA.mkdir(parents=True, exist_ok=True)
try:
    record_remote()
    record(80, 24)
    record(48, 24)
finally:
    clean_up()
print(f"Recorded to {DATA}")
