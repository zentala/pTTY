#!/bin/bash
# session-list.sh - what every console is doing, and the rows of the manager (F11).
# Sourced by mission-control.sh and ptty. Needs only tmux, so unit tests can stub it.
#
# Row format, tab separated:  session <TAB> visible text
# The session name travels in its own field and is never parsed back out of the
# text the user sees.

C_CYAN=$'\033[1;38;5;39m'; C_AMBER=$'\033[1;38;5;214m'; C_GREEN=$'\033[38;5;78m'
C_DIM=$'\033[38;5;246m'; C_FAINT=$'\033[38;5;242m'; C_OFF=$'\033[0m'

# True when the command is an interactive shell, i.e. the console is idle.
is_shell() {
    case "${1#-}" in bash|zsh|sh|fish|dash|ksh|ash|"") return 0 ;; *) return 1 ;; esac
}

# One word for what a console is doing: needs-you, running, idle or asleep.
# Arguments: the command and the alerts, both as list_raw prints them.
console_state() {
    case "$2" in *!*) echo "needs-you"; return ;; esac
    if [ "$1" = "asleep" ]; then echo "asleep"
    elif is_shell "$1"; then echo "idle"
    else echo "running"; fi
}

# Starts a console that does not exist yet. The second look is for a terminal that
# started the same console in between.
wake_session() {
    tmux has-session -t "=$1" 2>/dev/null || tmux new-session -d -s "$1" -n main \
        || tmux has-session -t "=$1" 2>/dev/null
}

# The console somebody looked at last, or console-1.
last_console() {
    local last
    last=$(tmux list-sessions -F '#{session_last_attached} #{session_name}' 2>/dev/null |
        grep -E '^[1-9][0-9]* console-([1-9]|10)$' | sort -n | tail -n 1)
    [ -n "$last" ] && echo "${last#* }" || echo console-1
}

# 95 -> "1m", 7300 -> "2h"
format_age() {
    local s="$1"
    if   [ "$s" -lt 60 ];    then echo "now"
    elif [ "$s" -lt 3600 ];  then echo "$((s / 60))m"
    elif [ "$s" -lt 86400 ]; then echo "$((s / 3600))h"
    else echo "$((s / 86400))d"; fi
}

# One line per console: alerts|last output (epoch)|command|path|pane title|session
# Consoles first in F-key order, then any other session the user created.
#
# Programs choose their own name, title and folder. tmux replaces "|" and line
# breaks in those three, so they cannot forge a field or a row. The session name
# comes last and is read whole, because it must stay exact to be a target. A dot
# ends the row: read would drop a "|" there. Names never hold a dot; readers
# take it off with ${session%.}.
list_raw() {
    local sep=$'[|\n]' all
    local fmt="#{session_alerts}|#{window_activity}|#{s/$sep/ /:pane_current_command}|#{s/$sep/ /:pane_current_path}|#{s/$sep/ /:pane_title}|#{session_name}."
    all=$(tmux list-panes -a -f '#{&&:#{window_active},#{pane_active}}' -F "$fmt" 2>/dev/null | sort -t'|' -k6 -V)
    local n
    for n in {1..10}; do
        # A console that does not exist is asleep: listed, started on demand.
        grep -E "^([^|]*\|){5}console-$n\.$" <<< "$all" || echo "||asleep|||console-$n."
    done
    grep -vE '^([^|]*\|){5}console-([1-9]|10)\.$|^$' <<< "$all"
    return 0
}

# Reads: $CURRENT_SESSION
build_session_list() {
    local now host session cmd alerts active path title
    now=$(date +%s); host=$(hostname 2>/dev/null)
    while IFS='|' read -r alerts active cmd path title session; do
        session="${session%.}"
        [ -n "$session" ] || continue
        [[ "$active" =~ ^[0-9]+$ ]] || active=$now
        [[ "$path" = "$HOME" || "$path" = "$HOME"/* ]] && path="~${path#"$HOME"}"
        local key="   " mark="○" color="$C_DIM" what="idle" detail="$path"
        [[ "$session" =~ ^console-([1-9]|10)$ ]] && key=$(printf '%-3s' "F${BASH_REMATCH[1]}")
        [ "$key" = "   " ] && detail="$session  $path"
        # AI CLIs put the task they work on in the terminal title.
        ! is_shell "$cmd" && [ -n "$title" ] && [ "$title" != "$host" ] && detail="$title"
        case "$(console_state "$cmd" "$alerts")" in
            asleep)
                printf '%s\t%s %s· asleep%s\n' "$session" "$key" "$C_FAINT" "$C_OFF"
                continue ;;
            running)   mark="●"; color="$C_GREEN"; what="$cmd" ;;
            needs-you) mark="!"; color="$C_AMBER"; what="needs you" ;;
        esac
        [ "$session" = "$CURRENT_SESSION" ] && key="${C_CYAN}${key}${C_OFF}"
        printf '%s\t%s %s%s %-9.9s%s %4s  %s\n' "$session" "$key" "$color" "$mark" "$what" "$C_OFF" \
            "$(format_age $((now - active)))" "$detail"
    done < <(list_raw)
}

parse_session_from_line() {
    printf '%s\n' "${1%%$'\t'*}"
}
