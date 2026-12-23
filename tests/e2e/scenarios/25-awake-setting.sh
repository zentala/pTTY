#!/bin/bash
# 25. PTTY_AWAKE decides how many consoles start, and never stops one

setup() {
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" \
        bash "$HOME/.tmux-persistent-console/setup.sh" > "$WORK/setup.log" 2>&1 || fail "setup.sh failed"
}
names() { inner list-sessions -F '#{session_name}' | sort -V | paste -sd' '; }
first() { printf 'console-%s\n' {1..10} | head -n "$1" | paste -sd' '; }
starts() { # <consoles> <what the user wrote>
    [ "$(names)" = "$(first "$1")" ] || fail "PTTY_AWAKE=$2 started: $(names)"
    inner kill-server
}
says() { grep -qF "$1" "$WORK/setup.log" || { cat "$WORK/setup.log"; fail "setup.sh does not say: $1"; }; }
silent() { not grep -q PTTY_AWAKE "$WORK/setup.log" || { cat "$WORK/setup.log"; fail "setup.sh complains"; }; }

test_a_number_from_1_to_10() {
    install_files
    local value
    for value in 10 1 '"7"' '6   # six'; do
        awake "$value"; setup; silent
        starts "$(tr -dc 0-9 <<< "$value")" "$value"
    done
}

test_nothing_set_means_four() {
    install_files
    setup; silent; starts 4 "(no file)"
    awake ""; setup; silent; starts 4 ""
}

test_a_bad_value_means_four_and_is_named() {
    install_files
    local value
    for value in 0 11 ten -3 '4 5' '$(touch ~/PWNED)' 'x[$(touch ~/PWNED)]'; do
        awake "$value"; setup
        says "It must be a number from 1 to 10. Using 4."
        starts 4 "$value"
    done
    [ ! -e "$HOME/PWNED" ] || fail "the config file was run"
}

test_a_running_server_keeps_its_consoles() {
    awake 10
    start_ptty
    run_in 9 "sleep 1000"; expect "console-9 is busy" running 9 sleep
    local before; before="$(inner list-panes -a -F '#{session_name} #{pane_pid}')"
    awake 2; setup
    says "Awake consoles: 1 2 3 4 5 6 7 8 9 10"
    [ "$(inner list-panes -a -F '#{session_name} #{pane_pid}')" = "$before" ] || fail "setup.sh touched a running console"
}

test_the_installer_passes_the_complaint_on() {
    awake lots
    install "$SRC"
    cp "$WORK/install.log" "$WORK/setup.log"
    says "is lots. It must be a number from 1 to 10. Using 4."
    says "Asleep: 5 6 7 8 9 10. Press the key of one"
}
