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
        die 1 "tmux is not running. Start the consoles with: setup-console-sessions"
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
    # Compared by name: tmux would take $1 for the session with the id 1.
    [[ "$1" != \$* ]] && tmux list-sessions -F '#{session_name}' | grep -qxF -- "$1" ||
        die 2 "no console or session '$1'. Consoles are 1-10; see them all with: ptty list"
    SESSION="$1"
}

# The shortest name the user can type for SESSION.
short_name() {
    if [[ "$SESSION" =~ ^console-([1-9]|10)$ ]]; then echo "${BASH_REMATCH[1]}"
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
    local changes
    # -U0: the one format that GNU, BSD and busybox diff all have.
    changes=$(diff -a -U0 "$1" "$2")
    [ $? -le 1 ] || return 2
    printf '%s\n' "$changes" | sed -n '1,2d; s/^+//p'
}

# True when the console's shell waits for a command. The name of the program is
# not enough: `bash build.sh` and `(cd app && make)` are called bash too.
shell_is_back() {
    local command pid tty front args
    IFS='|' read -r pid tty command < <(tmux display-message -p -t "=$SESSION:" \
        '#{pane_pid}|#{pane_tty}|#{pane_current_command}')
    is_shell "$command" || return 1
    # These three set the terminal to single keys at their prompt, and only there.
    case "${command#-}" in bash|zsh|fish) edits_a_line "$tty" || return 1 ;; esac
    # The shell owns the terminal, or a shell started without a script does.
    front=$(ps -o tpgid= -p "$pid" 2>/dev/null) || return 0 # no usable ps: trust the name
    front="${front//[[:space:]]/}"
    ! shares_terminal "$front" "$tty" || return 1
    [ "$front" = "$pid" ] && return 0
    args=$(ps -o args= -p "$front" 2>/dev/null)
    [[ "$args" =~ ^[^\ ]+(\ --(rcfile|init-file)\ [^\ ]+|\ --[^\ ]+|\ -[^-c\ ]+)*$ ]]
}

# Without -echo it is `read -n 1`, a question that one key answers.
edits_a_line() { # <terminal>
    local mode
    mode=$(stty -a -F "$1" 2>/dev/null || stty -a -f "$1" 2>/dev/null) || return 0
    [[ "$mode" == *-icanon* && "$mode" =~ -echo([[:space:]]|$) ]]
}

# `(cd app; claude)` runs in the process group of a shell, and tmux names the
# shell. What a start file left in the background is there too, but does not read
# the terminal.
shares_terminal() { # <process group> <terminal>
    local pid stat group name
    while read -r pid stat group name; do
        [ "$group" = "$1" ] && [ "$pid" != "$1" ] && [[ "$stat" != Z* ]] || continue
        # more reads its keys from standard error, which every job has.
        [ "$name" != more ] && ! reads_terminal "$pid" "$2" "$1" || return 0
    done < <(ps -A -o pid=,stat=,pgid=,comm= 2>/dev/null)
    return 1
}

# In `cat task.md | claude` the program opens the terminal again for its keys, so
# standard input alone does not tell. What it only inherited from the shell does not
# count: 1, 2, 255, and a file the shell has open under the same number.
# A process that cannot be read counts as reading.
reads_terminal() { # <pid> <terminal> <shell>
    local fd file number
    readlink "/proc/$1/fd/0" > /dev/null 2>&1 || return 0
    for fd in "/proc/$1/fd/"*; do
        number="${fd##*/}"
        case "$number" in 0|[3-9]|[1-9][0-9]) ;; *) continue ;; esac
        file=$(readlink "$fd" 2>/dev/null)
        [ "$file" = "$2" ] || [ "$file" = /dev/tty ] || continue
        [ "$number" != 0 ] && [ "$file" = "$(readlink "/proc/$3/fd/$number" 2>/dev/null)" ] || return 0
    done
    return 1
}

# A new shell drops or garbles what is typed before its prompt is up.
wait_for_prompt() {
    for _ in {1..100}; do
        [ -n "$(capture_text)" ] && shell_is_back && return
        sleep 0.1
    done
    echo "ptty: $SESSION shows no prompt that ptty knows after 10 seconds. Check it with: ptty read $(short_name)" >&2
}
