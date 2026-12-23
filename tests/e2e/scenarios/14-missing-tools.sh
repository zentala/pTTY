#!/bin/bash
# 14. Without fzf or gum pTTY explains itself or falls back

test_no_fzf_is_explained() {
    hide_commands fzf
    start_ptty
    key C-F11
    expect "the manager names what is missing" sees "needs fzf"
    expect "and how to get it" sees "install fzf"
    type_text x
    expect "any key closes it" not sees "needs fzf"
}

test_no_gum_still_asks() {
    hide_commands gum
    start_ptty
    key Prefix; type_text R
    expect "the question appears" sees "Reset? [y/N]"
    type_text n
    expect "n closes it" not sees "Reset? [y/N]"
    on_console 1 || fail "the terminal left console-1"
}
