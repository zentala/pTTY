#!/bin/bash
# 4. Consoles 5-10 are asleep and start on demand

# asleep_everywhere <N>: the bar, the manager and `ptty list` agree. awake_everywhere too.
asleep_everywhere() {
    tab_asleep "F$1" && screen | grep -qE "F$1 +· asleep" && grep -qE "^$1 .* asleep " <<< "$list" && ! console_exists "$1"
}
awake_everywhere() {
    ! tab_asleep "F$1" && screen | grep -qE "F$1 +○ idle" && grep -qE "^$1 .* idle " <<< "$list" && console_exists "$1"
}
ptty() { TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" bash "$HOME/.tmux-persistent-console/ptty" "$@"; }

test_a_fresh_setup_starts_four() {
    start_ptty
    local n list; list="$(ptty list)"
    key C-F11
    for n in {1..4}; do expect "console $n is awake in the bar, the manager and the list" awake_everywhere "$n"; done
    for n in {5..10}; do expect "console $n is asleep in the bar, the manager and the list" asleep_everywhere "$n"; done
}

test_its_key_starts_it() {
    start_ptty
    expect "F7 is drawn as asleep" tab_asleep F7
    key C-F7
    expect "Ctrl+F7 starts console-7" on_console 7
    expect "F7 is drawn as current" tab_current F7
    not console_exists 6 || fail "console-6 was started too"
}

test_a_click_starts_it() {
    tmux_at_least 3.4 || skip "clicks on tabs need tmux 3.4"
    start_ptty
    expect "F7 is drawn as asleep" tab_asleep F7
    click_text " F7 "
    expect "a click starts console-7" on_console 7
}

test_the_manager_starts_it() {
    start_ptty
    key C-F11
    expect "the manager lists it as asleep" sees "F7  · asleep"
    type_text "'F7"
    expect "the search leaves one row" not manager_lists 6
    key Enter
    expect "Enter starts console-7" on_console 7
}

test_ptty_send_starts_it() {
    start_ptty
    expect "F7 is drawn as asleep" tab_asleep F7
    ptty send 7 'echo sent-$((40 + 2))' || fail "ptty send failed"
    expect "the command ran in console-7" pane_has 7 sent-42
    expect "F7 is no longer drawn as asleep" not tab_asleep F7
}

test_a_closed_console_falls_asleep() {
    start_ptty
    expect "F3 is awake" not tab_asleep F3
    inner kill-session -t =console-3
    expect "F3 is drawn as asleep" tab_asleep F3
    key C-F3
    expect "Ctrl+F3 starts it again" on_console 3
}
