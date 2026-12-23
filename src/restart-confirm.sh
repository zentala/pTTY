#!/bin/bash
# restart-confirm.sh [session] - ask, then reset a console to a clean shell.
# Used by Prefix+R, the manager and the tab menu. "No" is the default answer.

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
session="${1:-$(tmux display-message -p '#{client_session}')}"
label="$session"
[[ "$session" =~ ^console-([0-9]+)$ ]] && label="F${BASH_REMATCH[1]}"

running=$(tmux display-message -p -t "=$session:" '#{pane_current_command}' 2>/dev/null)

clear
printf '\n  Reset \033[1;38;5;39m%s\033[0m to a clean shell?\n\n' "$label"
printf '  This stops \033[1m%s\033[0m and erases what it printed.\n' "${running:-the shell}"
printf '  You stay connected. Other consoles are not touched.\n\n'

if command -v gum &>/dev/null; then
    gum confirm --default=false --affirmative "Reset" --negative "Keep it" \
        --selected.background 39 --selected.foreground 16 "" || exit 0
else
    printf '  Reset? [y/N] '
    read -rsn1 answer
    [[ "$answer" =~ ^[Yy]$ ]] || exit 0
fi

bash "$DIR/restart-session.sh" "$session"
