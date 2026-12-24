#!/bin/bash
# The laptop side of the animation. "ssh" is played by a tmux client on the same
# machine; drop.sh kills that client the way a lost network does.
. /tmp/ptty-demo/env.sh
while true; do
    printf '\033[38;5;246myou@laptop\033[0m:~$ '
    read -r _ || exit
    in_demo tmux -u attach -t console-1 2> /dev/null
    # The killed client leaves the terminal non-blocking; bash cannot read then.
    python3 -c 'import os; os.set_blocking(0, True)'
    # What a terminal looks like after ssh dies: leave tmux's screen and mouse mode.
    printf '\033[?1049l\033[?1000l\033[?1002l\033[?1006l\033[?25h\033[0m\033[2J\033[H'
    printf 'client_loop: send disconnect: Broken pipe\n'
done
