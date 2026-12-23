#!/bin/bash
# 9. Reset gives one console a clean shell and disturbs nothing else

# Console-1 has history, console-2 runs something of its own.
prepare() {
    start_ptty
    run_in 2 "sleep 2000"
    expect "console-2 is busy" running 2 sleep
    run_here 'seq 1 200; echo old-$((1 + 1))'
    expect "console-1 has output" sees old-2
    other_pid=$(pane_info 2 '#{pane_pid}')
    old_pid=$(pane_info 1 '#{pane_pid}')
}

run_a_program() {
    run_here "sleep 3000"
    expect "a program runs in console-1" running 1 sleep
}

press_prefix_r() {
    key Prefix; type_text R
    expect "it asks first" asked
}
asked() { screen | grep -qiE '(reset|restart).*(F1|console-1)'; }

new_shell() { local pid; pid=$(pane_info 1 '#{pane_pid}') && [ -n "$pid" ] && [ "$pid" != "$old_pid" ]; }

check_reset() {
    expect "console-1 has a new shell" new_shell
    holds "the terminal stays attached to console-1" on_console 1
    expect "the terminal shows a prompt" sees '$'
    not kill -0 "$old_pid" 2>/dev/null || fail "the old shell is still running"
    [ "$(pane_info 1 '#{history_size}')" = 0 ] || fail "the history is not empty"
    not pane_has 1 old-2 || fail "old output is still there"
    [ "$(pane_info 2 '#{pane_pid}')" = "$other_pid" ] || fail "console-2 was restarted"
    running 2 sleep || fail "the program in console-2 is gone"
    run_here 'echo fresh-$((40 + 2))'
    expect "the new shell takes input" sees fresh-42
}

test_prefix_r() {
    hide_commands gum
    prepare; run_a_program
    press_prefix_r
    type_text y
    check_reset
}

test_prefix_r_with_gum() {
    command -v gum > /dev/null || skip "gum is not installed"
    prepare; run_a_program
    press_prefix_r
    expect "gum draws the buttons" sees "Keep it"
    key Left Enter
    check_reset
}

test_from_the_manager() {
    hide_commands gum
    prepare; run_a_program
    key C-F11
    expect "the manager opens" manager_lists 10
    key C-r
    expect "it asks first" asked
    type_text y
    expect "console-1 has a new shell" new_shell
    expect "the manager is back" manager_lists 10
    key Esc
    expect "the manager closes" not manager_lists 1
    check_reset
}

test_exit_then_shift_y() {
    prepare
    run_here exit
    expect "exit asks first" sees "Your choice"
    type_text Y
    check_reset
}

keeps_console_1() { on_console 1 && running 1 sleep && [ "$(pane_info 1 '#{pane_pid}')" = "$old_pid" ]; }

test_enter_keeps_it() {
    hide_commands gum
    prepare; run_a_program
    press_prefix_r
    key Enter
    expect "the question closes" not asked
    holds "the program keeps running" keeps_console_1
}

test_enter_keeps_it_with_gum() {
    command -v gum > /dev/null || skip "gum is not installed"
    prepare; run_a_program
    press_prefix_r
    expect "gum draws the buttons" sees "Keep it"
    key Enter
    expect "the question closes" not asked
    holds "the program keeps running" keeps_console_1
}
