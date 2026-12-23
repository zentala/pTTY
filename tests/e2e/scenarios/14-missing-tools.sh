#!/bin/bash
# 14. Without fzf the manager explains itself

test_no_fzf_is_explained() {
    hide_commands fzf
    start_ptty
    key C-F11
    expect "the manager names what is missing" sees "needs fzf"
    expect "and how to get it" sees "install fzf"
    type_text x
    expect "any key closes it" not sees "needs fzf"
}
