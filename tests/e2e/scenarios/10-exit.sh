#!/bin/bash
# 10. `exit` leaves the console and does not close it

# check_note <N>: the terminal is free again and says how to come back. With the
# history: some versions of the outer tmux scroll a line away for "Pane is dead".
note() { outer capture-pane -p -S - -t "=$CLIENT:" | grep -A 2 "keeps running"; }
check_note() {
    expect "the terminal has left" detached
    [ "$(note)" = "Console $1 keeps running on this server.
Come back:       ptty $1
Start it fresh:  ptty reset $1" ] || fail "the note is not right: $(note)"
}
shell_pid() { pane_info "$1" '#{pane_pid}'; }
number_of_terminals() { inner list-clients | wc -l; }

test_five_ctrl_d_keep_the_console() {
    start_ptty
    local pid i; pid=$(shell_pid 1)
    for i in {1..5}; do key C-d; sleep 0.2; done
    run_here 'echo alive-$((40 + 2))'
    expect "the shell still answers" sees alive-42
    [ "$(shell_pid 1)" = "$pid" ] || fail "the shell was replaced"
}

test_exit_leaves_and_everything_runs_on() {
    start_ptty
    local pid; pid=$(shell_pid 1)
    run_here 'sleep 1234 &'
    run_here exit
    check_note 1
    [ "$(shell_pid 1)" = "$pid" ] || fail "the shell was replaced"
    pgrep -P "$pid" sleep > /dev/null || fail "the job in the background is gone"
}

test_the_others_stay() {
    start_ptty
    attach b 100x30 1
    CLIENT=a; run_here 'echo first-$((1 + 1))'
    expect "a types" sees first-2
    run_here logout
    check_note 1
    CLIENT=b; on_console 1 || fail "the other terminal left too"
}

test_ctrl_b_d_and_the_manager_leave_a_note() {
    start_ptty
    attach b 100x30 2
    key Prefix; type_text d
    check_note 2
    CLIENT=a; on_console 1 || fail "the other terminal left too"
    key C-F11
    expect "the manager opens" manager_lists 10
    key C-d
    check_note 1
}

test_exit_that_nobody_typed() {
    start_ptty
    local pid; pid=$(shell_pid 2)
    run_in 2 exit
    expect "the console says how to reset it" pane_has 2 "ptty reset 2 --yes"
    [ "$(shell_pid 2)" = "$pid" ] || fail "the shell was replaced"
    on_console 1 || fail "the terminal on console-1 had to leave"
}

test_exit_stops_a_sourced_script() {
    start_ptty
    printf 'touch ~/before\ncd /missing 2> /dev/null || exit 1\ntouch ~/after\n' > "$HOME/deploy.sh"
    run_here 'set -u; source ~/deploy.sh'
    check_note 1
    [ -e "$HOME/before" ] || fail "the script did not run"
    run_in 2 'source ~/deploy.sh; touch ~/after'
    expect "the console says how to reset it" pane_has 2 "ptty reset 2 --yes"
    sleep 0.5
    [ ! -e "$HOME/after" ] || fail "the script went on after exit"
}

test_nested_shell_just_exits() {
    start_ptty
    run_here 'bash'
    run_here 'echo level-$SHLVL-$((1 + 1))'
    expect "a second shell answers" sees "-2"
    run_here "exit 7"
    run_here 'echo status-$?'
    expect "the exit status is kept" sees status-7
    on_console 1 || fail "the terminal left"
}

test_a_split_and_an_own_session_just_close() {
    start_ptty
    inner split-window -t =console-1:
    run_here 'echo split-$((1 + 1))'
    expect "the shell in the split answers" sees split-2
    run_here exit
    one_pane() { [ "$(pane_info 1 '#{window_panes}')" = 1 ]; }
    expect "only the split closes" one_pane
    on_console 1 || fail "the terminal left"
    inner new-session -d -s mine
    inner send-keys -t =mine: exit Enter
    expect "a session of your own closes" not inner has-session -t =mine
}

test_zsh_too() {
    command -v zsh > /dev/null || skip "zsh is not installed"
    start_ptty
    cp "$HOME/.bashrc" "$HOME/.zshrc"
    inner set-option -g default-shell "$(command -v zsh)"
    inner kill-session -t =console-2
    inner new-session -d -s console-2 -n main
    local pid; pid=$(shell_pid 2)
    key C-F2
    expect "zsh runs in console-2" running 2 zsh
    expect "zsh shows its prompt" sees '$'
    run_here 'zsh -f'; run_here 'exit 7'; run_here 'echo status-$?'
    expect "a nested zsh keeps its status" sees status-7
    printf 'exit 1\ntouch ~/after\n' > "$HOME/deploy.sh"
    run_here 'source ~/deploy.sh'
    check_note 2
    sleep 0.5
    [ ! -e "$HOME/after" ] || fail "the script went on after exit"
    [ "$(shell_pid 2)" = "$pid" ] || fail "the shell was replaced"
}
