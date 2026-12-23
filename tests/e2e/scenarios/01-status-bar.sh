#!/bin/bash
# 1. The status bar shows every console at every width

shows_all_tabs() {
    local n
    for n in {1..10}; do expect "tab '$1$n' is on the bar" bar_has " $1$n "; done
}

test_80_columns_shows_f1_to_f10() {
    start_ptty 80x24
    shows_all_tabs F
    expect "F1 is marked as current" tab_current F1
    key C-F10
    expect "F10 is marked as current" tab_current F10
    shows_all_tabs F
}

test_56_columns_shows_digits() {
    start_ptty 56x30
    shows_all_tabs ""
    expect "1 is marked as current" tab_current 1
}

test_213_columns_adds_program_names() {
    start_ptty 213x50
    shows_all_tabs F
    run_in 2 "sleep 1000"
    expect "the tab names the running program" bar_has " F2 sleep "
    expect "F1 is marked as current" tab_current F1
}

one_bar_at_the_bottom() { bar_has " F10 " && [ "$(screen | grep -c ' F9 .* F10 ')" = 1 ]; }

test_stays_at_the_bottom_when_output_scrolls() {
    start_ptty 120x30
    run_here "seq 1 500"
    # Not 500: the command itself has that number.
    expect "the output arrived" sees 499
    holds "one bar, on the last line" one_bar_at_the_bottom
}

test_does_not_flicker_or_run_scripts() {
    start_ptty 213x50
    expect "the bar is complete" bar_has "F12"
    local first; first="$(bar_colours)"
    same_bar() { [ "$(bar_colours)" = "$first" ]; }
    holds "the idle bar does not change" same_bar
    holds "the idle bar does not change" same_bar
    holds "the idle bar does not change" same_bar
    not grep -qF '#(' <<< "$(inner show-options -g | grep '^status')" \
        || fail "the bar runs a script on every redraw"
}
