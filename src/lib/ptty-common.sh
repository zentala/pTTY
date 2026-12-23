#!/bin/bash
# ptty-common.sh - errors, console names and argument checks shared by the
# ptty commands. Sourced by ptty after session-list.sh.

# die <exit code> <line>...
die() {
    local code="$1"
    shift
    printf 'ptty: %s\n' "$@" >&2
    exit "$code"
}

usage_error() {
    die 2 "$1" "Usage and examples: ptty help"
}

require_number() { # <option> <value>
    [[ "$2" =~ ^[1-9][0-9]{0,8}$ ]] || usage_error "$1 needs a whole number above 0."
}

require_server() {
    tmux list-sessions >/dev/null 2>&1 ||
        die 1 "tmux is not running. Start all consoles with: setup-console-sessions"
}

# Sets SESSION from what the user typed: 5, f5, F5, console-5 or the name of
# another session that exists.
resolve_session() {
    [ -n "$1" ] || usage_error "which console? Give a number from 1 to 10."
    if [[ "$1" =~ ^([fF]|console-)?([1-9]|10)$ ]]; then
        SESSION="console-${BASH_REMATCH[2]}"
        return
    fi
    [[ "$1" != -* ]] || usage_error "unknown option '$1'."
    require_server
    # tmux reads : and . as window and pane; session names never contain them.
    [[ "$1" != *[:.]* ]] && tmux has-session -t "=$1" 2>/dev/null ||
        die 2 "no console or session '$1'. Consoles are 1-10; see them all with: ptty list"
    SESSION="$1"
}

# The shortest name the user can type for SESSION.
short_name() {
    if [[ "$SESSION" =~ ^console-([0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"
    else printf '%q\n' "$SESSION"; fi
}

require_awake() {
    require_server
    tmux has-session -t "=$SESSION" 2>/dev/null ||
        die 3 "$SESSION is asleep. Start it with: ptty send $(short_name) COMMAND"
}

# History plus screen as plain text. Wrapped lines are joined again, so a
# change of the window width does not change the text.
capture_text() {
    local text
    text=$(tmux capture-pane -p -J -S - -t "=$SESSION:" | sed 's/[[:space:]]*$//')
    # $() dropped the empty lines below the last output.
    printf '%s\n' "$text"
}

# Lines that are in the second file and not in the first.
added_lines() {
    # -U0: the one format that GNU, BSD and busybox diff all have.
    diff -a -U0 "$1" "$2" | sed -n '1,2d; s/^+//p'
}
