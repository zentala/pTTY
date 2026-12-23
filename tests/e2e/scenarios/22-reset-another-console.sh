#!/bin/bash
# 22. Reset reaches the console it was asked for and no other

# The terminal looks at console-1. Console-1 and console-3 both run a program.
prepare() {
    start_ptty "${1:-120x30}"
    run_in 1 "sleep 1000"; run_in 3 "sleep 3000"
    expect "console-1 is busy" running 1 sleep
    expect "console-3 is busy" running 3 sleep
    old_pid=$(pane_info 3 '#{pane_pid}')
    others="$(other_consoles)"
}
other_consoles() { inner list-panes -a -F '#{session_name} #{pane_pid} #{pane_current_command}' | grep -v '^console-3 '; }
new_shell_in_3() { [ "$(pane_info 3 '#{pane_pid}')" != "$old_pid" ] && running 3 bash; }

check_only_3_was_reset() {
    expect "console-3 has a new shell" new_shell_in_3
    diff <(echo "$others") <(other_consoles) || fail "another console changed, see above"
    on_console 1 || fail "the terminal left console-1"
}

test_from_the_tab_menu() {
    tmux_at_least 3.4 || skip "clicks on tabs need tmux 3.4"
    hide_commands gum
    prepare 213x50
    click_text " F3 " right
    expect "the menu is complete" sees "All consoles"
    click_text "Reset..."
    expect "the question names F3" sees "Reset F3"
    type_text y
    check_only_3_was_reset
}

test_from_another_row_of_the_manager() {
    hide_commands gum
    prepare
    key C-F11
    expect "the manager opens" manager_lists 10
    key Down Down C-r
    expect "the question names F3" sees "Reset F3"
    type_text y
    expect "the manager is back" manager_lists 10
    key Esc
    expect "the manager closes" not manager_lists 1
    check_only_3_was_reset
}

test_with_the_ptty_command() {
    [ -f "$SRC/src/ptty" ] || skip "this tree has no ptty command"
    prepare
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" \
        bash "$HOME/.tmux-persistent-console/ptty" reset 3 --yes || fail "ptty reset failed"
    check_only_3_was_reset
}

test_opens_the_shell_of_the_user() {
    prepare
    inner set -g default-shell /bin/sh
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" bash "$HOME/.tmux-persistent-console/restart-session.sh" console-3 || fail "the reset failed"
    expect "console-3 runs sh, not bash" running 3 sh
}

test_a_console_with_two_windows() {
    hide_commands gum
    prepare
    inner new-window -t =console-3: "sleep 4000"
    local second; second=$(pane_info 3 '#{pane_pid}')
    [ "$second" != "$old_pid" ] || fail "there is no second window"
    key C-F3
    expect "console-3 is open" on_console 3
    key Prefix; type_text R
    expect "it asks first" sees "Reset F3"
    type_text y
    expect "one window is left" eval '[ "$(pane_info 3 "#{session_windows}")" = 1 ]'
    expect "it has a new shell" new_shell_in_3
    expect "the program of the first window is gone" not kill -0 "$old_pid"
    expect "the program of the second window is gone" not kill -0 "$second"
    on_console 3 || fail "the terminal left console-3"
}
