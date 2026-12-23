#!/bin/bash
# session-list.sh - rows for the manager (F11).
# Sourced by mission-control.sh. Needs only tmux, so unit tests can stub it.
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
# comes last and is read whole, because it must stay exact to be a target.
list_raw() {
    local sep=$'[|\n]' all
    local fmt="#{session_alerts}|#{window_activity}|#{s/$sep/ /:pane_current_command}|#{s/$sep/ /:pane_current_path}|#{s/$sep/ /:pane_title}|#{session_name}"
    all=$(tmux list-panes -a -f '#{&&:#{window_active},#{pane_active}}' -F "$fmt" 2>/dev/null | sort -t'|' -k6 -V)
    local n
    for n in {1..10}; do
        # A console that does not exist is asleep: listed, started on demand.
        grep -E "^([^|]*\|){5}console-$n$" <<< "$all" || echo "||asleep|||console-$n"
    done
    grep -vE '^([^|]*\|){5}(console-[0-9]+|help|manager)$|^$' <<< "$all"
    return 0
}

# Reads: $CURRENT_SESSION
build_session_list() {
    local now host session cmd alerts active path title
    now=$(date +%s); host=$(hostname 2>/dev/null)
    while IFS='|' read -r alerts active cmd path title session; do
        [ -n "$session" ] || continue
        [[ "$active" =~ ^[0-9]+$ ]] || active=$now
        [[ "$path" = "$HOME" || "$path" = "$HOME"/* ]] && path="~${path#"$HOME"}"
        local key="   " mark="○" color="$C_DIM" what="idle" detail="$path"
        [[ "$session" =~ ^console-([0-9]+)$ ]] && key=$(printf '%-3s' "F${BASH_REMATCH[1]}")
        [ "$key" = "   " ] && detail="$session  $path"
        if [ "$cmd" = "asleep" ]; then
            printf '%s\t%s %s· asleep%s\n' "$session" "$key" "$C_FAINT" "$C_OFF"
            continue
        elif ! is_shell "$cmd"; then
            mark="●"; color="$C_GREEN"; what="$cmd"
            # AI CLIs put the task they work on in the terminal title.
            [ -n "$title" ] && [ "$title" != "$host" ] && detail="$title"
        fi
        case "$alerts" in *!*) mark="!"; color="$C_AMBER"; what="needs you" ;; esac
        [ "$session" = "$CURRENT_SESSION" ] && key="${C_CYAN}${key}${C_OFF}"
        printf '%s\t%s %s%s %-9.9s%s %4s  %s\n' "$session" "$key" "$color" "$mark" "$what" "$C_OFF" \
            "$(format_age $((now - active)))" "$detail"
    done < <(list_raw)
}

parse_session_from_line() {
    printf '%s\n' "${1%%$'\t'*}"
}
