#!/bin/bash
# ptty list, read, send, reset and open against a real tmux server.

# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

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

printf 'echo a\033[201~\ntouch escaped\necho b' | ptty send 6 - --no-enter
sleep 0.5
assert_eq "a paste cannot end itself and run the rest" no "$([ -e "$HOME/escaped" ] && echo yes || echo no)"
tmux send-keys -t =console-6: C-c
ptty wait 6 --for idle > /dev/null
long=$(printf 'x%.0s' {1..3000})
run_in 6 "echo $long"
has "a text over the limit of one tmux command" "$long" "$(ptty read 6)"
run_in 6 'seq 1 60'
tmux copy-mode -t =console-6:
run_in 6 'echo typed-while-scrolled'
has "someone scrolling back does not swallow the text" typed-while-scrolled "$(ptty read 6)"

# --- list, other sessions, reset, open -------------------------------------

mkdir -p "$HOME/my dir"
tmux new-session -d -s 'my work' -c "$HOME/my dir"
tmux select-pane -t '=my work:' -T 'Zażółć "x" | y'
assert_eq "list --json: another session with UTF-8 in the title; | becomes a space" 1 "$(env -u LC_ALL -u LANG -u LC_CTYPE \
    bash "$ROOT_DIR/src/ptty" list --json | grep -cF '"number":null,"session":"my work","state":"idle","command":"bash","title":"Zażółć \"x\"   y","path":"'"$HOME"'/my dir"')"
run_in 'my work' 'echo in-work'
has "a session with a space in its name" in-work "$(ptty read 'my work' --new)"

tmux new-session -d -s 'a/b'; tmux new-session -d -s '$1'; tmux new-session -d -s console-11
run_in 'a/b' 'echo in-slash'
has "a session with a slash in its name" in-slash "$(ptty read 'a/b' --new)"
assert_eq "\$1 is a name, not the session with id 1" 2 "$(code ptty read '$1')"
assert_eq "a session named console-11 is listed, without a number" 1 \
    "$(ptty list --json | grep -c '"number":null,"session":"console-11"')"

mkdir "$WORK/nodiff"; printf '#!/bin/sh\nexit 127\n' > "$WORK/nodiff/diff"; chmod +x "$WORK/nodiff/diff"
ptty read 6 --new > /dev/null
run_in 6 'echo unread'
assert_eq "--new without diff says so" 1 "$(PATH="$WORK/nodiff:$PATH" code ptty read 6 --new)"
has "and keeps the place" unread "$(ptty read 6 --new)"

run_in 9 "printf '\\a'"
tmux new-window -d -t =console-9:
before=$(tmux display-message -p -t =console-9: '#{pane_pid}')
assert_eq "reset without --yes refuses" 2 "$(code ptty reset 9)"
assert_eq "and keeps the program" "$before" "$(tmux display-message -p -t =console-9: '#{pane_pid}')"
assert_eq "reset --yes" 0 "$(code ptty reset 9 --yes)"
assert_eq "reset clears the bell and closes extra windows" "|1" \
    "$(tmux display-message -p -t =console-9: '#{session_alerts}|#{session_windows}')"
assert_eq "the console has a clean shell" idle "$(ptty wait 9 --timeout 10)"
assert_eq "open without a terminal" 1 "$(code ptty open 9 < /dev/null)"

finish
