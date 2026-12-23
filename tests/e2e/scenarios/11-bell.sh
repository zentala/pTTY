#!/bin/bash
# 11. A program that rings the bell gets noticed

test_bell_marks_the_tab_and_the_manager_row() {
    start_ptty
    run_in 2 "printf '\\a'"
    expect "the F2 tab turns amber" tab_bell F2
    key C-F11
    expect "the manager says so" sees "needs you"
    screen | grep -qE 'F2 +! needs you' || fail "the wrong row is marked"
    key Esc
    expect "the manager closes" not manager_lists 1
    key C-F2
    expect "console-2 opens" on_console 2
    key C-F1
    expect "console-1 opens" on_console 1
    expect "visiting console-2 cleared the mark" not tab_bell F2
}
