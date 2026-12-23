#!/bin/bash
# leave.sh <console number> - what you read after you left a console. tmux runs it on
# your own terminal, in place of the client: detach-client -E "exec bash leave.sh 3".

echo "Console $1 keeps running on this server."
# When sshd or login.sh started the client, the connection ends now, and the next
# command is typed on another computer.
if [ -n "${PTTY_FROM_LOGIN:-}" ] || [[ "$(ps -o comm= -p "$PPID" 2>/dev/null)" == *sshd* ]]; then
    echo "Come back:       the same ssh command"
    echo "Start it fresh:  come back, then Ctrl+B R"
else
    echo "Come back:       ptty $1"
    echo "Start it fresh:  ptty reset $1"
fi
# Tells login.sh that somebody left, and that the console did not fail.
[ -z "${PTTY_FROM_LOGIN:-}" ] || exit 10
