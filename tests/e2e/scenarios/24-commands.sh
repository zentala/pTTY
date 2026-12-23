#!/bin/bash
# 24. The commands in ~/bin: connect-console and ptty-doctor

INNER=default   # the socket install.sh uses, in the private TMUX_TMPDIR of this case

choose() {
    # Without TMUX, which names the server that plays the terminal.
    open_terminal a 120x30 "env -u TMUX -u TMUX_PANE $HOME/bin/connect-console"
    expect "it asks for a number" sees "Enter console number"
    run_here "$1"
}

test_connect_console_opens_the_chosen_one() {
    install "$SRC"
    choose 3
    expect "the terminal shows console-3" on_console 3
}

test_connect_console_starts_a_closed_console_1() {
    install "$SRC"
    inner kill-session -t =console-1
    choose 1
    expect "it starts console-1 and does not take console-10" on_console 1
}

test_connect_console_refuses_other_numbers() {
    install "$SRC"
    choose 11
    expect "it says so" sees "Invalid choice"
    not attached || fail "it opened $(client_session)"
}

doctor() { "$HOME/bin/ptty-doctor" > "$WORK/doctor.log" 2>&1; }
doctor_finds() {
    not doctor || fail "ptty-doctor calls this healthy: $1"
    grep -qF "$1" "$WORK/doctor.log" || { cat "$WORK/doctor.log"; fail "ptty-doctor does not say: $1"; }
}

test_ptty_doctor_tells_healthy_from_broken() {
    cp "$WORK/bin/sudo" "$WORK/bin/ssh"   # the doctor looks for ssh, the test images have none
    local bar="$HOME/.tmux-persistent-console/status-format-v4.tmux"
    install "$SRC"
    doctor || { cat "$WORK/doctor.log"; fail "a fresh install is called broken"; }
    mv "$bar" "$WORK/bar"
    doctor_finds "status-format-v4.tmux missing"
    mv "$WORK/bar" "$bar"
    inner kill-server
    doctor_finds "no console-* sessions found"
}
