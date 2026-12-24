#!/bin/bash
# popup.sh <manager|help|restart> <client> [session]
# Opens a pTTY popup on the client that asked for it. One place decides the
# size, border and title, so every popup looks the same.

view="$1"
client="$2"
session="${3:-}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# list-clients, not display-message -c: tmux 3.2 rejects the latter with -p.
read -r _ cols rows < <(tmux list-clients -F '#{client_name} #{client_width} #{client_height}' \
    | grep -F -- "$client ")
[ -n "$rows" ] || { echo "popup.sh: no client '$client'" >&2; exit 1; }

case "$view" in
    manager) title=" pTTY · Consoles "      width=$((cols * 92 / 100)) height=$((rows * 88 / 100)) ;;
    help)    title=" pTTY · Help "          width=78 height=21 ;;
    restart) title=" pTTY · Reset console "  width=58 height=14 ;;
    *) echo "popup.sh: unknown view '$view'" >&2; exit 1 ;;
esac

# Small terminals get the whole screen instead of a cramped box.
if [ "$cols" -lt 90 ] && [ "$view" = "manager" ]; then width=$cols; height=$((rows - 1)); fi
if [ "$cols" -lt 78 ] && [ "$view" = "help" ]; then height=$((rows - 1)); fi
[ "$width" -gt "$cols" ] && width=$cols
[ "$height" -gt $((rows - 1)) ] && height=$((rows - 1))

# Rounded borders and titles need tmux 3.3; 3.2 opens a plain popup.
style=()
case "$(tmux -V)" in
    "tmux 3.2"*) ;;
    *) style=(-b rounded -S "fg=colour39" -T "$title") ;;
esac

case "$view" in
    manager) script="$DIR/mission-control.sh" ;;
    help)    script="$DIR/help-reference.sh" ;;
    restart) script="$DIR/restart-confirm.sh" ;;
esac

# The status bar lights F11 or F12 on this terminal while its popup is open. tmux
# edits the option itself (-F), so two terminals cannot overwrite each other.
others="#{s| $client=[a-z]* ||:@ptty_popup}"
tmux set-option -gF @ptty_popup "$others $client=$view "
tmux display-popup -E -c "$client" -w "$width" -h "$height" "${style[@]}" \
    "bash $(printf '%q %q %q' "$script" "$session" "$client")"
tmux set-option -gF @ptty_popup "$others"
# Closing a popup with Esc is not an error; run-shell would print one.
exit 0
