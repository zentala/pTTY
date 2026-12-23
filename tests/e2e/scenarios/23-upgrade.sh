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
    mkdir -p "$DIR/tui" "$DIR/.trash-20260817_120000"
    echo "# of an older version" | tee "$DIR/status-bar-legacy.sh" "$DIR/tui/tui-core.sh" > "$DIR/.trash-20260817_120000/theme-config.sh"
    mkdir "$DIR/.trash-20260818_120000"
    echo "# the user's" | tee "$DIR/mine.sh" > "$DIR/.trash-20260818_120000/mine.sh"
    inner unbind-key -n C-F11
    install "$SRC" --update
    grep -q "Update complete" "$WORK/install.log" || fail "it does not call itself an update"
    cmp "$SRC/src/popup.sh" "$DIR/popup.sh" || fail "popup.sh is still the old one"
    [ ! -e "$DIR/status-bar-legacy.sh" ] && [ ! -e "$DIR/tui" ] || fail "a script of an older release is still there"
    [ ! -e "$DIR/.trash-20260817_120000" ] || fail "the folder with old scripts is still there"
    [ -e "$DIR/mine.sh" ] && [ -e "$DIR/.trash-20260818_120000/mine.sh" ] || fail "it took a file that is not from pTTY"
    manager_key_works || fail "the running server still has the old keys"
    keeps console- "$before"
}

test_an_upgrade_keeps_one_copy_of_the_users_config() {
    echo "set -g status-keys vi # mine" > "$HOME/.tmux.conf"
    cp "$HOME/.tmux.conf" "$WORK/mine"
    install "$SRC"; install "$SRC" --update; install "$SRC" --update
    local backups=("$HOME"/.tmux.conf.backup.*)
    [ "${#backups[@]}" = 1 ] || fail "there are ${#backups[@]} backups: ${backups[*]}"
    cmp "$WORK/mine" "${backups[0]}" || fail "the backup is not the user's config"
}

# Somebody's config may be a link into a folder with dotfiles.
test_a_linked_config_is_not_written_through() {
    mkdir "$HOME/dotfiles"; echo "# mine" > "$HOME/dotfiles/tmux.conf"
    ln -s dotfiles/tmux.conf "$HOME/.tmux.conf"
    install "$SRC"
    [ "$(cat "$HOME/dotfiles/tmux.conf")" = "# mine" ] || fail "the file in the dotfiles folder was overwritten"
}

test_a_link_whose_file_names_ptty_is_not_written_through() {
    mkdir "$HOME/dotfiles"
    echo "source-file ~/.tmux-persistent-console/status-format-v4.tmux" > "$HOME/dotfiles/tmux.conf"
    ln -s dotfiles/tmux.conf "$HOME/.tmux.conf"
    cp "$HOME/dotfiles/tmux.conf" "$WORK/mine"
    install "$SRC"; install "$SRC" --update
    cmp "$WORK/mine" "$HOME/dotfiles/tmux.conf" || fail "the file in the dotfiles folder was overwritten"
}

test_a_read_only_config() {
    install "$SRC"
    echo "# old" >> "$HOME/.tmux.conf"; chmod 400 "$HOME/.tmux.conf"
    install "$SRC" --update
    tail -n +2 "$HOME/.tmux.conf" | cmp - "$SRC/src/tmux.conf" || fail "the config is still the old one"
}

test_changes_to_the_files_of_ptty_are_kept() {
    local unit="$HOME/.config/systemd/user/tmux-console.service" file
    install "$SRC"
    mkdir -p "${unit%/*}"; cp "$DIR/tmux-console.service" "$unit"
    for file in "$DIR/popup.sh" "$DIR/lib/rc-files.sh" "$HOME/bin/ptty" "$unit"; do echo "# mine" >> "$file"; done
    install "$SRC" --update
    for file in "$DIR/popup.sh" "$DIR/lib/rc-files.sh" "$HOME/bin/ptty" "$unit"; do
        [ "$(tail -n 1 "$file".changed-*)" = "# mine" ] || fail "no copy of $file"
        grep -qF "You have changed ~${file#"$HOME"}. " "$WORK/install.log" || fail "it does not name $file"
    done
    cmp "$SRC/src/popup.sh" "$DIR/popup.sh" || fail "popup.sh is not the one of this version"
    [ "$(find "$HOME" -name '*.changed-*' | wc -l)" = 4 ] || fail "copies: $(find "$HOME" -name '*.changed-*')"
}

test_changes_to_the_ptty_config_are_kept() {
    install "$SRC"
    echo "set -g mouse off # mine" >> "$HOME/.tmux.conf"
    install "$SRC" --update
    grep -q "# mine" "$HOME"/.tmux.conf.backup.* || fail "the changes are gone"
    grep -q "You have changed ~/.tmux.conf" "$WORK/install.log" || fail "it does not say so"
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

test_from_v0_2_1_with_a_program_next_to_the_help() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    install "$OLD"
    attach a 120x30
    key C-F12
    expect "the terminal shows the old help" eval '[ "$(client_session)" = help ]'
    key Prefix; type_text c
    run_here "sleep 3000"
    expect "the program runs there" eval 'processes help | grep -q "sleep$"'
    install "$SRC" --update
    processes help | grep -q "sleep$" || fail "the upgrade ended the user's program"
    [ "$(client_session)" = help ] || fail "the terminal was moved away from it"
    [ "$(inner list-panes -s -t =help: | wc -l)" = 1 ] || fail "the old help still runs"
}
