#!/bin/bash
# 3. Ctrl+Shift+arrows follow the order of the tabs and wrap around

test_ctrl_right() {
    awake 10
    start_ptty
    local n
    for n in 2 3 4 5 6 7 8 9 10 1; do
        key C-S-Right
        expect "Ctrl+Shift+Right moves on to console-$n" on_console "$n"
    done
}

test_ctrl_left() {
    awake 10
    start_ptty
    local n
    for n in 10 9 8 7 6 5 4 3 2 1; do
        key C-S-Left
        expect "Ctrl+Shift+Left moves back to console-$n" on_console "$n"
    done
}

test_arrows_skip_asleep_consoles() {
    start_ptty
    key C-S-Left
    expect "Ctrl+Shift+Left goes from console-1 to the last one awake" on_console 4
    key C-S-Right
    expect "Ctrl+Shift+Right wraps to console-1" on_console 1
    key C-F10; expect "console-10 is open" on_console 10
    key C-S-Left; expect "left of 10 is 4" on_console 4
    key C-S-Right; expect "right of 4 is 10" on_console 10
    key C-S-Right; expect "right of 10 is 1" on_console 1
    [ "$(inner list-sessions | wc -l)" = 5 ] || fail "an arrow started a console"
}

test_arrows_from_another_session() {
    start_ptty
    inner new-session -d -s 'a/b (x)'
    inner switch-client -c "$(client_tty)" -t '=a/b (x)'
    expect "the terminal shows it" eval '[ "$(inner list-clients -F "#{client_session}")" = "a/b (x)" ]'
    key C-S-Right
    expect "Ctrl+Shift+Right opens the first console" on_console 1
}

# A shell jumps over a word with them. An upgrade has to give them back too.
test_ctrl_arrows_reach_the_program() {
    start_ptty
    inner bind-key -n C-Left new-session -A -s console-2
    inner source-file "$HOME/.tmux.conf"
    run_here "cat -v"
    expect "cat runs" running 1 cat
    key C-Left C-Right
    expect "the program gets Ctrl+Left and Ctrl+Right" sees '^[[1;5D^[[1;5C'
    on_console 1 || fail "Ctrl+arrow still switches consoles"
}
