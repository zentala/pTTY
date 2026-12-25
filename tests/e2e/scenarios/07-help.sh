#!/bin/bash
# 7. Help (F12) fits one screen and closes with any key

LAST_LINE="github.com/zentala/pTTY"

open_help() {
    start_ptty "$1"
    run_here 'echo behind-$((1 + 1))'
    expect "the console printed" sees behind-2
    key C-F12
    expect "help opens" sees "$2"
}
back_in_the_console() { on_console 1 && sees behind-2 && ! sees "$LAST_LINE"; }

test_80x24_shows_first_and_last_line() {
    open_help 80x24 "$LAST_LINE"
    sees SWITCH || fail "the first line is not on the screen"
}

test_q_closes_it() {
    open_help 80x24 "$LAST_LINE"
    type_text q
    expect "q returns to the console" back_in_the_console
}

test_esc_closes_it() {
    open_help 80x24 "$LAST_LINE"
    key Esc
    expect "Esc returns to the console" back_in_the_console
}

test_a_click_closes_it() {
    open_help 80x24 "$LAST_LINE"
    click 40 12
    expect "a click returns to the console" back_in_the_console
}

open_long_help() {
    open_help 56x30 SWITCH
    not sees "$LAST_LINE" || fail "help fits, so this case tests nothing"
}

test_56x30_scrolls() {
    open_long_help
    local i
    for i in {1..20}; do key Down; done
    expect "scrolling down reaches the last line" sees "$LAST_LINE"
    type_text q
    expect "q returns to the console" back_in_the_console
}

test_56x30_esc_closes_it() {
    open_long_help
    key Esc
    expect "Esc returns to the console" back_in_the_console
}

# A finger on a phone arrives as the wheel, a tap as a click.
test_56x30_the_wheel_scrolls_and_a_click_closes() {
    open_long_help
    local i
    for i in {1..8}; do send_bytes '\033[<65;20;10M'; sleep 0.1; done
    expect "the wheel reaches the last line" sees "$LAST_LINE"
    for i in {1..8}; do send_bytes '\033[<64;20;10M'; sleep 0.1; done
    expect "and the first line again" sees SWITCH
    click 20 10
    expect "a click returns to the console" back_in_the_console
}

cursor_and_mouse_are_back() { [ "$(pane_info 1 '#{cursor_flag}#{mouse_any_flag}')" = 10 ]; }
cursor_is_hidden() { [ "$(pane_info 1 '#{cursor_flag}')" = 0 ]; }

test_ctrl_c_in_console_help_gives_the_cursor_back() {
    local size
    for size in 80x24 56x30; do
        start_ptty "$size"
        run_here "bash $SRC/src/help-reference.sh"
        expect "$size: the help waits for a key" cursor_is_hidden
        send_bytes '\003'
        expect "$size: the cursor and the mouse are back" cursor_and_mouse_are_back
        stop_all
    done
}

test_40_columns_break_no_word() {
    open_help 40x50 "$LAST_LINE"
    local line
    for line in "consoles start when opened." "asleep" "lost SSH, closed laptop," \
        "server reboot: the consoles" "ptty doctor checks the setup"; do
        sees "$line" || fail "not on one line: $line"
    done
}

# Many servers have no locale. Bash then counted bytes, and the row with the arrows broke.
test_a_server_without_a_locale() {
    start_ptty 80x24
    inner set-environment -gu LC_ALL; inner set-environment -gu LANG; inner set-environment -gu LC_CTYPE
    inner set-environment -g LC_ALL C
    key C-F12
    expect "help opens" sees "$LAST_LINE"
    sees "previous, next awake    Ctrl+B R       reset this console" || fail "the row with the arrows is broken"
}
