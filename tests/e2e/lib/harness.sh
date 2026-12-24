#!/bin/bash
# Harness for the end-to-end tests. Sourced by run-case.sh, once per case.
#
# Two tmux servers run on private sockets. The inner one is pTTY. The outer one
# plays the terminal: its only pane runs `tmux attach` to the inner server, so
# bytes sent to that pane are keys and mouse clicks, and a capture of that pane
# is what a user would see, status bar and popups included.
#
# Needs: $SRC (tree under test), $OLD (tree of an old release, may be empty) and
# $WORK (private directory of this case).

INNER=ptty-inner
OUTER=ptty-outer
TIMEOUT="${E2E_TIMEOUT:-10}"
CLIENT=a   # the terminal that keys, clicks and screen checks refer to

inner() { tmux -L "$INNER" "$@"; }
outer() { tmux -L "$OUTER" "$@"; }

# --- results ----------------------------------------------------------------

skip() { echo "$*" > "$WORK/skip"; exit 77; }

# For a bug that waits for a fix elsewhere: visible in the report, does not fail
# the run. Turn the call into `fail` together with the fix.
known_bug() { skip "KNOWN BUG: $*"; }

fail() {
    echo "FAILED: $*"
    echo "--- screen of client '$CLIENT' ---"
    screen 2>&1 | grep .
    echo "--- sessions ---"
    inner list-sessions 2>&1
    exit 1
}

# expect <what should happen> <command...>: poll until the command succeeds.
expect() {
    local what="$1" end=$((SECONDS + TIMEOUT)); shift
    until "$@"; do
        [ "$SECONDS" -lt "$end" ] || fail "$what"
        sleep 0.05
    done
}

# holds <what must stay true> <command...>: the command succeeds for a second.
holds() {
    local what="$1" i; shift
    for i in {1..10}; do
        "$@" || fail "$what"
        sleep 0.1
    done
}

not() { ! "$@"; }

tmux_at_least() {
    local have; have=$(tmux -V); have="${have#tmux }"
    [ "$(printf '%s\n%s\n' "$1" "$have" | sort -V | head -1)" = "$1" ]
}

fzf_at_least() {
    [ "$(printf '%s\n%s\n' "$1" "$(fzf --version | cut -d' ' -f1)" | sort -V | head -1)" = "$1" ]
}

# --- start and stop ---------------------------------------------------------

# A home directory nothing outside this case can see. Commands that would reach
# the real machine (sudo, systemctl, loginctl) are replaced by ones that do nothing, and
# there is no network: curl fails as if offline. release.sh puts a better one there.
make_home() {
    export HOME="$WORK/home" TMUX_TMPDIR="$WORK/tmux" SHELL=/bin/bash
    export USER="${USER:-$(id -un)}" LC_ALL=C.UTF-8 TERM=xterm-256color
    unset TMUX TMUX_PANE
    mkdir -p "$HOME" "$WORK/bin"
    mkdir -p -m 700 "$TMUX_TMPDIR/tmux-$(id -u)"
    local name
    for name in sudo systemctl loginctl; do
        printf '#!/bin/sh\nexit 0\n' > "$WORK/bin/$name"
    done
    printf '#!/bin/sh\nexit 6\n' > "$WORK/bin/curl"
    chmod +x "$WORK/bin/"*
    export PATH="$WORK/bin:$PATH"
}

# Makes commands look uninstalled to pTTY: PATH becomes a copy without them.
hide_commands() {
    local dir cmd
    mkdir -p "$WORK/path"
    local IFS=:
    for dir in $PATH; do
        [ -d "$dir" ] && find "$dir/" -maxdepth 1 ! -type d -exec ln -s -t "$WORK/path" {} + 2>/dev/null
    done
    for cmd in "$@"; do rm -f "$WORK/path/$cmd"; done
    export PATH="$WORK/path"
}

