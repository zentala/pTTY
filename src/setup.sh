#!/bin/bash
# ~/.tmux-persistent-console/setup.sh
# Starts consoles 1-4. The others stay asleep until someone opens them.
# PTTY_AWAKE=10 in ~/.config/ptty/config starts more. Never touches a console
# that runs already.

# shellcheck source=lib/session-list.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/session-list.sh"

CONFIG="$HOME/.config/ptty/config"
DEFAULT_AWAKE=4

# How many consoles to start. The file is read as text and never run.
awake_count() {
    local value number="^[\"']?([1-9]|10)[\"']?[[:space:]]*(#.*)?$" nothing="^(\"\"|'')?[[:space:]]*(#.*)?$"
    if [ -e "$CONFIG" ] && { [ -d "$CONFIG" ] || [ ! -r "$CONFIG" ]; }; then
        printf 'Cannot read %s. Starting %s consoles.\n' "$CONFIG" "$DEFAULT_AWAKE" >&2
    fi
    # \xEF\xBB\xBF: the mark some Windows editors put at the start of a file.
    value=$(LC_ALL=C sed -n $'1s/^\xEF\xBB\xBF//; s/^[[:space:]]*\\(export[[:space:]]\\{1,\\}\\)\\{0,1\\}PTTY_AWAKE[[:space:]]*=[[:space:]]*//p' \
        "$CONFIG" 2>/dev/null | tail -n 1)
    if [[ "$value" =~ $number ]]; then
        echo "${BASH_REMATCH[1]}"
        return
    fi
    [[ "$value" =~ $nothing ]] || printf 'PTTY_AWAKE in %s is %q. It must be a number from 1 to 10. Using %s.\n' \
        "$CONFIG" "$value" "$DEFAULT_AWAKE" >&2
    echo "$DEFAULT_AWAKE"
}

awake=$(awake_count)
running="" asleep=""
for n in {1..10}; do
    [ "$n" -gt "$awake" ] || wake_session "console-$n"
    if tmux has-session -t "=console-$n" 2>/dev/null; then running+=" $n"; else asleep+=" $n"; fi
done

echo "Awake consoles:${running:- none}"
[ -z "$asleep" ] || echo "Asleep:$asleep. Press the key of one (Ctrl+F1-F10) or click its tab, and it starts."
# A failed service takes the tmux server down with it. One console that did not
# start is no reason to end the others.
[ -n "$running" ]
