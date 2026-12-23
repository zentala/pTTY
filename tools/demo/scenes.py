#!/usr/bin/env python3
"""Write the scene files record.py plays: the README animation and the stills.

usage: scenes.py <outdir>
"""
import json
import pathlib
import sys

KEYS = {
    "Ctrl+F1": "\x1b[1;5P", "Ctrl+F2": "\x1b[1;5Q", "Ctrl+F3": "\x1b[1;5R",
    "Ctrl+F5": "\x1b[15;5~", "Ctrl+F11": "\x1b[23;5~", "Ctrl+F12": "\x1b[24;5~",
    "Up": "\x1b[A", "Down": "\x1b[B", "Enter": "\r", "Esc": "\x1b",
}
DEMO = "/tmp/ptty-demo"


def say(text, wait, keys="", **extra):
    """A caption, with the keys it talks about. It stands `wait` seconds before the next event."""
    return {"cap": [text, keys], "wait": wait, **extra}


def press(name, wait):
    return {"key": name, "send": KEYS[name], "wait": wait}


# One idea per step. The caption always comes first, then the screen changes.
#   1 it is plain ssh   2 one key per console   3 one key for all of them
#   4 the line is cut   5 the program went on without you
# {cut} and {now} are the agent's file counter, read from the recorded screen.
def tour():
    return {"cols": 74, "rows": 19, "cmd": f"bash {DEMO}/laptop.sh", "steps": [
        say("Log in with ssh, as always.", 1.6, step=1),
        {"type": "ssh server", "wait": 0.4},
        {"send": "\r", "wait": 0.4},
        say("Console 1 opens. An AI agent is at work.", 2.5),
        say("Console 2 is amber: it waits for you.", 2.4, "Ctrl+F2", step=2),
        press("Ctrl+F2", 1.0),
        say("Ctrl+F1 to Ctrl+F10: one key per console.", 2.6),
        say("Lost track? One key lists all ten.", 2.0, "Ctrl+F11", step=3),
        press("Ctrl+F11", 2.1),
        say("Pick one and open it.", 0.8, "Up"),
        press("Up", 0.7),
        say("Pick one and open it.", 0.5, "Enter"),
        press("Enter", 1.1),
        say("Now the Wi-Fi drops.", 1.6, step=4),
        {"lost": True, "sh": f"bash {DEMO}/drop.sh", "wait": 1.0},
        say("Your laptop is offline. The server is not.", 2.5),
        say("Log in again.", 1.1, step=5),
        {"type": "ssh server", "wait": 0.4},
        {"send": "\r", "wait": 0.5},
        say("Cut at file {cut}, back at file {now}. It never stopped.", 3.4),
        {"card": True, "wait": 0.1},
    ]}


def stills(name, cols, rows):
    tab2 = 14 if cols >= 70 else 4
    return {"cols": cols, "rows": rows, "cmd": f"bash {DEMO}/attach.sh", "steps": [
        {"wait": 5, "shot": f"{name}-console"},
        {"send": KEYS["Ctrl+F11"], "wait": 1.5},
        {"send": KEYS["Down"], "wait": 1.5, "shot": f"{name}-manager"},
        {"send": KEYS["Esc"], "wait": 0.8},
        {"send": KEYS["Ctrl+F12"], "wait": 1.2, "shot": f"{name}-help"},
        {"send": "q", "wait": 0.8},
        {"click": [tab2, rows, 2], "wait": 1, "shot": f"{name}-tab-menu"},
        {"send": KEYS["Esc"], "wait": 0.8},
        {"send": KEYS["Ctrl+F2"], "wait": 0.6},
        {"send": "\x02R", "wait": 1.5, "shot": f"{name}-reset"},
        {"send": KEYS["Esc"], "wait": 0.5},
    ]}


outdir = pathlib.Path(sys.argv[1])
for name, scene in {
    "tour": tour(),
    "full": stills("full", 213, 50),
    "phone": stills("phone", 56, 30),
}.items():
    (outdir / f"{name}.json").write_text(json.dumps(scene))
