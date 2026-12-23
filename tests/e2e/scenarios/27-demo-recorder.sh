#!/bin/bash
# 27. The demo recorder leaves the user's own tmux server alone

# One case, because the recorder and the default socket have fixed places in /tmp.
# In a container only: with a broken recorder this ends the real default server.
decoy() { env -u TMUX_TMPDIR tmux "$@"; }
recorder() { (unset TMUX_TMPDIR; . "$SRC/tools/demo/record.sh" "$WORK/out" && "$@") > "$WORK/said" 2>&1; }

test_the_default_server_survives() {
    [ -e /.dockerenv ] || skip "runs only in a container"
    decoy new-session -d -s decoy

    recorder prepare || fail "prepare failed: $(cat "$WORK/said")"
    decoy has-session -t decoy || fail "the first run ended the default server"

    recorder in_demo tmux new-session -d -s demo || fail "the demo server did not start"
    decoy has-session -t =demo 2>/dev/null && fail "the demo runs on the default server"
    recorder stop_demo || fail "it cannot stop its own server"
    decoy has-session -t decoy || fail "stopping the demo ended the default server"
    recorder prepare || fail "the second prepare failed: $(cat "$WORK/said")"

    rm -rf /tmp/ptty-demo/tmux
    recorder in_demo tmux kill-server && fail "it ran tmux without its own folder"
    recorder stop_demo || fail "it cannot clean up a stopped run"
    [ ! -e /tmp/ptty-demo ] || fail "the demo folder is still there"

    mkdir /tmp/ptty-demo && touch /tmp/ptty-demo/keep
    recorder prepare && fail "it took over a folder it did not make"
    [ -e /tmp/ptty-demo/keep ] || fail "it deleted a folder it did not make"
    rm -r /tmp/ptty-demo
    mkdir "$WORK/planted" && touch "$WORK/planted/.made-by-record.sh" && ln -s "$WORK/planted" /tmp/ptty-demo
    recorder prepare && fail "it followed a link"
    rm /tmp/ptty-demo

    decoy has-session -t decoy || fail "the default server is gone"
    decoy kill-server
}
