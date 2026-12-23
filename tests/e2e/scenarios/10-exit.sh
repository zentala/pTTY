#!/bin/bash
# 10. Leaving a shell by habit does not close the console

exit_asks() {
    run_here exit
    expect "exit asks first" sees "Your choice"
}

test_five_ctrl_d_keep_the_console() {
    start_ptty
    local pid i; pid=$(pane_info 1 '#{pane_pid}')
    for i in {1..5}; do key C-d; sleep 0.2; done
    run_here 'echo alive-$((40 + 2))'
    expect "the shell still answers" sees alive-42
    [ "$(pane_info 1 '#{pane_pid}')" = "$pid" ] || fail "the shell was replaced"
}

test_enter_detaches() {
    start_ptty
    exit_asks
    key Enter
    expect "the terminal is detached" detached
    console_exists 1 || fail "console-1 is gone"
}

test_esc_stays() {
    start_ptty
    exit_asks
    key Esc
    expect "it says so" sees "Staying"
    run_here 'echo alive-$((40 + 2))'
    expect "the shell still answers" sees alive-42
    on_console 1 || fail "Esc left console-1"
}

test_nested_shell_just_exits() {
    start_ptty
    run_here 'bash'
    run_here 'echo level-$SHLVL-$((1 + 1))'
    expect "a second shell answers" sees "-2"
    run_here "exit 7"
    run_here 'echo status-$?'
    expect "the exit status is kept" sees status-7
    not sees "Your choice" || fail "the nested shell asked"
    on_console 1 || fail "the console closed"
}

test_zsh_asks_too() {
    command -v zsh > /dev/null || skip "zsh is not installed"
    start_ptty
    cp "$HOME/.bashrc" "$HOME/.zshrc"
    inner set-option -g default-shell "$(command -v zsh)"
    inner kill-session -t =console-2
    inner new-session -d -s console-2 -n main
    key C-F2
    expect "zsh runs in console-2" running 2 zsh
    expect "zsh shows its prompt" sees '$'
    exit_asks
    key Esc
    expect "Esc stays" sees "Staying"
    run_here clear
    expect "the screen is empty" not sees "Staying"
    exit_asks
    key Enter
    expect "Enter detaches" detached
    console_exists 2 || fail "console-2 is gone"
}
