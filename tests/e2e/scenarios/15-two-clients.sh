#!/bin/bash
# 15. A popup opens only on the terminal that asked for it

two_terminals() {
    start_ptty 120x30
    attach b 100x28 2
    expect "terminal b shows console-2" on_console 2
}

only_on_b() {
    expect "it opens on terminal b" sees "$1"
    CLIENT=a
    holds "terminal a shows no popup" not sees "$1"
    on_console 1 || fail "terminal a was moved"
}

test_manager() { two_terminals; key C-F11; only_on_b "Enter open"; }
test_help()    { two_terminals; key C-F12; only_on_b "SWITCH"; }
test_reset()   { two_terminals; key Prefix; type_text R; only_on_b "starts a new shell"; }

test_same_console_on_both() {
    two_terminals
    key C-F1
    expect "terminal b shows console-1" on_console 1
    key C-F11
    only_on_b "Enter open"
}
