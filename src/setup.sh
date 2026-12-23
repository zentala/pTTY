#!/bin/bash
# ~/.tmux-persistent-console/setup.sh
# Starts consoles 1-4. The others stay asleep until someone opens them.
# PTTY_AWAKE=10 in ~/.config/ptty/config starts more. Never touches a console
# that runs already.

# shellcheck source=lib/session-list.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/session-list.sh"
# shellcheck source=lib/config.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/config.sh"

awake=$(setting awake)
written=$(config_value awake)
if [ -e "$CONFIG" ] && { [ -d "$CONFIG" ] || [ ! -r "$CONFIG" ]; }; then
    printf 'Cannot read %s. Starting %s consoles.\n' "$CONFIG" "$awake" >&2
elif [ -n "$written" ] && [ "$written" != "$awake" ]; then
    printf 'PTTY_AWAKE in %s is %q. It must be a number from 1 to 10. Using %s.\n' "$CONFIG" "$written" "$awake" >&2
fi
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
