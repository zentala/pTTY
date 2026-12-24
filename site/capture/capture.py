#!/usr/bin/env python3
"""Record the screens the website replays, from the real program.

usage: python3 site/capture/capture.py [remote] [stage] [use]   (Linux: tmux 3.4+, fzf, git)

Without a name it records everything. The machine must be called `server`: the
wide status bar shows user@host (docker run --hostname server).

Starts this checkout on a private stage (stage.py), with stand-in programs that
print fixed text, attaches a real client inside a second tmux (screen.py) and
reads that client's screen with `capture-pane -e`. Your own sessions are not touched.
Writes site/src/data/screens-120.json, screens-48.json, stage-120.json, stage-48.json and remote.json.
"""
import json
import re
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
METER = re.compile(r"\d+ of 480")
# Every screen is recorded for a desktop and for a phone. With icons on, the bar
# shows user@host from 120 columns, and an icon on every tab from 93.
# The demo of the first page: 18 rows is the lowest screen on which the manager
# shows all ten consoles. Beside the server box the wide screen has 22, so both
# boxes end on one line. It is a new server, where setup starts four consoles and
# six sleep.
WIDE, NARROW = 120, 48
STAGE_ROWS, USE_ROWS = {WIDE: 22, NARROW: 18}, 24
# The agent of console 2 gets its answer two seconds after somebody opens it,
# works for three seconds and then waits at its input field.
ANSWER_SECOND, AGENT_SECONDS = 2, 8
STAGE_ASLEEP = (5, 6, 7, 8, 9, 10)
HOST = "server"


def type_in(console, command, folder="~"):
    """Type a command after a clean prompt, so the screen shows both."""
    for text in (f"cd {folder}; clear", command):
        tmux("send-keys", "-t", f"console-{console}", text, "Enter")
        time.sleep(0.5)


def start_consoles(asleep):
    run("bash", str(APP / "setup.sh"))
    there = tmux("list-sessions", "-F", "#{session_name}").split()
    for number in ALL_TEN:
        name = f"console-{number}"
        if number in asleep and name in there:
            tmux("kill-session", "-t", f"={name}")
        elif number not in asleep and name not in there:
            tmux("new-session", "-d", "-s", name, "-n", "main")


def git_log(cols, commits):
    """The log of pTTY itself. git breaks a long subject between words; the terminal would cut a word."""
    run("git", "config", "--global", "format.pretty", f"%C(auto)%h%Creset %w({cols - 9},0,8)%s")
    type_in(3, f"git log -{commits} src", "~/pTTY")


def fill_consoles(cols):
    git_log(cols, 7)
    type_in(7, "bash tests/unit/test-session-list.sh", "~/pTTY")
    type_in(8, "less src/popup.sh", "~/pTTY")
    type_in(2, "codex", "~/billing")
    type_in(4, "vite")
    type_in(1, UPGRADE)
    time.sleep(4)
    type_in(5, "ptty list")


def fill_stage(cols):
    """A new server: an upgrade, an agent with a question, a short git log, a dev server."""
    git_log(cols, 5)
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
    # A frame without the meter shows the program halfway through drawing.
    screen.screens["1"] = [f for f in screen.screens["1"] if any(METER.search(screen.lines[row]) for row in f[1])]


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
    screen.press("ssh -t server ptty 3", "Enter", wait=2.5)
    screen.press("exit", "Enter", wait=1.5)
    screen.still("leave")


def record(cols, rows, name, asleep, fill):
    """The laptop, every console, the manager, the help, a lost connection, exit."""
    prepare()
    start_consoles(asleep)
    screen = Screen(cols, rows)
    screen.still("laptop")
    screen.type_connect()
    # A console takes the size of the client that looks at it.
    for number in [n for n in ALL_TEN if n not in asleep][1:] + [1]:
        screen.press(f"C-F{number}", wait=0.3)
    fill(cols)
    record_list(screen)
    screen.press("C-F12", wait=1.5)
    screen.still("12")
    screen.press("q")
    film_upgrade(screen)
    tmux("respawn-pane", "-k", "-t", "console-4", "vite")
    screen.press("C-F4", wait=0.2)
    screen.film("4", 100)
    screen.press("C-F2", wait=1.5)
    screen.film("2", AGENT_SECONDS, {ANSWER_SECOND: "Enter"})
    for number in ("3", "5", "6", "7", "8", "9", "10"):
        screen.press(f"C-F{number}", wait=1.5)
        screen.still(number)
    screen.drop()
    record_leave(screen)
    screen.save(DATA / f"{name}-{cols}.json")


def record_remote():
    """What `ssh server ptty ...` prints. ssh itself is left out of the staging."""
    steps = [
        ["list"],
        ["send", "5", "bash", "pTTY/tests/unit/test-ptty.sh"],
        ["wait", "5"],
        ["read", "5", "--new"],
    ]
    prepare()
    start_consoles(ASLEEP)
    fill_consoles(WIDE)
    run("ptty", "read", "5", "--new")
    result = []
    for step in steps:
        done = subprocess.run(["ptty", *step], env=ENV, cwd=HOME, text=True, capture_output=True)
        result.append({"args": step, "out": done.stdout, "code": done.returncode})
    (DATA / "remote.json").write_text(json.dumps(result, ensure_ascii=False, indent=1) + "\n")


JOBS = {
    "remote": [record_remote],
    "stage": [lambda cols=cols: record(cols, STAGE_ROWS[cols], "stage", STAGE_ASLEEP, fill_stage) for cols in (WIDE, NARROW)],
    "use": [lambda cols=cols: record(cols, USE_ROWS, "screens", ASLEEP, fill_consoles) for cols in (WIDE, NARROW)],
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
