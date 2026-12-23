#!/bin/bash
# 4. A closed console looks asleep and starts again on demand

close_console_7() {
    start_ptty
    inner kill-session -t =console-7
}

test_tab_is_drawn_asleep() {
    close_console_7
    expect "F7 is drawn as asleep" tab_asleep F7
    not tab_asleep F6 || fail "F6 is alive but drawn as asleep"
}

test_its_key_starts_it() {
    close_console_7
    key C-F7
    expect "Ctrl+F7 starts console-7" on_console 7
}

test_an_arrow_starts_it() {
    close_console_7
    key C-F6
    expect "Ctrl+F6 opens console-6" on_console 6
    key C-Right
    expect "Ctrl+Right starts console-7" on_console 7
}

test_a_click_starts_it() {
    tmux_at_least 3.4 || skip "clicks on tabs need tmux 3.4"
    close_console_7
    expect "F7 is on the bar" bar_has " F7 "
    click_text " F7 "
    expect "a click starts console-7" on_console 7
}

test_the_manager_starts_it() {
    close_console_7
    key C-F11
    expect "the manager lists it as asleep" sees "asleep"
    type_text asleep
    expect "the search leaves one row" not manager_lists 6
    key Enter
    expect "Enter starts console-7" on_console 7
}
