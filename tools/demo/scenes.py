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


def press(name, wait, **extra):
    return {"key": name, "send": KEYS[name], "wait": wait, **extra}


def tour():
    cols, rows = 100, 27
    tab4 = 8 + 4 * 3 + 2  # inside "F4" on the bar at this width
    return {"cols": cols, "rows": rows, "cmd": f"bash {DEMO}/laptop.sh", "steps": [
        {"cap": "Plain ssh. Nothing to install on your laptop.", "wait": 0.7},
        {"type": "ssh server\r", "wait": 0.2},
        {"cap": "Console 1: an agent at work", "wait": 2.6},
        press("Ctrl+F2", 1.9, cap="Console 2 was amber: this agent needs an answer"),
        press("Enter", 1.6, cap="Answer it"),
        press("Ctrl+F11", 1.8, cap="All ten consoles, with a live preview"),
        press("Up", 2.0),
        press("Enter", 1.6, cap="Back in console 1"),
        {"cap": "The connection drops", "sh": f"bash {DEMO}/drop.sh", "wait": 2.4},
        {"cap": "Connect again", "type": "ssh server\r", "wait": 0.2},
        {"cap": "The agent never stopped", "wait": 3.0},
        {"cap": "The mouse works too", "click": [tab4, rows, 0], "wait": 1.6},
        press("Ctrl+F5", 1.8, cap="Console 5 was asleep. Its key starts it"),
        press("Ctrl+F12", 3.2, cap="Forgot a key? One page of help"),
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
