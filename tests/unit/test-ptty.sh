#!/bin/bash
# Unit tests for src/ptty - pure bash asserts, no framework, no tmux server:
# a stub named tmux comes first in PATH and logs how it was called.

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PTTY="$ROOT_DIR/src/ptty"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export TMUX_LOG="$WORK/tmux.log" TMUX_ROWS="$WORK/rows" LC_ALL=C.UTF-8
export HOME="$WORK/home" XDG_STATE_HOME="$WORK/state"
unset TMUX
mkdir -p "$WORK/bin" "$HOME"

# Sessions that exist: console-1, console-5, work. NO_SERVER=1: no tmux server.
cat > "$WORK/bin/tmux" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >> "$TMUX_LOG"
[ -z "${NO_SERVER:-}" ] || exit 1
case "$1" in
    has-session)  case "$3" in "=console-1"|"=console-5"|"=work") exit 0 ;; *) exit 1 ;; esac ;;
    list-sessions) printf 'console-1\nconsole-5\nwork\n' ;;
    list-panes)   cat "$TMUX_ROWS" ;;
    capture-pane) printf 'one\ntwo\nthree   \n\n\n' ;;
    display-message) echo 4242 ;;
esac
STUB
chmod +x "$WORK/bin/tmux"
export PATH="$WORK/bin:$PATH"

FAILURES=0
CHECKS=0

assert_eq() {
    CHECKS=$((CHECKS + 1))
    [ "$2" = "$3" ] && return
    echo "FAIL: $1 - expected '$2', got '$3'"
    FAILURES=$((FAILURES + 1))
}

# Runs ptty; sets OUT, ERR and CODE.
run() {
    : > "$TMUX_LOG"
    OUT=$(bash "$PTTY" "$@" 2> "$WORK/err" < /dev/null)
    CODE=$?
    ERR=$(cat "$WORK/err")
}

# rejects <description> <exit code> <text in the message> <arguments>...
rejects() {
    local desc="$1" code="$2" text="$3" found=no
    shift 3
    run "$@"
    [[ "$ERR" == *"$text"* ]] && found=yes
    assert_eq "$desc: exit code" "$code" "$CODE"
    assert_eq "$desc: stderr says '$text'" yes "$found"
    assert_eq "$desc: stdout stays empty" "" "$OUT"
}

# --- names of consoles -----------------------------------------------------

for name in 5 f5 F5 console-5; do
    run read "$name"
    assert_eq "'$name' is console-5" 1 "$(grep -c '^capture-pane .* =console-5:$' "$TMUX_LOG")"
done
run read work
assert_eq "another session by its name" 1 "$(grep -c 'capture-pane .* =work:$' "$TMUX_LOG")"
for name in 0 11 f11 05 nope console-1:2 console-1.1 '$1'; do
    rejects "no such console '$name'" 2 "ptty list" read "$name"
done

# --- wrong usage -----------------------------------------------------------

rejects "unknown command" 2 "ptty help" frobnicate
rejects "read without a console" 2 "1 to 10" read
rejects "read two consoles" 2 "one console" read 1 5
rejects "unknown option" 2 "unknown option '--tail'" read 5 --tail
for value in 0 -3 ten 08 ""; do
    rejects "--lines '$value'" 2 "whole number" read 5 --lines "$value"
done
rejects "--lines without a value" 2 "whole number" read 5 --lines
rejects "--as with a path" 2 "--as needs" read 5 --new --as ../x
rejects "--as without --new" 2 "only with --new" read 5 --as bot
rejects "--new with --lines" 2 "not both" read 5 --new --lines 3
rejects "list with an argument" 2 "--json" list 5
rejects "send without a text" 2 "send what" send 5
rejects "send only --no-enter" 2 "send what" send 5 --no-enter
rejects "send - with empty stdin" 2 "stdin" send 5 -
rejects "wait for something unknown" 2 "idle, bell, quiet or text" wait 5 --for lunch
rejects "wait for text without a pattern" 2 "--match REGEX" wait 5 --for text
rejects "wait with a broken pattern" 2 "not a valid" wait 5 --for text --match '('
rejects "--match without --for text" 2 "only with --for text" wait 5 --match x
rejects "--seconds without --for quiet" 2 "only with --for quiet" wait 5 --seconds 3
rejects "--timeout 0" 2 "whole number" wait 5 --timeout 0
rejects "reset without --yes" 2 "ptty reset 5 --yes" reset 5
assert_eq "reset without --yes touches nothing" 0 "$(grep -c respawn "$TMUX_LOG")"
rejects "a setting that does not exist" 2 "login, icons, awake and updates" set colour on
for name in login icons awake updates; do
    rejects "$name without a value" 2 "$name needs a value" set "$name"
    rejects "$name with an empty value" 2 "$name needs a value" set "$name" ""
    rejects "$name with a wrong value" 2 "$name must be" set "$name" yes
    rejects "$name with two values" 2 "$name must be" set "$name" on off
