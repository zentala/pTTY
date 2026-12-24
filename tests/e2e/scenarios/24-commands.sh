#!/bin/bash
# 24. The commands in ~/bin: connect-console and console-help

INNER=default   # the socket install.sh uses, in the private TMUX_TMPDIR of this case

choose() {
    # Without TMUX, which names the server that plays the terminal.
    open_terminal a 120x30 "env -u TMUX -u TMUX_PANE $HOME/bin/connect-console"
    expect "it asks for a number" sees "Enter console number"
    run_here "$1"
}

test_connect_console_opens_the_chosen_one() {
    install "$SRC"
    choose 3
    expect "the terminal shows console-3" on_console 3
}

test_connect_console_starts_a_closed_console_1() {
    install "$SRC"
    inner kill-session -t =console-1
    choose 1
    expect "it starts console-1 and does not take console-10" on_console 1
}

test_connect_console_refuses_other_numbers() {
    install "$SRC"
    choose 11
    expect "it says so" sees "Invalid choice"
    not attached || fail "it opened $(client_session)"
}

# Nothing of pTTY runs around it: a plain shell without tmux.
test_console_help_opens_the_help() {
    install "$SRC"
    open_terminal a 120x30 "env -u TMUX -u TMUX_PANE bash -c '~/bin/console-help; echo back-in-the-shell; sleep 100'"
    expect "the help is on the screen" sees "Ctrl+F1-F10"
    key Enter
    expect "a key closes it" sees "back-in-the-shell"
}

test_every_name_of_a_console_opens_it() {
    install "$SRC"
    local name
    for name in 2 f3 F4 console-5; do
        open_terminal "t$name" 120x30 "env -u TMUX -u TMUX_PANE $HOME/bin/ptty $name"
        expect "ptty $name opens it" on_console "${name//[!0-9]/}"
    done
}

test_without_a_terminal_it_names_the_option_of_ssh() {
    install "$SRC"
    env -u TMUX SSH_CONNECTION=x "$HOME/bin/ptty" > "$WORK/help" 2> "$WORK/hint" < /dev/null || fail "it fails"
    grep -q "ssh -t HOST ptty" "$WORK/hint" || fail "no hint: $(cat "$WORK/hint")"
}
