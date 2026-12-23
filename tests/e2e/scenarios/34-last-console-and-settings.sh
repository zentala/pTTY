#!/bin/bash
# 34. `ptty` opens the last console used, `ptty set` changes the settings

PTTY="$HOME/.tmux-persistent-console/ptty"
CONFIG="$HOME/.config/ptty/config"
in_pty() { open_terminal "$1" 100x30 "env -u TMUX bash $PTTY"; }

test_ptty_opens_the_last_console() {
    INNER=default
    install_files
    in_pty first
    expect "console-1 when none was used before" on_console 1
    sleep 1   # tmux notes the time in seconds
    key C-F7
    expect "console-7 is open" on_console 7
    key Prefix; type_text d
    expect "the terminal is free" detached
    in_pty second
    expect "it comes back to console-7" on_console 7
    inner kill-session -t =console-7
    in_pty third
    expect "a closed one does not count" on_console 1
}

test_set_keeps_the_other_lines() {
    install_files
    mkdir -p "${CONFIG%/*}"
    printf '# mine\nexport PTTY_AWAKE = "2" # two\nOTHER=x\n' > "$CONFIG"
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" bash "$PTTY" set awake 6 > "$WORK/said" || fail "it failed: $(cat "$WORK/said")"
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" bash "$PTTY" set icons on > /dev/null || fail "it failed"
    [ "$(cat "$CONFIG")" = $'# mine\nPTTY_AWAKE=6\nOTHER=x\nPTTY_ICONS=on' ] || fail "the config is: $(cat "$CONFIG")"
    console_exists 6 || fail "console-6 did not start: $(cat "$WORK/said")"
    not console_exists 7 || fail "console-7 started too"
    [ "$(bash "$PTTY" set | awk 'NF && NR < 4 { printf "%s=%s ", $1, $2 }')" = "login=off icons=on awake=6 " ] ||
        fail "it shows: $(bash "$PTTY" set)"
}

test_a_file_that_cannot_be_written() {
    [ "$(id -u)" != 0 ] || skip "root writes every file"
    install_files
    mkdir -p "${CONFIG%/*}"; echo "PTTY_AWAKE=2" > "$CONFIG"; chmod 400 "$CONFIG"
    cp "$HOME/.bash_profile" "$WORK/before"
    not bash "$PTTY" set login on > "$WORK/said" 2>&1 || fail "it reports success"
    grep -qF "cannot write $CONFIG. Nothing has changed." "$WORK/said" || fail "it says: $(cat "$WORK/said")"
    cmp "$WORK/before" "$HOME/.bash_profile" || fail "it changed .bash_profile"
    chmod 600 "$CONFIG"; chmod 400 "$HOME/.bash_profile"
    not bash "$PTTY" set login on > "$WORK/said" 2>&1 || fail "it reports success without its lines in .bash_profile"
    grep -qF "Could not change $HOME/.bash_profile. Add these lines yourself" "$WORK/said" || fail "it says: $(cat "$WORK/said")"
}
