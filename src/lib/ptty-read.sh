#!/bin/bash
# ptty-read.sh - `ptty read`: the last lines of a console, or only the new ones.

READ_LINES=50

# Prints what appeared since this reader's last call. The previous capture is
# kept per reader and session; its first line is the pid of the pane, because
# after a reset the old text says nothing about the new shell.
read_new() { # <reader>
    local dir file pid text
    dir="${XDG_STATE_HOME:-$HOME/.local/state}/ptty/$1"
    file="${SESSION//%/%25}"
    file="$dir/${file//\//%2F}"
    pid=$(tmux display-message -p -t "=$SESSION:" '#{pane_pid}')
    umask 077 # terminal content is private
    mkdir -p "$dir" && NEW_CAPTURE=$(mktemp "$dir/.new.XXXXXX") ||
        die 1 "cannot write to $dir."
    trap 'rm -f "$NEW_CAPTURE"' EXIT
    { echo "$pid" && capture_text; } > "$NEW_CAPTURE" || die 1 "cannot write to $dir."

    if [ -f "$file" ] && [ "$(head -n 1 "$file")" = "$pid" ]; then
        text=$(added_lines "$file" "$NEW_CAPTURE") ||
            die 1 "cannot compare with your last read: diff failed. Use --lines instead."
    else
        text=$(tail -n +2 "$NEW_CAPTURE" | tail -n "$READ_LINES")
    fi
    # Remember the capture only after the lines went out.
    { [ -z "$text" ] || printf '%s\n' "$text"; } && mv -f "$NEW_CAPTURE" "$file"
}

cmd_read() {
    local target="" lines="" new=0 reader="" text
    while [ $# -gt 0 ]; do
        case "$1" in
            --lines) lines="${2:-}"; require_number --lines "$lines"; shift ;;
            --new)   new=1 ;;
            --as)    reader="${2:-}"; shift
                     [[ "$reader" =~ ^[A-Za-z0-9_-]+$ ]] ||
                         usage_error "--as needs a name made of letters, digits, _ and -." ;;
            -*)      usage_error "unknown option '$1'." ;;
            *)       [ -z "$target" ] || usage_error "read takes one console."
                     target="$1" ;;
        esac
        shift
    done
    [ "$new" -eq 1 ] || [ -z "$reader" ] || usage_error "--as works only with --new."
    [ "$new" -eq 0 ] || [ -z "$lines" ] || usage_error "use --new or --lines, not both."
    resolve_session "$target"
    require_awake

    if [ "$new" -eq 1 ]; then
        read_new "${reader:-default}"
        return
    fi
    text=$(capture_text)
    [ -z "$text" ] || tail -n "${lines:-$READ_LINES}" <<< "$text"
}
