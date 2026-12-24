#!/bin/bash
# 6. The manager previews a console live, when there is room for it

manager_on_console_2() {
    start_ptty "$1"
    run_in 2 'echo first-$((1 + 1))'
    expect "console-2 printed" pane_has 2 first-2
    key C-F11
    expect "the manager opens" manager_lists 10
    go_down_to "F2 "
}

test_120_columns_shows_it_live() {
    manager_on_console_2 120x30
    expect "the preview shows console-2" sees first-2
    run_in 2 'echo second-$((2 + 2))'
    expect "new output shows up while the manager is open" sees second-4
}

test_80_columns_has_none() {
    manager_on_console_2 80x24
    holds "no preview at 80 columns" not sees first-2
    sees "idle" || fail "the list is gone"
}
