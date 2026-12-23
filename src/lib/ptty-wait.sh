#!/bin/bash
# ptty-wait.sh - `ptty wait`: block until something happens in a console.

POLL_SECONDS=0.5
WAIT_TIMEOUT=600
QUIET_SECONDS=5
# Any fixed slot works. A high one stays clear of hooks the user added.
BELL_HOOK="alert-bell[7789]"

# tmux marks a bell only in a console nobody is attached to, so every console
# also counts its bells in @ptty_bells.
count_bells() {
    # shellcheck disable=SC2016
    tmux set-hook -g "$BELL_HOOK" 'set-option -F @ptty_bells "#{e|+:#{@ptty_bells},1}"'
}

# Input is the answer to every bell so far. @ptty_answered lets a later wait
# see a bell that rang between the send and the wait.
mark_bells_answered() {
    count_bells
    # -C only clears the "needs you" mark; it kills nothing.
    tmux kill-session -C -t "=$SESSION"
    tmux set-option -F -t "=$SESSION:" @ptty_answered '#{e|+:#{@ptty_bells},0}'
}

# True when the console's shell waits for a command. The name of the program is
# not enough: `bash build.sh` is called bash too. The shell is back when it owns
# the terminal, or when a shell started without a script does.
shell_is_back() { # <command> <pid of the pane>
    local front args
    is_shell "$1" || return 1
    front=$(ps -o tpgid= -p "$2" 2>/dev/null) || return 0 # no usable ps: trust the name
    front="${front//[[:space:]]/}"
    [ "$front" = "$2" ] && return 0
    args=$(ps -o args= -p "$front" 2>/dev/null)
    [[ "$args" =~ ^[^\ ]+(\ --(rcfile|init-file)\ [^\ ]+|\ --[^\ ]+|\ -[^-c\ ]+)*$ ]]
}

text_appeared() { # <text at the start> <regex>
    added_lines <(printf '%s\n' "$1") <(capture_text) | grep -qE -- "$2"
}

# The caller knows about the bells so far: the next wait looks for new ones.
forget_answered() {
    tmux set-option -u -t "=$SESSION:" @ptty_answered 2>/dev/null
}

# Polls until one of the conditions holds and prints its name.
wait_until() { # <conditions> <timeout> <quiet seconds> <regex>
    local alerts bells active pid cmd answered start_bells="" start_text="" idle_polls=0 start=$SECONDS
    case " $1 " in *" text "*) start_text=$(capture_text) ;; esac
    while true; do
        require_awake
        IFS='|' read -r alerts bells answered active pid cmd < <(tmux display-message -p -t "=$SESSION:" \
            '#{session_alerts}|#{@ptty_bells}|#{@ptty_answered}|#{window_activity}|#{pane_pid}|#{pane_current_command}')
        : "${start_bells:=${answered:-${bells:-0}}}"
        # Twice in a row: between a send and the start of its command, and
        # between two commands, the shell is in front for a moment.
        if shell_is_back "$cmd" "$pid"; then idle_polls=$((idle_polls + 1)); else idle_polls=0; fi

        case " $1 " in *" bell "*)
            if [ "$(console_state "$cmd" "$alerts")" = "needs-you" ] || [ "${bells:-0}" -gt "$start_bells" ]; then
                forget_answered; echo bell; return
            fi ;;
        esac
        case " $1 " in
            *" idle "*)  [ "$idle_polls" -ge 2 ] && { forget_answered; echo idle; return; } ;;
            *" quiet "*) [ $(($(date +%s) - active)) -gt "$3" ] && { echo quiet; return; } ;;
            *" text "*)  text_appeared "$start_text" "$4" && { echo text; return; } ;;
        esac
        [ $((SECONDS - start)) -le "$2" ] ||
            die 124 "nothing after $2 s in $SESSION. Look at it with: ptty read $(short_name)"
        sleep "$POLL_SECONDS"
    done
}

cmd_wait() {
    local target="" condition="" timeout="$WAIT_TIMEOUT" seconds="" regex=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --for)     condition="${2:-}"; shift
                       [[ "$condition" =~ ^(idle|bell|quiet|text)$ ]] ||
                           usage_error "--for needs idle, bell, quiet or text." ;;
            --timeout) timeout="${2:-}"; require_number --timeout "$timeout"; shift ;;
            --seconds) seconds="${2:-}"; require_number --seconds "$seconds"; shift ;;
            --match)   regex="${2:-}"; shift
                       [ -n "$regex" ] || usage_error "--match needs a regular expression." ;;
            -*)        usage_error "unknown option '$1'." ;;
            *)         [ -z "$target" ] || usage_error "wait takes one console."
                       target="$1" ;;
        esac
        shift
    done
    [ -z "$seconds" ] || [ "$condition" = "quiet" ] || usage_error "--seconds works only with --for quiet."
    [ -z "$regex" ] || [ "$condition" = "text" ] || usage_error "--match works only with --for text."
    if [ "$condition" = "text" ]; then
        [ -n "$regex" ] || usage_error "--for text needs --match REGEX."
        [[ "" =~ $regex ]] # 2 means that the pattern does not compile
        [ $? -ne 2 ] || usage_error "'$regex' is not a valid extended regular expression."
    fi
    resolve_session "$target"
    require_awake
    count_bells
    wait_until "${condition:-idle bell}" "$timeout" "${seconds:-$QUIET_SECONDS}" "$regex"
}
