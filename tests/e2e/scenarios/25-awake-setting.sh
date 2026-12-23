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
    for value in 10 1 '"7"' '6   # six' $'3\r'; do
        awake "$value"; setup; silent
        starts "$(tr -dc 0-9 <<< "$value")" "$value"
    done
}

test_other_ways_to_write_it() {
    install_files
    mkdir -p "$HOME/.config/ptty"
    echo 'export PTTY_AWAKE=2' > "$HOME/.config/ptty/config"
    setup; silent; starts 2 "2 after export"
    printf '\xEF\xBB\xBFPTTY_AWAKE=3\n' > "$HOME/.config/ptty/config"
    setup; silent; starts 3 "3 after a byte order mark"
}

test_a_file_that_cannot_be_read_is_named() {
    install_files
    mkdir -p "$HOME/.config/ptty/config"
    setup; says "Cannot read $HOME/.config/ptty/config. Starting 4 consoles."; starts 4 "(a folder)"
    rmdir "$HOME/.config/ptty/config"
    awake 9; chmod 000 "$HOME/.config/ptty/config"
    [ ! -r "$HOME/.config/ptty/config" ] || skip "root reads every file"
    setup; says "Cannot read"; starts 4 "(no permission)"
}

# The boot service ends the tmux server when setup.sh fails.
test_one_failed_console_does_not_fail_the_start() {
    install_files
    local real; real="$(command -v tmux)"
    # A terminal starts console-2 just before setup does; console-3 does not start.
    printf '#!/bin/bash\ncase "$*" in\n*new-session*console-2*) "%s" "$@" ;;\n*new-session*console-3*) exit 1 ;;\nesac\nexec "%s" "$@"\n' \
        "$real" "$real" > "$WORK/bin/tmux"
    chmod +x "$WORK/bin/tmux"
    setup
    says "Awake consoles: 1 2 4"
    printf '#!/bin/sh\nexit 1\n' > "$WORK/bin/tmux"
    if (setup) > /dev/null; then fail "setup.sh reports success with no console"; fi
    rm "$WORK/bin/tmux"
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
