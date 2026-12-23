#!/bin/bash
# ptty-send.sh - `ptty send`: type into a console.

# Longer text is pasted: tmux limits the size of one command.
TYPE_LIMIT=2000
# AI CLIs take an Enter that arrives together with the text for a line break
# inside a paste.
ENTER_DELAY=0.3

wake_if_asleep() {
    tmux has-session -t "=$SESSION" 2>/dev/null && return
    wake_session "$SESSION" || die 1 "tmux could not start $SESSION. Check the setup with: ptty doctor"
    wait_for_prompt
}

type_text() { # <text>
    local text="$1"
    [ -n "$text" ] || return 0
    # tmux takes a ; at the end of an argument for the end of the command.
    [[ "$text" == *";" ]] && text="${text%;}\\;"
    tmux send-keys -t "=$SESSION:" -l -- "$text"
}

paste_text() { # <text>
    local buffer="ptty-$$" text="$1" end=$'\e[201~'
    # This code ends a paste; what follows it would run without an Enter.
    while [[ "$text" == *"$end"* ]]; do text="${text//"$end"/}"; done
    printf '%s' "$text" | tmux load-buffer -b "$buffer" - &&
        tmux paste-buffer -p -d -b "$buffer" -t "=$SESSION:"
}

cmd_send() {
    local enter=1 literal=0 paste=0 text
    resolve_session "${1:-}"
    shift
    if [ "${1:-}" = "--no-enter" ]; then enter=0; shift; fi
    if [ "${1:-}" = "--" ]; then
        literal=1; shift
    elif [ $# -gt 1 ] && [ "${!#}" = "--no-enter" ]; then
        enter=0; set -- "${@:1:$#-1}"
    fi
    [ $# -gt 0 ] || usage_error "send what? Give a text, or - to read stdin."

    text="$*"
    if [ "$text" = "-" ] && [ "$literal" -eq 0 ]; then
        text=$(cat); paste=1
        [ -n "$text" ] || usage_error "nothing came in on stdin."
    elif [[ "$text" == *$'\n'* ]] || [ "${#text}" -gt "$TYPE_LIMIT" ]; then
        paste=1
    fi

    wake_if_asleep
    # Someone who scrolls back has the pane in copy mode, which eats keys.
    tmux copy-mode -q -t "=$SESSION:"
    mark_bells_answered
    if [ "$paste" -eq 1 ]; then paste_text "$text"; else type_text "$text"; fi ||
        die 1 "tmux could not type into $SESSION."
    [ "$enter" -eq 1 ] || return 0
    [ -z "$text" ] || sleep "$ENTER_DELAY"
    tmux send-keys -t "=$SESSION:" Enter || die 1 "tmux could not type into $SESSION."
}
