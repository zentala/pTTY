#!/bin/bash
# 2. Every console key lands in the right console

test_ctrl_f1_to_f10() {
    start_ptty
    local n
    for n in 2 3 4 5 6 7 8 9 10 1; do
        key "C-F$n"
        expect "Ctrl+F$n opens console-$n" on_console "$n"
    done
}

test_prefix_1_to_0() {
    start_ptty
    local n
    for n in 2 3 4 5 6 7 8 9 10 1; do
        key Prefix; type_text "$((n % 10))"
        expect "prefix $((n % 10)) opens console-$n" on_console "$n"
    done
}