done
rejects "awake 11" 2 "a number from 1 to 10, not '11'" set awake 11
SHELL=/usr/bin/fish rejects "login with fish" 1 "ssh -t HOST bin/ptty" set login on
assert_eq "a refused setting writes nothing" no "$([ -e "$HOME/.config" ] && echo yes || echo no)"
rejects "uninstall without --yes" 2 "ptty uninstall --yes" uninstall
rejects "uninstall with another argument" 2 "Nothing is removed" uninstall --help
rejects "update with something else" 2 "only --check" update now
rejects "open without a terminal" 1 "ssh -t HOST ptty open 5" open 5
rejects "asleep: read" 3 "ptty send 3" read 3
rejects "asleep: wait" 3 "ptty send 3" wait 3
export NO_SERVER=1
rejects "no server: read" 1 "setup-console-sessions" read 5
rejects "no server: list" 1 "setup-console-sessions" list
rejects "no server: wait" 1 "setup-console-sessions" wait 5
unset NO_SERVER

# --- output ----------------------------------------------------------------

run
assert_eq "without a terminal ptty prints the help" "ptty - see and drive consoles 1-10, here or over ssh" "$(head -1 <<< "$OUT")"
run help
assert_eq "help fits one 80x24 screen" yes "$([ "$(wc -l <<< "$OUT")" -le 23 ] && [ "$(wc -L <<< "$OUT")" -le 80 ] && echo yes)"
run version
assert_eq "version matches install.sh" "pTTY v$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' "$ROOT_DIR/install.sh")" "$OUT"
run read 5 --lines 2
assert_eq "last lines without trailing blanks" $'two\nthree' "$OUT"

run send 5 'echo a;'
assert_eq "a ; at the end is escaped for tmux" 1 "$(grep -cF 'send-keys -t =console-5: -l -- echo a\;' "$TMUX_LOG")"
assert_eq "send presses Enter" 1 "$(grep -c 'send-keys -t =console-5: Enter' "$TMUX_LOG")"
run send 5 --no-enter hello
assert_eq "--no-enter before the text" 0 "$(grep -c Enter "$TMUX_LOG")"
run send 5 hello --no-enter
assert_eq "--no-enter after the text" "0 1" "$(grep -c Enter "$TMUX_LOG") $(grep -c -- '-- hello$' "$TMUX_LOG")"
run send 5 -- --no-enter
assert_eq "after -- everything is text" "1 1" "$(grep -c Enter "$TMUX_LOG") $(grep -c -- '-- --no-enter$' "$TMUX_LOG")"

# --- JSON ------------------------------------------------------------------

NOW=$(date +%s)
cat > "$TMUX_ROWS" <<ROWS
1!|$((NOW - 100))|claude|$HOME/app|say "hi" \\o/ żółć ✳	tab|console-1.
|$NOW|bash|$HOME|$(hostname)|console-2.
|$NOW|vim|/srv/w|x$(printf '\001')y|work.
ROWS
run list --json
assert_eq "quotes, backslash, UTF-8 and tab in a title" 1 "$(grep -cF \
    '"command":"claude","title":"say \"hi\" \\o/ żółć ✳\ttab","path":"'"$HOME"'/app","idle_seconds":10' <<< "$OUT")"
assert_eq "a bell is needs-you" 1 "$(grep -c '"number":1,"session":"console-1","state":"needs-you"' <<< "$OUT")"
assert_eq "the host name is not a title" 1 "$(grep -c '"number":2,.*"state":"idle","command":"bash","title":""' <<< "$OUT")"
assert_eq "a sleeping console" 1 "$(grep -cF \
    '{"number":3,"session":"console-3","state":"asleep","command":"","title":"","path":"","idle_seconds":null}' <<< "$OUT")"
assert_eq "another session has no number; control characters are escaped" 1 "$(grep -c \
    '{"number":null,"session":"work","state":"running","command":"vim","title":"x\\u0001y","path":"/srv/w"' <<< "$OUT")"
if command -v python3 >/dev/null; then
    assert_eq "a JSON parser accepts the list" "11 say \"hi\" \\o/ żółć ✳"$'\t'"tab" "$(PYTHONUTF8=1 python3 -c \
        'import json,sys; d=json.load(sys.stdin); print(len(d), d[0]["title"])' <<< "$OUT")"
fi
run list
assert_eq "the table has a header and a row per console" 12 "$(wc -l <<< "$OUT")"

# --- summary ---------------------------------------------------------------

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed"
