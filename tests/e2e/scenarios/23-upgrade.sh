#!/bin/bash
# 23. Installing over a running tmux keeps its programs and brings the new version

INNER=default   # the socket install.sh uses, in the private TMUX_TMPDIR of this case
DIR="$HOME/.tmux-persistent-console"

processes() { inner list-panes -a -F '#{session_name} #{pane_pid} #{pane_current_command}' | grep "^$1"; }
keeps() { diff <(echo "$2") <(processes "$1") || fail "the installer touched a running program, see above"; }
manager_key_works() { grep -q 'C-F11 .*popup.sh manager' <<< "$(inner list-keys)"; }

test_a_running_server_gets_the_config() {
    inner -f /dev/null new-session -d -s work "sleep 1000"
    expect "the program runs" eval 'processes work | grep -q "sleep$"'
    local before; before="$(processes work)"
    install "$SRC"
    manager_key_works || fail "Ctrl+F11 is not bound"
    grep -q @ptty_tab <<< "$(inner show-options -g status-left)" || fail "the old status bar is still there"
    keeps work "$before"
}

test_update_replaces_the_files() {
    install "$SRC"
    run_in 3 "sleep 3000"
    expect "console-3 is busy" running 3 sleep
    local before; before="$(processes console-)"
    echo "# an old version" > "$DIR/popup.sh"
    echo "# not in this release" > "$DIR/status-bar-legacy.sh"
    inner unbind-key -n C-F11
    install "$SRC" --update
    grep -q "Update complete" "$WORK/install.log" || fail "it does not call itself an update"
    cmp "$SRC/src/popup.sh" "$DIR/popup.sh" || fail "popup.sh is still the old one"
    [ ! -e "$DIR/status-bar-legacy.sh" ] || fail "a script of an older release is still there"
    compgen -G "$DIR/.trash-*/status-bar-legacy.sh" > /dev/null || fail "the old script was deleted, not set aside"
    manager_key_works || fail "the running server still has the old keys"
    keeps console- "$before"
}

later_than() { [ "$(date +%s)" -gt "$1" ]; }

test_the_users_own_tmux_conf_is_kept() {
    echo "set -g status-keys vi # mine" > "$HOME/.tmux.conf"
    cp "$HOME/.tmux.conf" "$WORK/mine"
    install "$SRC"
    # A backup is named after the second it was made in.
    expect "the clock moves on" later_than "$(date +%s)"
    install "$SRC" --update
    local file
    for file in "$HOME"/.tmux.conf.backup*; do cmp -s "$WORK/mine" "$file" && return; done
    fail "no backup holds the user's own config: $(ls -A "$HOME")"
}

settings() { tmux -L "$1" show-options -s; tmux -L "$1" show-options -g; tmux -L "$1" show-options -gw; tmux -L "$1" list-keys; }

test_from_v0_2_1_with_programs_running() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    touch "$HOME/.bashrc"
    install "$OLD"
    attach a 120x30
    run_in 3 "sleep 3000"
    expect "console-3 is busy" running 3 sleep
    inner send-keys -t =console-4: -l "half a prompt"
    expect "console-4 has text nobody sent yet" pane_has 4 "half a prompt"
    local before; before="$(processes console-)"
    key C-F12
    expect "the terminal shows the old help" eval '[ "$(client_session)" = help ]'

    install "$SRC" --update
    keeps console- "$before"   # all ten, although a new install starts four
    pane_has 4 "half a prompt" || fail "the text in console-4 is gone"
    expect "the terminal is back in console-1" on_console 1
    expect "the new bar marks F1" tab_current F1
    key C-F3
    expect "Ctrl+F3 opens console-3" on_console 3
    key C-F11
    expect "the new manager opens" sees "Enter open"
    [ "$(grep -c '>>> pTTY >>>' "$HOME/.bashrc")" = 1 ] || fail "the pTTY block is in .bashrc twice"
    tmux -L fresh new-session -d
    diff <(settings fresh) <(settings default) || fail "settings of v0.2.1 are left on the server, see above"
}
