#!/bin/bash
# 12. Ctrl+Alt+R repairs the screen without typing into the program

test_types_nothing_into_the_program() {
    start_ptty
    run_here "cat -v"
    expect "cat runs" running 1 cat
    type_text abc
    expect "the text is on the screen" sees abc
    key C-M-r
    key Enter
    # cat -v prints back all it received. ^L is the byte that asks for a redraw.
    expect "the program got ^L and nothing else" sees 'abc^L'
    holds "no command was typed" not pane_has 1 clear
    running 1 cat || fail "the program stopped"
}

test_repairs_a_garbled_screen() {
    start_ptty
    run_here "printf '\\033(0'; echo gar''ble"
    run_here "echo still''-garbled"
    holds "letters turned into line drawing" not sees still-garbled
    key C-M-r
    run_here "echo read''able"
    expect "letters are letters again" sees readable
}
