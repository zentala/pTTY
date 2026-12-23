#!/bin/bash
# 3. Ctrl+arrows follow the order of the tabs and wrap around

test_ctrl_right() {
    start_ptty
    local n
    for n in 2 3 4 5 6 7 8 9 10 1; do
        key C-Right
        expect "Ctrl+Right moves on to console-$n" on_console "$n"
    done
}

test_ctrl_left() {
    start_ptty
    local n
    for n in 10 9 8 7 6 5 4 3 2 1; do
        key C-Left
        expect "Ctrl+Left moves back to console-$n" on_console "$n"
    done
}
