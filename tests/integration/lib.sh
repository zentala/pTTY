#!/bin/bash
# Setup for the ptty tests: a real tmux server on a private socket and HOME.
# Never touches the server or the files of the user who runs it. Sourced.

set -u

if ! command -v tmux >/dev/null; then
    echo "SKIP: tmux is not installed; the ptty integration tests did not run"
    exit 0
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK=$(mktemp -d)
export HOME="$WORK/home" TMUX_TMPDIR="$WORK/socket" SHELL=/bin/bash
unset TMUX TMUX_PANE XDG_STATE_HOME
mkdir -p "$HOME" "$TMUX_TMPDIR"
cleanup() { tmux kill-server 2>/dev/null; rm -rf "$WORK"; }
trap cleanup EXIT

# No history file: a shell that ends would write it while the cleanup deletes.
echo "PS1='\$ '; unset HISTFILE" > "$HOME/.bash_profile"
printf 'set -g base-index 1\nset -g history-limit 100\nset -g mouse on\n' > "$HOME/.tmux.conf"
STATE="$HOME/.local/state/ptty"
ERR="$WORK/err"
cd "$HOME" || exit 1 # new consoles start here

FAILURES=0
CHECKS=0

assert_eq() {
    CHECKS=$((CHECKS + 1))
    [ "$2" = "$3" ] && return
    printf 'FAIL: %s\n--- expected\n%s\n--- got\n%s\n' "$1" "$2" "$3"
    FAILURES=$((FAILURES + 1))
}

has() { # <description> <text that must be a full line> <output>
    assert_eq "$1" yes "$(grep -qxF -- "$2" <<< "$3" && echo yes || echo "no: $3")"
}

ptty() { bash "$ROOT_DIR/src/ptty" "$@" 2> "$ERR"; }
code() { "$@" > /dev/null; echo $?; }
# Sends a command and waits until its shell is back.
run_in() { ptty send "$@" && ptty wait "$1" --for idle --timeout 20 > /dev/null; }

# Ends a test file: prints the result and sets the exit code.
finish() {
    if [ "$FAILURES" -gt 0 ]; then
        echo "FAIL: $FAILURES/$CHECKS checks failed ($(tmux -V))"
        exit 1
    fi
    echo "PASS: $CHECKS/$CHECKS checks passed ($(tmux -V))"
}
