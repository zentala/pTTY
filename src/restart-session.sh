#!/bin/bash
# restart-session.sh <session> - give a console a fresh shell.
# Respawns the shell in place instead of killing the session, so everyone
# attached to it stays connected.

session="${1:-}"
if [ -z "$session" ]; then
    echo "usage: restart-session.sh <session>" >&2
    exit 1
fi

if ! tmux has-session -t "=$session" 2>/dev/null; then
    exec tmux new-session -d -s "$session" -n main
fi

tmux kill-window -a -t "=$session:" 2>/dev/null
tmux clear-history -t "=$session:" 2>/dev/null
# -C only clears the "needs you" mark; it kills nothing.
tmux kill-session -C -t "=$session" 2>/dev/null
# Without a command respawn-window repeats the one the window was opened with,
# which may be a program and not a shell. -l: tmux starts login shells too.
tmux respawn-window -k -t "=$session:" "exec '$(tmux show-options -gv default-shell)' -l"
