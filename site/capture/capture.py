#!/usr/bin/env python3
"""Record the screens the website replays, from the real program.

usage: python3 site/capture/capture.py [remote] [stage] [use]   (Linux: tmux 3.4+, fzf, git)

Without a name it records everything. The machine must be called `server`: from
110 columns the status bar shows user@host (docker run --hostname server).

Starts this checkout on a private stage (stage.py), with stand-in programs that
print fixed text, attaches a real client inside a second tmux (screen.py) and
reads that client's screen with `capture-pane -e`. Your own sessions are not touched.
Writes site/src/data/screens-80.json, screens-48.json, stage-120.json, stage-48.json and remote.json.
"""
import json
import socket
import subprocess
import sys
import time

from screen import Screen
from stage import APP, ENV, HOME, ROOT, clean_up, prepare, run, tmux

DATA = ROOT / "site/src/data"
ALL_TEN = range(1, 11)
# The page "Use" opens with two consoles asleep, whatever setup.sh starts.
ASLEEP = (9, 10)
UPGRADE = "sudo apt full-upgrade"
# The meter of programs/upgrade takes about 151 seconds; the film ends on "480 of 480".
UPGRADE_SECONDS = 154
# The demo of the first page: twelve rows and the bar, for a desktop and for a phone.
STAGE_SIZES = ((120, 13), (48, 13))
HOST = "server"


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


def fill_consoles():
    type_in(3, "git log --oneline --no-merges -9 -- src", "~/pTTY")
    type_in(7, "bash tests/unit/test-session-list.sh", "~/pTTY")
    type_in(8, "less src/popup.sh", "~/pTTY")
    type_in(2, "codex", "~/billing")
    type_in(4, "vite")
    type_in(1, UPGRADE)
    time.sleep(4)


def film_upgrade(screen):
    """Films start with a restarted program, so every console shares the clock of the page."""
    tmux("respawn-pane", "-k", "-t", "console-1")
    time.sleep(1)
    type_in(1, UPGRADE)
    screen.film("1", UPGRADE_SECONDS)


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


def record_leave(screen):
    """What the laptop shows after `exit` in a console: the note of leave.sh."""
    screen.laptop()
    screen.press("ssh -t server ptty 3", "Enter", wait=1.5)
    screen.press("exit", "Enter", wait=1.5)
    screen.still("leave")


def record(cols, rows):
    """The page "Use": every console, the manager, the help, a lost connection, exit."""
    prepare()
    start_consoles()
    screen = Screen(cols, rows)
    screen.press("ssh -t server ptty", "Enter")
    # A console takes the size of the client that looks at it.
    for number in (2, 3, 4, 5, 6, 7, 8, 1):
        screen.press(f"C-F{number}", wait=0.3)
    fill_consoles()
    type_in(5, "ptty list")
    record_list(screen)
    screen.press("C-F12", wait=1.5)
    screen.still("12")
    screen.press("q")
    film_upgrade(screen)
    tmux("respawn-pane", "-k", "-t", "console-4", "vite")
    screen.press("C-F4", wait=0.2)
    screen.film("4", 100)
    for number in ("2", "3", "5", "6", "7", "8", "9", "10"):
        screen.press(f"C-F{number}", wait=1.5)
        screen.still(number)
    screen.drop()
    record_leave(screen)
    screen.save(DATA / f"screens-{cols}.json")


def record_stage(cols, rows):
    """The first page: a new server. Four consoles run, six sleep, one of them has just woken."""
    prepare()
    run("bash", str(APP / "setup.sh"))
    screen = Screen(cols, rows)
    screen.still("laptop")
    screen.press("ssh -t server ptty", "Enter")
    for number in (2, 4, 1):
        screen.press(f"C-F{number}", wait=0.3)
    type_in(2, "codex", "~/billing")
    type_in(4, "vite")
    type_in(1, UPGRADE)
    screen.film("1", UPGRADE_SECONDS)
    screen.press("C-F2", wait=1.5)
    screen.still("2")
    # NOTE(intent): a console that starts shows its prompt within a twentieth of
    # a second. No film catches the empty screen before it every time, so the
    # page draws that moment itself and this is the screen that follows.
    screen.press("C-F5", wait=1.5)
    screen.still("5")
    screen.drop()
    screen.save(DATA / f"stage-{cols}.json")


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


JOBS = {
    "remote": [record_remote],
    "stage": [lambda size=size: record_stage(*size) for size in STAGE_SIZES],
    "use": [lambda cols=cols: record(cols, 24) for cols in (80, 48)],
}
if socket.gethostname() != HOST:
    raise SystemExit(f"This machine is not called {HOST}, and its name would show in the status bar. "
                     f"Record in a container: docker run --hostname {HOST} ..., see check-safety.sh.")
DATA.mkdir(parents=True, exist_ok=True)
try:
    for name in sys.argv[1:] or JOBS:
        for job in JOBS[name]:
            job()
finally:
    clean_up()
print(f"Recorded to {DATA}")
