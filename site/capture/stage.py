"""The private stage the recorder works on: its folders, its two tmux servers.

Every tmux call names its socket. TMUX_TMPDIR alone is not safe: when that folder
is missing, tmux silently uses the default socket, and `kill-server` then ends
the sessions of whoever runs the recorder. check-safety.sh proves that it cannot.
"""
import os
import pathlib
import shutil
import subprocess
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
DEMO = pathlib.Path("/tmp/ptty-site-demo")
HOME = pathlib.Path("/tmp/dev")  # short, because it shows up on the screens
MARKER = ".made-by-ptty-site-capture"
APP = HOME / ".tmux-persistent-console"
OUTER = DEMO / "outer.sock"
# Where tmux itself looks below TMUX_TMPDIR, so setup.sh and ptty, which name no
# socket, reach the same server.
INNER = DEMO / f"tmux/tmux-{os.getuid()}/default"
# NOTE(intent): slower than in tools/demo, so a visitor who looks around for a
# minute still finds the job running.
AGENT_PAUSE = ("sleep 0.55", "sleep 1.6")
ENV = {
    "HOME": str(HOME), "USER": "dev", "SHELL": "/bin/bash", "TERM": "xterm-256color",
    "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8", "TMUX_TMPDIR": str(DEMO / "tmux"),
    "PATH": f"{HOME}/bin:/usr/local/bin:/usr/bin:/bin", "LESSHISTFILE": "-",
}
# Without a history file no shell writes into HOME while it is being deleted.
BASHRC = r"""PATH="$HOME/bin:$PATH"
unset HISTFILE
PS1="\[\e[38;5;78m\]dev@server\[\e[0m\]:\[\e[38;5;39m\]\w\[\e[0m\]$ "
. ~/.tmux-persistent-console/safe-exit.sh
"""


def run(*args, check=True):
    if not INNER.parent.is_dir():
        raise SystemExit(f"{INNER.parent} is gone. Stopping before tmux falls back to your own server.")
    done = subprocess.run(args, env=ENV, cwd=HOME, text=True, capture_output=True)
    if check and done.returncode:
        raise SystemExit(f"{args}: {done.stderr}")
    return done.stdout


def tmux(*args, **kwargs):
    return run("tmux", "-S", str(INNER), *args, **kwargs)


def outer(*args, **kwargs):
    return run("tmux", "-S", str(OUTER), "-f", "/dev/null", *args, **kwargs)


def refuse_foreign_folders():
    for folder in (DEMO, HOME):
        if folder.is_symlink() or (folder.exists() and not (folder / MARKER).is_file()):
            raise SystemExit(f"{folder} exists and this recorder did not make it. Move it away and run again.")


def clean_up():
    refuse_foreign_folders()
    for socket in (OUTER, INNER):
        if socket.is_socket():
            subprocess.run(["tmux", "-S", str(socket), "kill-server"], capture_output=True)
            time.sleep(1)  # the programs inside still have to end
    for folder in (HOME, DEMO):
        if folder.exists():
            shutil.rmtree(folder)


def prepare():
    clean_up()
    for folder in (DEMO, HOME):
        folder.mkdir()
        (folder / MARKER).touch()
    for folder in (HOME / "bin", HOME / "billing", INNER.parent):
        folder.mkdir(parents=True)
    INNER.parent.chmod(0o700)
    shutil.copytree(ROOT / "src", APP)
    for script in [*APP.glob("*.sh"), APP / "ptty"]:
        script.chmod(0o755)
    shutil.copy(APP / "tmux.conf", HOME / ".tmux.conf")
    (HOME / ".bashrc").write_text(BASHRC)
    (HOME / ".profile").write_text(". ~/.bashrc\n")
    (HOME / "bin/ptty").write_text(f'#!/bin/bash\nexec bash {APP}/ptty "$@"\n')
    (HOME / "bin/ptty").chmod(0o755)
    run("git", "clone", "-q", str(ROOT), str(HOME / "pTTY"))
    # The site shows the bar with icons, which a new installation has only after a yes.
    # Updates are off, so the help of the stage asks nobody for the newest version.
    (HOME / ".config/ptty").mkdir(parents=True)
    (HOME / ".config/ptty/config").write_text("PTTY_ICONS=on\nPTTY_UPDATES=off\n")
    stand_in("vite", "vite", (ROOT / "tools/demo/agents/vite").read_text().replace(*AGENT_PAUSE))
    stand_in("codex", "codex", (ROOT / "site/capture/programs/codex").read_text())
    # `sudo apt full-upgrade` on the stage runs the meter in programs/upgrade.
    stand_in("sudo", "apt", (ROOT / "site/capture/programs/upgrade").read_text())


def stand_in(command, shown_as, script):
    """A command of the stage that runs a script which prints fixed text."""
    (DEMO / shown_as).write_text(script)
    # exec -a: tmux shows argv[0] as the running program.
    (HOME / "bin" / command).write_text(f"#!/bin/bash\nexec -a {shown_as} bash {DEMO}/{shown_as}\n")
    (HOME / "bin" / command).chmod(0o755)