install_files() {
    local dir="$HOME/.tmux-persistent-console"
    mkdir -p "$dir"
    cp -r "$SRC/src/." "$dir/"
    chmod +x "$dir"/*.sh
    cp "$dir/tmux.conf" "$HOME/.tmux.conf"
    printf 'PS1="$ "\nsource ~/.tmux-persistent-console/safe-exit.sh\n' > "$HOME/.bashrc"
    echo '. ~/.bashrc' > "$HOME/.bash_profile"
}

# install <tree> [option...]: run its install.sh. CI=1: no packages, no systemd. The
# consoles are on the default socket, which lives in the private TMUX_TMPDIR.
install() {
    (cd "$1" && CI=1 bash install.sh "${@:2}") > "$WORK/install.log" 2>&1 && return
    cat "$WORK/install.log"; fail "install.sh failed"
}

# awake <text>: what the user wrote behind PTTY_AWAKE= before the consoles start.
awake() { mkdir -p "$HOME/.config/ptty"; echo "PTTY_AWAKE=$1" > "$HOME/.config/ptty/config"; }

# start_ptty [COLSxROWS]: consoles 1-4 and one terminal attached to console-1.
start_ptty() {
    install_files
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" \
        bash "$HOME/.tmux-persistent-console/setup.sh" > "$WORK/setup.log" 2>&1
    attach a "${1:-120x30}"
    expect "console-1 shows its prompt" sees '$'
}

# attach <client> COLSxROWS [console number]
attach() {
    open_terminal "$1" "$2" "tmux -u -L $INNER attach -t =console-${3:-1}"
    expect "client '$1' attaches" attached
}

# open_terminal <client> COLSxROWS <command>
open_terminal() {
    CLIENT="$1"
    printf 'set -g status off\nset -g remain-on-exit on\nset -g default-terminal xterm-256color\n' \
        > "$WORK/outer.conf"
    outer -f "$WORK/outer.conf" new-session -d -s "$1" -x "${2%x*}" -y "${2#*x}" \
        "exec $3"
}

stop_all() {
    local socket
    for socket in "$TMUX_TMPDIR"/tmux-*/*; do
        [ -S "$socket" ] && tmux -S "$socket" kill-server 2>/dev/null
    done
}

# --- what the user does -----------------------------------------------------

# send_bytes <printf %b text>: raw bytes, as a terminal would send them.
send_bytes() {
    # shellcheck disable=SC2046
    outer send-keys -t "=$CLIENT:" -H $(printf '%b' "$1" | od -An -v -tx1)
}

key() {
    local name number
    for name in "$@"; do
        number="${name#*F}"
        case "$name" in
            C-F[1-4])   send_bytes "\\033[1;5$(cut -c"$number" <<< PQRS)" ;;
            C-F*)       send_bytes "\\033[$(function_key_code "$number");5~" ;;
            F[1-4])     send_bytes "\\033O$(cut -c"$number" <<< PQRS)" ;;
            F*)         send_bytes "\\033[$(function_key_code "$number")~" ;;
            C-Left)     send_bytes '\033[1;5D' ;;
            C-S-Left)   send_bytes '\033[1;6D' ;;
            C-S-Right)  send_bytes '\033[1;6C' ;;
            Left)       send_bytes '\033[D' ;;
            C-Right)    send_bytes '\033[1;5C' ;;
            Down)       send_bytes '\033[B' ;;
            Esc)        send_bytes '\033' ;;
            Enter)      send_bytes '\r' ;;
            Prefix)     send_bytes '\002' ;;
            C-d)        send_bytes '\004' ;;
            C-r)        send_bytes '\022' ;;
            C-M-r)      send_bytes '\033\022' ;;
            *) fail "harness: unknown key '$name'" ;;
        esac
    done
}

function_key_code() { cut -d' ' -f"$1" <<< "11 12 13 14 15 17 18 19 20 21 23 24"; }

type_text() { outer send-keys -t "=$CLIENT:" -l -- "$1"; }

# run_here <command>: type a command line into the console on screen.
run_here() { type_text "$1"; key Enter; }

# run_in <console number> <command>: the same in a console nobody looks at.
run_in() { inner send-keys -t "=console-$1:" -l -- "$2"; inner send-keys -t "=console-$1:" Enter; }

