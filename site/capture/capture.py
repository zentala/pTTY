#!/usr/bin/env python3
"""Record the screens the website replays, from the real program.

usage: python3 site/capture/capture.py        (Linux: tmux 3.4+, fzf, gum)

Starts this checkout in a private HOME and tmux socket, with the stand-in agents
of tools/demo, attaches a real client inside a second tmux and reads that
client's screen with `capture-pane -e`. Your own sessions are not touched.
Writes site/src/data/screens-80.json, screens-48.json and remote.json.
"""
import json
import os
import pathlib
import shutil
import subprocess
import time

from ansi import to_html_lines

ROOT = pathlib.Path(__file__).resolve().parents[2]
DATA = ROOT / "site/src/data"
DEMO = pathlib.Path("/tmp/ptty-site-demo")
HOME = pathlib.Path("/tmp/dev")  # short, because it shows up on the screens
APP = HOME / ".tmux-persistent-console"
OUTER = DEMO / "outer.sock"
FRAME_SECONDS = 0.4
# NOTE(intent): slower than in tools/demo, so a visitor who looks around for a
# minute still finds the job running.
AGENT_PAUSE = ("sleep 0.55", "sleep 1.6")
ENV = {
    "HOME": str(HOME), "USER": "dev", "SHELL": "/bin/bash", "TERM": "xterm-256color",
    "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8", "TMUX_TMPDIR": str(DEMO / "tmux"),
    "PATH": f"{HOME}/bin:/usr/local/bin:/usr/bin:/bin",
}
BASHRC = r"""PATH="$HOME/bin:$PATH"
PS1="\[\e[38;5;78m\]dev@server\[\e[0m\]:\[\e[38;5;39m\]\w\[\e[0m\]$ "
. ~/.tmux-persistent-console/safe-exit.sh
"""


def run(*args, check=True):
    done = subprocess.run(args, env=ENV, cwd=HOME, text=True, capture_output=True)
    if check and done.returncode:
        raise SystemExit(f"{args}: {done.stderr}")
    return done.stdout


def outer(*args, **kwargs):
    return run("tmux", "-S", str(OUTER), "-f", "/dev/null", *args, **kwargs)


def clean_up():
    if HOME.exists():
        run("tmux", "kill-server", check=False)
        outer("kill-server", check=False)  # left by a run that was stopped
    shutil.rmtree(DEMO, ignore_errors=True)
    shutil.rmtree(HOME, ignore_errors=True)


def prepare():
    clean_up()
    for folder in (HOME / "bin", HOME / "api", HOME / "billing", DEMO / "tmux"):
        folder.mkdir(parents=True)
    (DEMO / "tmux").chmod(0o700)
    shutil.copytree(ROOT / "src", APP)
    for script in [*APP.glob("*.sh"), APP / "ptty"]:
        script.chmod(0o755)
    shutil.copy(APP / "tmux.conf", HOME / ".tmux.conf")
    (HOME / ".bashrc").write_text(BASHRC)
    (HOME / ".profile").write_text(". ~/.bashrc\n")
    (HOME / "bin/ptty").write_text(f'#!/bin/bash\nexec bash {APP}/ptty "$@"\n')
    (HOME / "bin/ptty").chmod(0o755)
    run("git", "clone", "-q", str(ROOT), str(HOME / "pTTY"))
    for agent in ("claude", "codex", "vite"):
        text = (ROOT / "tools/demo/agents" / agent).read_text().replace(*AGENT_PAUSE)
        (DEMO / agent).write_text(text)
        # exec -a: tmux shows argv[0] as the running program.
        (HOME / "bin" / agent).write_text(f"#!/bin/bash\nexec -a {agent} bash {DEMO}/{agent}\n")
        (HOME / "bin" / agent).chmod(0o755)


def type_in(console, command, folder="~"):
    """Type a command after a clean prompt, so the screen shows both."""
    for text in (f"cd {folder}; clear", command):
        run("tmux", "send-keys", "-t", f"console-{console}", text, "Enter")
        time.sleep(0.5)


def start_consoles():
    run("bash", str(APP / "setup.sh"))
    for asleep in (9, 10):
        run("tmux", "kill-session", "-t", f"console-{asleep}")


class Screen:
    """A client of the staged server, seen through a second tmux."""

    def __init__(self, cols, rows):
        self.cols, self.rows = cols, rows
        self.lines, self.index, self.screens = [], {}, {}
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
        data = {"cols": self.cols, "rows": self.rows, "lines": self.lines, "screens": self.screens}
        text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        (DATA / f"screens-{self.cols}.json").write_text(text + "\n")


def fill_consoles():
    type_in(3, "git log --oneline --no-merges -9", "~/pTTY")
    type_in(7, "bash tests/unit/test-session-list.sh", "~/pTTY")
    type_in(8, "less src/popup.sh", "~/pTTY")
    type_in(2, "codex", "~/billing")
    type_in(4, "vite")
    type_in(1, "claude", "~/api")
    time.sleep(4)


def record(cols, rows):
    prepare()
    start_consoles()
    screen = Screen(cols, rows)
    screen.press("env -u TMUX tmux -u attach -t console-1", "Enter")
    # A console takes the size of the client that looks at it.
    for number in (2, 3, 4, 5, 6, 7, 8, 1):
        screen.press(f"C-F{number}", wait=0.3)
    fill_consoles()
    screen.press("C-F11", wait=2)
    screen.press("Down", wait=2)
    screen.still("11")
    screen.press("Escape")
    screen.press("C-F12", wait=1.5)
    screen.still("12")
    screen.press("q")
    # Films start with a restarted program, so both share the clock of the page.
    run("tmux", "respawn-pane", "-k", "-t", "console-1", "-c", str(HOME / "api"), "claude")
    screen.film("1", 100)
    run("tmux", "respawn-pane", "-k", "-t", "console-4", "vite")
    screen.press("C-F4", wait=0.2)
    screen.film("4", 100)
    type_in(5, "ptty list")
    for number in ("2", "3", "5", "7", "8", "9", "10"):
        screen.press(f"C-F{number}", wait=1.5)
        screen.still(number)
    screen.press("C-F6")
    screen.press("exit", "Enter", wait=1.5)
    screen.still("6")
    # A client that dies without saying goodbye is what a lost connection leaves.
    pid = run("tmux", "list-clients", "-F", "#{client_pid}").split()[0]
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
record_remote()
record(80, 24)
record(48, 24)
clean_up()
print(f"Recorded to {DATA}")
