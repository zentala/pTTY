#!/bin/bash
# Unit tests for the unguarded path of src/safe-exit.sh: outside the shell that
# owns a console, exit behaves like the real one. And for the note of src/leave.sh.
# Needs no tmux server.

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FAILURES=0
CHECKS=0

# check <expected status> <commands> <shell>
check() {
    local expected="$1" typed="$2" shell="$3" actual
    env -u TMUX "$shell" -c "source '$ROOT_DIR/src/safe-exit.sh'; $typed; builtin exit 99" < /dev/null
    actual=$?
    CHECKS=$((CHECKS + 1))
    if [ "$expected" != "$actual" ]; then
        echo "FAIL: $shell: '$typed' ended with $actual, expected $expected"
        FAILURES=$((FAILURES + 1))
    fi
}

for shell in bash zsh; do
    command -v "$shell" > /dev/null || { echo "skipped: no $shell"; continue; }
    check 7 "safe_exit 7" "$shell"
    check 0 "true; safe_exit" "$shell"
    check 7 "set -u; safe_exit 7" "$shell"
    check 42 "(builtin exit 42); safe_exit" "$shell"
done

# check_note <description> <expected status> <expected note> <PTTY_FROM_LOGIN>
check_note() {
    local note status
    note=$(PTTY_FROM_LOGIN="$4" bash "$ROOT_DIR/src/leave.sh" 10)
    status=$?
    CHECKS=$((CHECKS + 1))
    # 42 columns is what the website keeps free for it.
    if [ "$status $note" != "$2 $3" ] || [ "$(wc -L <<< "$note")" -gt 42 ]; then
        printf 'FAIL: the note %s ended with %s:\n%s\n' "$1" "$status" "$note"
        FAILURES=$((FAILURES + 1))
    fi
}
check_note "on the server" 0 "Console 10 keeps running on this server.
Come back: ptty 10
Empty it:  ptty reset 10" ""
check_note "when the connection ends" 10 "Console 10 keeps running on this server.
Come back: the same ssh command
Empty it:  come back, then Ctrl+B and R" 1

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed"