# click <column> <row> [left|right], counted from 1. A terminal that is asked to
# (tmux does while a menu is open) also reports the pointer arriving there.
click() {
    local button=0; [ "${3:-left}" = right ] && button=2
    [ "$(outer display-message -p -t "=$CLIENT:" '#{mouse_all_flag}')" = 1 ] && send_bytes "\\033[<35;$1;$2M"
    send_bytes "\\033[<$button;$1;$2M"
    send_bytes "\\033[<$button;$1;$2m"
}

# click_text <text> [left|right]: click the middle of the first place it appears.
click_text() {
    local text="$1" row=0 line before
    while IFS= read -r line; do
        row=$((row + 1))
        [[ "$line" == *"$text"* ]] || continue
        before="${line%%"$text"*}"
        click $((${#before} + ${#text} / 2 + 1)) "$row" "${2:-left}"
        return
    done < <(screen)
    fail "nothing to click: '$text' is not on the screen"
}

# --- what the user sees -----------------------------------------------------

screen() { outer capture-pane -p -t "=$CLIENT:"; }
screen_height() { outer display-message -p -t "=$CLIENT:" '#{pane_height}'; }
bar() { screen | sed -n "$(screen_height)p"; }
bar_colours() { outer capture-pane -ep -t "=$CLIENT:" | sed -n "$(screen_height)p"; }

sees() { [[ "$(screen)" == *"$1"* ]]; }
bar_has() { [[ "$(bar)" == *"$1"* ]]; }

# manager_lists <N>: the manager is open and shows console N. The last line is
# the status bar, which names every console too.
manager_lists() { screen | sed '$d' | grep -qE "F$1 +[○●!·]|console-$1( |\$)"; }

# fzf draws the rows first and goes to its start row a moment later, which undoes an arrow
# key pressed in between. So go down row by row and look where the pointer is.
pointer_on() { screen | grep -qE "^[^F]*[>▌][^F]*$1"; }
go_down_to() { # <pattern of the row>
    local i
    expect "the pointer is in the list" pointer_on 'F[0-9]+ '
    until pointer_on "$1"; do
        i=$((${i:-0} + 1)); [ "$i" -lt 30 ] || fail "the pointer does not reach $1"
        key Down; sleep 0.2
    done
    holds "the pointer stays on $1" pointer_on "$1"
}

# tab_colour <tab text> <48;5;N background or 38;5;N text>
# The last tab loses its space at the end when nothing colours it.
tab_colour() { bar_colours | grep -qE "$2(;[0-9;]*)?m(.\[[0-9;]*m)* $1( |.\[|\$)"; }
tab_current() { tab_colour "$1" '48;5;39'; }
# Neighbours of one colour share one colour code, also from line to line: look for the
# last one on the screen before the tab.
tab_text_colour() {
    local all; all="$(outer capture-pane -ep -t "=$CLIENT:")"
    bar_has " $1 " && [ "$(grep -oE '38;5;[0-9]+' <<< "${all%" $1 "*}" | tail -n 1)" = "38;5;$2" ]
}
tab_asleep() { tab_text_colour "$1" 239; }
# The console under an open manager or help: cyan text, no block.
tab_under() { tab_text_colour "$1" 39 && ! tab_current "$1"; }
tab_bell() { tab_colour "$1" '48;5;214'; }

# --- what is really there ---------------------------------------------------

client_tty() { outer display-message -p -t "=$CLIENT:" '#{pane_tty}'; }
client_session() {
    inner list-clients -F '#{client_tty} #{session_name}' 2>/dev/null | grep "^$(client_tty) " | cut -d' ' -f2
    return "${PIPESTATUS[1]}"
}
attached() { [ -n "$(client_session)" ]; }
detached() { ! attached && [ "$(outer display-message -p -t "=$CLIENT:" '#{pane_dead}')" = 1 ]; }
on_console() { [ "$(client_session)" = "console-$1" ]; }
console_exists() { inner has-session -t "=console-$1" 2>/dev/null; }
pane() { inner capture-pane -p -S - -t "=console-$1:"; }
pane_has() { [[ "$(pane "$1")" == *"$2"* ]]; }
pane_info() { inner display-message -p -t "=console-$1:" "$2"; }
running() { [ "$(pane_info "$1" '#{pane_current_command}')" = "$2" ]; }
