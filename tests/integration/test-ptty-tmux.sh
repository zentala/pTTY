#!/bin/bash
# Runs src/ptty against a real tmux server on a private socket and HOME.
# Never touches the server or the files of the user who runs it.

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

# --- no server, asleep -----------------------------------------------------

assert_eq "no server: exit code" 1 "$(code ptty read 5)"
assert_eq "no server: message" yes "$(grep -q 'tmux is not running' "$ERR" && echo yes)"
ptty send 1 'echo woke'
assert_eq "send starts the server and the console" 0 "$(code ptty wait 1 --for idle --timeout 20)"
has "text reaches a console that was asleep" woke "$(ptty read 1)"
assert_eq "asleep: read" 3 "$(code ptty read 5)"
assert_eq "asleep: wait" 3 "$(code ptty wait 5)"

# --- read ------------------------------------------------------------------

run_in 5 'seq 1 30'
assert_eq "last lines" $'29\n30\n$' "$(ptty read 5 --lines 3)"
run_in 5 'clear; printf "%0200d\n" 7'
has "a wrapped line comes back whole" "$(printf '%0200d' 7)" "$(ptty read 5)"

run_in 5 'seq 101 180'
first=$(ptty read 5 --new)
assert_eq "the first --new read is the last 50 lines" 50 "$(wc -l <<< "$first")"
assert_eq "a second --new read is empty" "" "$(ptty read 5 --new)"
run_in 5 'echo fresh'
assert_eq "--new prints only what is new" $'$ echo fresh\nfresh' "$(ptty read 5 --new)"
ptty read 5 --new --as other > /dev/null
run_in 5 'echo shared'
has "reader one sees the line" shared "$(ptty read 5 --new)"
has "reader two still sees it" shared "$(ptty read 5 --new --as other)"

run_in 5 'seq 1001 1090'
trimmed=$(ptty read 5 --new)
assert_eq "--new after the history was trimmed" "$(printf '$ seq 1001 1090\n'; seq 1001 1090)" "$trimmed"
run_in 5 'clear; echo after-clear'
assert_eq "--new after clear" yes "$([[ "$(ptty read 5 --new)" == *after-clear* ]] && echo yes)"
assert_eq "state directory and file are private" "700 600" \
    "$(stat -c %a "$STATE" "$STATE/default/console-5" | paste -sd' ')"
assert_eq "no temporary files stay behind" 0 "$(find "$STATE" -name '.new*' | wc -l)"

ptty reset 5 --yes
ptty send 5 'echo after-reset'; ptty wait 5 --for idle > /dev/null
assert_eq "--new after reset starts over" $'$ echo after-reset\nafter-reset\n$' "$(ptty read 5 --new)"

# --- send ------------------------------------------------------------------

mkdir "$WORK/out"
run_in 6 "cat > '$WORK/out/typed'" --no-enter
tmux send-keys -t =console-6: Enter
nasty='-n "double" '"'single'"' $HOME `id` \ * ; żółć ; tail;'
sleep 0.5
ptty send 6 "$nasty"
ptty send 6 -- --no-enter
ptty send 6 'ends with \;'
tmux send-keys -t =console-6: C-d
ptty wait 6 --for idle > /dev/null
assert_eq "text arrives literally" "$nasty"$'\n--no-enter\nends with \\;' "$(cat "$WORK/out/typed")"

# A program that asks for bracketed paste, and says exactly what it got.
cat > "$WORK/paste.py" <<'PY'
import os, sys, termios, tty
old = termios.tcgetattr(0); tty.setraw(0)
os.write(1, b"\033[?2004hready\r\n")
data = b""
while not data.endswith(b"~\r"): data += os.read(0, 1000)
termios.tcsetattr(0, termios.TCSADRAIN, old)
open(sys.argv[1], "wb").write(data)
PY
if command -v python3 > /dev/null; then
    ptty send 7 "python3 $WORK/paste.py $WORK/out/pasted"
    for _ in {1..50}; do [[ "$(ptty read 7)" == *ready* ]] && break; sleep 0.1; done
    printf 'first;\n  $HOME "second"\nthird\n' | ptty send 7 -
    ptty wait 7 --for idle --timeout 10 > /dev/null
    assert_eq "stdin arrives as one bracketed paste, then Enter" \
        '\033[200~first;\r  $HOME "second"\rthird\033[201~\r' \
        "$(sed 's/\x1b/\\033/g; s/\r/\\r/g' "$WORK/out/pasted")"
fi

