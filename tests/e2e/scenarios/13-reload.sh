#!/bin/bash
# 13. Loading the config again changes nothing

all_settings() {
    inner show-options -s; inner show-options -g; inner show-options -gw; inner list-keys
}

test_five_reloads_change_no_option() {
    start_ptty
    local before after i
    before="$(all_settings)"
    for i in {1..5}; do inner source-file "$HOME/.tmux.conf" || fail "reload $i failed"; done
    after="$(all_settings)"
    diff <(echo "$before") <(echo "$after") || fail "reloading changed the settings above"
}

test_loads_without_errors() {
    start_ptty
    local errors; errors="$(inner source-file "$HOME/.tmux.conf" 2>&1)"
    [ -z "$errors" ] || fail "tmux complains: $errors"
}
