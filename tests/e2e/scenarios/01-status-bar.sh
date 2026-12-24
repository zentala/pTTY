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

# lights <key> <tab of the tool> <tab of the console> <text in the popup> <key that closes it>
lights() {
    not tab_current "$2" || fail "$2 is lit before it is open"
    key "$1"
    expect "the popup opens" sees "$4"
    expect "$2 is lit" tab_current "$2"
    expect "$3 is no longer lit" tab_under "$3"
    if [ "$5" = q ]; then type_text q; else key "$5"; fi
    expect "$3 is lit again" tab_current "$3"
    not tab_current "$2" || fail "$2 stays lit"
}

test_an_open_tool_is_the_lit_tab() {
    start_ptty 120x30
    lights C-F11 "≡ F11 Menu" F1 "Enter open" Esc
    lights C-F12 "[?] F12 Help" F1 SWITCH Esc
}

test_an_open_tool_is_lit_on_a_phone() {
    start_ptty 56x30
    lights C-F11 ≡ 1 "Enter open" Esc
    lights C-F12 "[?]" 1 SWITCH q
}

test_reset_lights_no_tool() {
    start_ptty 120x30
    key Prefix; type_text R
    expect "the question opens" sees "starts a new shell"
    holds "F1 stays lit" tab_current F1
}

test_only_your_own_terminal_lights_its_tool() {
    start_ptty 120x30
    attach b 120x28 2
    key C-F12
    expect "terminal b lights F12" tab_current "[?] F12 Help"
    CLIENT=a
    key C-F11
    expect "terminal a lights F11" tab_current "≡ F11 Menu"
    not tab_current "[?] F12 Help" || fail "terminal a lights the help of b"
    key Esc
    expect "terminal a lights its console" tab_current F1
    CLIENT=b
    holds "terminal b still lights F12" tab_current "[?] F12 Help"
}

test_a_lost_connection_leaves_no_lit_tool() {
    start_ptty 120x30
    key C-F11
    expect "F11 is lit" tab_current "≡ F11 Menu"
    outer kill-session -t =a
    nothing_open() { [ -z "$(inner show-options -gv @ptty_popup | tr -d ' ')" ]; }
    expect "pTTY forgets the popup" nothing_open
}

test_reading_the_config_again_keeps_the_tool_lit() {
    start_ptty 120x30
    key C-F12
    expect "F12 is lit" tab_current "[?] F12 Help"
    inner source-file "$HOME/.tmux-persistent-console/tmux.conf"
    holds "F12 stays lit" tab_current "[?] F12 Help"
}
