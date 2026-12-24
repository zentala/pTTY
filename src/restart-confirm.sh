#!/bin/bash
# restart-confirm.sh <session> - ask, then reset a console: end its program, start a new shell.
# Used by Prefix+R, the manager and the tab menu. "No" is the default answer.

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
session="$1"
label="$session"
[[ "$session" =~ ^console-([0-9]+)$ ]] && label="F${BASH_REMATCH[1]}"

running=$(tmux display-message -p -t "=$session:" '#{pane_current_command}' 2>/dev/null)

clear
printf '\n  Reset console \033[1;38;5;39m%s\033[0m?\n\n' "$label"
printf '  This ends \033[1m%s\033[0m, erases what it printed\n  and starts a new shell.\n' "${running:-the shell}"
printf '  You stay connected. Other consoles are not touched.\n\n'

key=$'\033[38;5;255;48;5;238m' off=$'\033[0m'
printf '  %s y %s Reset    %s Enter %s Keep it\n' "$key" "$off" "$key" "$off"

while read -rsn1 answer; do
    case "$answer" in
        [Yy]) exec bash "$DIR/restart-session.sh" "$session" ;;
        [NnQq]|"") exit 0 ;;
        # An arrow key is Esc with more behind it, and answers nothing.
        $'\033') read -rsn8 -t 0.05 rest; [ -n "$rest" ] || exit 0 ;;
    esac
done
