#!/bin/bash
# Unit tests for src/lib/session-list.sh - pure bash asserts, no framework.
# Must run WITHOUT a real tmux server: tmux is stubbed as a shell function.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

# shellcheck source=../../src/lib/session-list.sh
source "$ROOT_DIR/src/lib/session-list.sh"

FAILURES=0
CHECKS=0

assert_eq() {
    local desc="$1" expected="$2" actual="$3"
    CHECKS=$((CHECKS + 1))
    if [ "$expected" != "$actual" ]; then
        echo "FAIL: $desc - expected '$expected', got '$actual'"
        FAILURES=$((FAILURES + 1))
    fi
}

plain() { sed $'s/\033\\[[0-9;]*m//g'; }
row() { grep "^$1"$'\t' <<< "$rows"; }

# --- small helpers ---------------------------------------------------------

assert_eq "age under a minute" "now" "$(format_age 59)"
assert_eq "age in minutes" "2m" "$(format_age 125)"
assert_eq "age in hours" "2h" "$(format_age 7300)"
assert_eq "age in days" "3d" "$(format_age 260000)"

for shell in bash -bash zsh fish ""; do
    is_shell "$shell"; assert_eq "'$shell' is idle" 0 $?
done
is_shell claude; assert_eq "claude is a running program" 1 $?

assert_eq "session comes from its own field, not the visible text" "console-3" \
    "$(parse_session_from_line $'console-3\tF3  ● claude  now  console-9 task')"

# --- rows ------------------------------------------------------------------

NOW=$(date +%s)
PWNED=$(mktemp -u)
# tmux lists sessions in alphabetical order; console-4 and 6..9 do not exist.
tmux() {
    [ "$1" = "list-panes" ] || return 1
    cat <<EOF
|$NOW|bash|$HOME/app|server|console-1.
|$((NOW - 7300))|top|$HOME|$(hostname)|console-10.
1!|$((NOW - 120))|claude|$HOME/app|Fix the login test|console-2.
|\$(touch "$PWNED")|codex|${HOME}x|Write docs|console-3.
|$NOW|zsh|||console-5.
|$NOW|bash|/|x|dev|console-7.
|$NOW|bash|$HOME|x|help.
|$NOW|bash|/|x|main|.
|$NOW|vim|$HOME/w|x|work.
EOF
}

CURRENT_SESSION="console-1"
rows=$(build_session_list | plain)

assert_eq "consoles in F-key order, all ten, then other sessions; no help session" \
    "console-1 console-2 console-3 console-4 console-5 console-6 console-7 console-8 console-9 console-10 dev|console-7 main| work" \
    "$(cut -f1 <<< "$rows" | paste -sd' ')"
assert_eq "idle shell" $'console-1\tF1  ○ idle       now  ~/app' "$(row console-1)"
assert_eq "bell means needs you, title shows the task" \
    $'console-2\tF2  ! needs you   2m  Fix the login test' "$(row console-2)"
assert_eq "a time that is not a number counts as now" \
    $'console-3\tF3  ● codex      now  Write docs' "$(row console-3)"
[ ! -e "$PWNED" ]; assert_eq "a field is never run as a command" 0 $?
assert_eq "a | in a session name stays in the name" \
    $'dev|console-7\t    ○ idle       now  dev|console-7  /' "$(row 'dev|console-7')"
assert_eq "a | at the end of a session name stays" \
    $'main|\t    ○ idle       now  main|  /' "$(row 'main|')"
assert_eq "missing console is asleep" $'console-4\tF4  · asleep' "$(row console-4)"
assert_eq "the default title (host name) is not a task" \
    $'console-10\tF10 ● top         2h  ~' "$(row console-10)"

# No server at all: ten sleeping consoles, not an empty list.
tmux() { return 1; }
rows=$(build_session_list | plain)
assert_eq "no tmux server lists ten sleeping consoles" 10 "$(grep -c 'asleep$' <<< "$rows")"

# --- summary ---------------------------------------------------------------

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi

echo "PASS: $CHECKS/$CHECKS checks passed"