run_in 6 'seq 1 60'
tmux copy-mode -t =console-6:
run_in 6 'echo typed-while-scrolled'
has "someone scrolling back does not swallow the text" typed-while-scrolled "$(ptty read 6)"

# --- wait ------------------------------------------------------------------

ptty send 2 'sleep 2; echo done-sleeping'
assert_eq "wait: idle" idle "$(ptty wait 2 --timeout 20)"
has "idle came after the command ended" done-sleeping "$(ptty read 2)"
printf 'sleep 2\necho script-ended\n' > "$WORK/job.sh"
ptty send 2 "bash $WORK/job.sh"
ptty wait 2 > /dev/null
has "a running bash script is not an idle shell" script-ended "$(ptty read 2)"
ptty send 2 'bash'
assert_eq "a shell inside the shell is idle" idle "$(ptty wait 2 --timeout 10)"

ptty send 3 "printf '\\a'; sleep 30"
sleep 1
assert_eq "list shows the bell" 1 "$(ptty list --json | grep -c '"session":"console-3","state":"needs-you"')"
assert_eq "wait: a bell before the call but after the send" bell "$(ptty wait 3 --timeout 10)"
tmux send-keys -t =console-3: C-c
ptty send 3 "sleep 2; printf '\\a'; sleep 30"
assert_eq "send answers the old bell" 1 "$(ptty list --json | grep -c '"session":"console-3","state":"running"')"
assert_eq "wait: bell" bell "$(ptty wait 3 --for bell --timeout 10)"

# With someone attached tmux does not mark the bell; ptty must still see it.
if command -v script > /dev/null; then
    ptty send 4 'true'
    script -qec 'TERM=xterm tmux -u attach -t =console-4' /dev/null < <(sleep 25) > /dev/null 2>&1 &
    sleep 1
    assert_eq "a client is attached" 1 "$(tmux display-message -p -t =console-4: '#{session_attached}')"
    ptty send 4 "printf '\\a'; sleep 30"
    sleep 1
    assert_eq "wait: bell in an attached console" bell "$(ptty wait 4 --timeout 10)"
    assert_eq "the same bell is not reported twice" 124 "$(code ptty wait 4 --for bell --timeout 1)"
fi

ptty send 8 'for i in 1 2 3; do echo tick; sleep 1; done; sleep 30'
started=$SECONDS
assert_eq "wait: quiet" quiet "$(ptty wait 8 --for quiet --seconds 2 --timeout 20)"
assert_eq "quiet waited for the output to stop" yes "$([ $((SECONDS - started)) -ge 4 ] && echo yes)"
ptty send 9 'echo READY-0; sleep 2; echo READY-$((40 + 2)); sleep 30'
assert_eq "wait: text" text "$(ptty wait 9 --for text --match '^READY-[0-9]{2}$' --timeout 10)"
assert_eq "wait: text printed before the call does not count" 124 \
    "$(code ptty wait 9 --for text --match '^READY-42$' --timeout 1)"
assert_eq "wait: timeout" 124 "$(code ptty wait 9 --timeout 1)"
assert_eq "timeout says what to do" yes "$(grep -q 'ptty read 9' "$ERR" && echo yes)"

# --- list, other sessions, reset, open -------------------------------------

mkdir -p "$HOME/my dir"
tmux new-session -d -s 'my work' -c "$HOME/my dir"
tmux select-pane -t '=my work:' -T 'Zażółć "x" | y'
assert_eq "list --json: another session with UTF-8 in the title; | becomes a space" 1 "$(env -u LC_ALL -u LANG -u LC_CTYPE \
    bash "$ROOT_DIR/src/ptty" list --json | grep -cF '"number":null,"session":"my work","state":"idle","command":"bash","title":"Zażółć \"x\"   y","path":"'"$HOME"'/my dir"')"
run_in 'my work' 'echo in-work'
has "a session with a space in its name" in-work "$(ptty read 'my work' --new)"

before=$(tmux display-message -p -t =console-9: '#{pane_pid}')
assert_eq "reset without --yes refuses" 2 "$(code ptty reset 9)"
assert_eq "and keeps the program" "$before" "$(tmux display-message -p -t =console-9: '#{pane_pid}')"
assert_eq "reset --yes" 0 "$(code ptty reset 9 --yes)"
assert_eq "the console has a clean shell" idle "$(ptty wait 9 --timeout 10)"
assert_eq "open without a terminal" 1 "$(code ptty open 9 < /dev/null)"

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed ($(tmux -V))"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed ($(tmux -V))"
