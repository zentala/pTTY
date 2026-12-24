#!/bin/bash
# 5. The manager (F11) lists the consoles and opens them

open_manager() {
    key C-F11
    expect "the manager opens and lists the consoles" manager_lists 10
}
manager_closed() { ! manager_lists 1; }

test_shows_program_and_state() {
    start_ptty
    run_in 2 "sleep 1000"
    expect "sleep runs in console-2" running 2 sleep
    open_manager
    screen | grep -qE 'F2 +● sleep' || fail "F2 does not show the running program"
    screen | grep -qE 'F3 +○ idle' || fail "F3 is not shown as idle"
}

test_starts_on_the_current_console() {
    fzf_at_least 0.36.0 || skip "needs fzf 0.36 to start on a row"
    start_ptty
    key C-F4
    expect "console-4 is open" on_console 4
    open_manager
    # fzf draws the rows first and moves to the current one when it has read them all.
    expect "the pointer is on console-4" eval 'screen | grep -qE "^[^F]*[>▌][^F]*F4"'
    key Down Enter
    expect "one row below console-4 is console-5" on_console 5
}

test_enter_opens_the_chosen_console() {
    start_ptty
    open_manager
    type_text "'F8"
    expect "the search leaves one row" not manager_lists 7
    key Enter
    expect "Enter opens console-8" on_console 8
    expect "the manager closes" manager_closed
}

test_f5_inside_it_opens_console_5() {
    start_ptty
    open_manager
    key F5
    expect "F5 opens console-5" on_console 5
    expect "the manager closes" manager_closed
}

test_esc_closes_it() {
    start_ptty
    open_manager
    key Esc
    expect "Esc closes the manager" manager_closed
    on_console 1 || fail "Esc moved to another console"
    run_here 'echo still-$((40 + 2))'
    expect "the console takes input again" sees still-42
}

test_ctrl_d_inside_it_detaches() {
    start_ptty
    open_manager
    key C-d
    expect "the terminal is detached" detached
    console_exists 1 || fail "console-1 is gone"
}
