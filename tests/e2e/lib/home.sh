#!/bin/bash
# home.sh - for the scenarios that install and uninstall. Sourced by them.

INNER=default   # the socket install.sh uses, in the private TMUX_TMPDIR of this case
DIR="$HOME/.tmux-persistent-console"

UNINSTALL=uninstall-console   # or "ptty uninstall --yes"

uninstall() {
    # shellcheck disable=SC2086
    "$HOME"/bin/$UNINSTALL > "$WORK/uninstall.log" 2>&1 && return
    cat "$WORK/uninstall.log"; fail "the uninstaller failed"
}
says() { grep -qF -- "$1" "$WORK/uninstall.log" || { cat "$WORK/uninstall.log"; fail "it does not say: $1"; }; }

# Every path with its mode, its target when it is a link, and its content.
snapshot() {
    (cd "$HOME" && find . -printf '%p %M %l\n' | sort && find . -type f -exec sha256sum {} + | sort -k2)
}
same_as_before() {
    diff "$WORK/before" <(snapshot) > "$WORK/diff" || { cat "$WORK/uninstall.log" "$WORK/diff"; fail "the home directory is not as it was, see above"; }
}
consoles() { inner list-sessions -F '#{session_name}' 2>/dev/null | grep -c '^console-'; }

# Backups and copies have the second in their name.
wait_a_second() {
    local first; first=$(date +%s)
    expect "the clock moves on" eval '[ "$(date +%s)" -gt '"$first"' ]'
}
