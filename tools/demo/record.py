#!/usr/bin/env python3
"""Play a scene in a real terminal and save what it printed, with timing.

usage: record.py scene.json out.jsonl

A scene is {"cols", "rows", "cmd", "steps": [...]}. Each step may hold, in this
order: "step" (number of the step that starts), "lost" (the picture freezes until
the next step), "sh" (run a command outside the terminal), "cap" ([caption, keys]),
"card" (the end card), "key" (these keys go down), "send" (bytes to type at once), "type" (text typed letter
by letter), "click" ([column, row, button]), "wait" (seconds), "shot" (file name
of a still).
"""
import codecs
import fcntl
import json
import os
import pty
import select
import struct
import sys
import termios
import time


class Recorder:
    def __init__(self, scene, out):
        self.out = out
        self.start = time.time()
        self.decode = codecs.getincrementaldecoder("utf-8")("replace").decode
        pid, self.fd = pty.fork()
        if pid == 0:
            os.environ.update(TERM="xterm-256color", COLORTERM="truecolor")
            os.execvp("bash", ["bash", "-c", scene["cmd"]])
        size = struct.pack("HHHH", scene["rows"], scene["cols"], 0, 0)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, size)
        self.emit("size", [scene["cols"], scene["rows"]])

    def emit(self, kind, data):
        stamp = round(time.time() - self.start, 3)
        self.out.write(json.dumps([kind, stamp, data], ensure_ascii=False) + "\n")

    def pump(self, seconds):
        """Copy output for some seconds. False when the program ended."""
        end = time.time() + seconds
        while (left := end - time.time()) > 0:
            if not select.select([self.fd], [], [], left)[0]:
                continue
            try:
                data = os.read(self.fd, 65536)
            except OSError:
                return False
            if not data:
                return False
            self.emit("out", self.decode(data))
        return True

    def write(self, text):
        os.write(self.fd, text.encode())

    def step(self, step):
        for kind in ("step", "lost"):
            if kind in step:
                self.emit(kind, step[kind])
        if "sh" in step:
            os.system(step["sh"])
        for kind in ("cap", "card", "key"):
            if kind in step:
                self.emit(kind, step[kind])
        if "send" in step:
            self.write(step["send"])
        for char in step.get("type", ""):
            self.write(char)
            self.pump(0.07)
        if "click" in step:
            col, row, button = step["click"]
            self.write(f"\x1b[<{button};{col};{row}M\x1b[<{button};{col};{row}m")
        alive = self.pump(step.get("wait", 0.5))
        if "shot" in step:
            self.emit("shot", step["shot"])
        return alive


def main():
    with open(sys.argv[1]) as source:
        scene = json.load(source)
    with open(sys.argv[2], "w") as out:
        recorder = Recorder(scene, out)
        for step in scene["steps"]:
            if not recorder.step(step):
                break
        recorder.emit("end", None)


main()
