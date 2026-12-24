#!/bin/bash
# 8. The status bar takes clicks, the wheel scrolls

start_with_mouse() {
    tmux_at_least 3.4 || skip "clicks on tabs need tmux 3.4"
    start_ptty 213x50
    expect "the bar is complete" bar_has "F12"
}

test_click_on_a_tab_opens_it() {
    start_with_mouse
    click_text " F3 "
    expect "a click on F3 opens console-3" on_console 3
    click_text " F10 "
    expect "a click on F10 opens console-10" on_console 10
}

test_click_on_f11_opens_the_manager() {
    start_with_mouse
    click_text "F11"
    expect "the manager opens" sees "Enter open"
}

test_click_on_f12_opens_help() {
    start_with_mouse
    click_text "F12"
    expect "help opens" sees SWITCH
}

open_tab_menu() {
    start_with_mouse
    click_text " F3 " right
    expect "the menu names the console" sees " console-3 "
    expect "the menu is complete" sees "All consoles"
}

test_menu_opens_the_console() {
    open_tab_menu
    click_text "Open"
    expect "Open goes to console-3" on_console 3
}

test_menu_resets_the_console() {
    open_tab_menu
    click_text "Reset..."
    expect "the question names F3" sees "Reset console F3"
}

test_menu_opens_the_manager() {
    open_tab_menu
    click_text "All consoles"
    expect "the manager opens" sees "Enter open"
}

# wheel <up|down> <notches>, over the middle of the screen
wheel() {
    local button=64 i; [ "$1" = down ] && button=65
    for ((i = 0; i < $2; i++)); do send_bytes "\\033[<$button;40;12M"; done
}

test_wheel_scrolls_back_and_returns() {
    start_ptty 120x30
    run_here "seq 1001 1200"
    # Not 1200: the command itself has that number.
    expect "the output arrived" sees 1199
    expect "older output is off the screen" not sees 1130
    wheel up 12
    expect "the wheel brings back older output" sees 1130
    wheel down 20
    expect "the wheel returns to the newest output" sees 1199
    run_here 'echo typed-$((40 + 2))'
    expect "at the bottom the console takes input again" sees typed-42
}
