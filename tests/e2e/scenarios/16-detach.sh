#!/bin/bash
# 16. A program outlives the terminal that started it

start_counter() {
    start_ptty
    run_here 'i=0; while :; do i=$((i + 1)); echo tick-$i; sleep 0.1; done'
    expect "the counter runs" sees tick-3
}
last_tick() { pane 1 | grep -o '^tick-[0-9]*' | tail -1 | cut -d- -f2; }
counted_past() { [ "$(last_tick)" -gt "$1" ]; }
no_terminals() { [ -z "$(inner list-clients)" ]; }

check_survival() {
    expect "no terminal is attached" no_terminals
    local left_at; left_at=$(last_tick)
    expect "it counts with no terminal attached" counted_past $((left_at + 5))
    attach again 120x30 1
    pane_has 1 "tick-$((left_at + 3))" || fail "output from the time away is missing"
    expect "the screen shows it running" sees "tick-$(($(last_tick) + 2))"
}

test_detach_and_attach() {
    start_counter
    key Prefix; type_text d
    expect "the terminal is detached" detached
    check_survival
}

test_lost_connection() {
    start_counter
    outer new-session -d -s keep-outer-alive
    outer kill-session -t =a
    check_survival
}
