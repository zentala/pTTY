#!/bin/bash
# 31. Uninstall takes nothing that is not from pTTY and says what is true

source "$HERE/home.sh"

sessions() { inner list-sessions -F '#{session_name}' 2>/dev/null | sort | paste -sd' '; }

# tmux takes console-1 for console-12 when it may.
test_only_the_ten_consoles_are_closed() {
    install "$SRC"
    inner kill-session -t =console-1
    inner new-session -d -s console-12 "sleep 1000"
    inner new-session -d -s console-7 "sleep 1000"
    uninstall
    [ "$(sessions)" = console-12 ] || fail "sessions left: $(sessions)"
    says "Consoles closed: 4"
}

test_from_inside_a_session_of_the_user() {
    install "$SRC"
    inner new-session -d -s work bash
    inner send-keys -t =work: "~/bin/uninstall-console > '$WORK/uninstall.log' 2>&1; touch '$WORK/done'" Enter
    expect "the uninstaller ends and its session lives" [ -e "$WORK/done" ]
    [ "$(sessions)" = work ] || fail "sessions left: $(sessions)"
}

test_consoles_on_another_server() {
    install "$SRC"
    touch "$DIR/.linger"; fake_loginctl
    mkdir "$WORK/other"
    TMUX_TMPDIR="$WORK/other" uninstall
    says "No console runs on this tmux server"
    not grep -q "Consoles closed" "$WORK/uninstall.log" || fail "it says that it closed consoles"
    [ "$(consoles)" = 4 ] || fail "$(consoles) consoles run"
    not grep -q disable-linger "$WORK/loginctl.log" || fail "without lingering these consoles end at logout"
}

test_commands_that_the_user_wrote_later() {
    mkdir "$HOME/bin"; echo "echo first" > "$HOME/bin/ptty"
    install "$SRC"
    rm "$HOME"/bin/{ptty,connect-console,uninstall-console}
    echo "echo mine" | tee "$HOME"/bin/{ptty,connect-console,uninstall-console} > /dev/null
    bash "$DIR/uninstall.sh" > "$WORK/uninstall.log" 2>&1 || fail "the uninstaller failed"
    local name
    for name in ptty connect-console uninstall-console; do
        [ "$(cat "$HOME/bin/$name")" = "echo mine" ] || fail "the user's $name is gone"
    done
    [ "$(cat "$HOME/bin/ptty.before-ptty")" = "echo first" ] || fail "the first own ptty is gone"
    says "~/bin/ptty.before-ptty"
}

test_changed_configs_in_backups() {
    install "$SRC"
    echo "set -g mouse off # mine" >> "$HOME/.tmux.conf"
    install "$SRC" --update; uninstall
    grep -q "# mine" "$HOME"/.tmux.conf.backup.* || fail "the changes are gone"
    says "a tmux config of pTTY with your changes"
}

test_changed_files() {
    local unit="$HOME/.config/systemd/user/tmux-console.service" file
    install "$SRC"
    mkdir -p "${unit%/*}"; cp "$DIR/tmux-console.service" "$unit"
    local files=("$DIR/popup.sh" "$DIR/lib/commands.sh" "$HOME/bin/uninstall-console" "$unit")
    for file in "${files[@]}"; do echo "# mine" >> "$file"; done
    uninstall
    for file in "${files[@]}"; do
        [ ! -e "$file" ] || fail "$file is still there"
        [ "$(tail -n 1 "$file".changed-*)" = "# mine" ] || fail "no copy of $file"
        says "~${file#"$HOME"} differs from what pTTY installed. "
    done
}

# 0.2.1 wrote its config through the link.
test_a_dotfiles_folder_after_v0_2_1() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    mkdir "$HOME/dotfiles"; echo "# mine" > "$HOME/dotfiles/tmux.conf"
    ln -s dotfiles/tmux.conf "$HOME/.tmux.conf"
    snapshot > "$WORK/before"
    install "$OLD"
    cp "$HOME/dotfiles/tmux.conf" "$WORK/written"
    install "$SRC" --update
    cmp "$WORK/written" "$HOME/dotfiles/tmux.conf" || fail "the upgrade changed the file in the dotfiles folder"
    uninstall
    same_as_before
}

# The user wrote into the config that 0.2.1 had put into the dotfiles.
test_lines_in_a_dotfile_that_v0_2_1_overwrote() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    mkdir "$HOME/dotfiles"; echo "# mine" > "$HOME/dotfiles/tmux.conf"
    ln -s dotfiles/tmux.conf "$HOME/.tmux.conf"
    install "$OLD"
    echo "set -g @mine precious" >> "$HOME/.tmux.conf"
    install "$SRC" --update; uninstall
    grep -q precious "$HOME"/.tmux.conf.backup.* || fail "the user's line is gone"
    [ -L "$HOME/.tmux.conf" ] && [ "$(cat "$HOME/dotfiles/tmux.conf")" = "# mine" ] || fail "the dotfile did not come back"
    says "a tmux config of pTTY with your changes"
}

test_a_link_without_an_older_config_stays() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    mkdir "$HOME/dotfiles"; ln -s dotfiles/tmux.conf "$HOME/.tmux.conf"
    install "$OLD"; install "$SRC" --update; uninstall
    [ -L "$HOME/.tmux.conf" ] || fail "the user's link is gone"
    says "~/.tmux.conf   your link"
}

test_a_second_uninstall_activates_no_backup() {
    echo "# long ago" > "$HOME/.tmux.conf.backup.20250101_000000"
    install "$SRC"; uninstall
    bash "$SRC/src/uninstall.sh" > "$WORK/uninstall.log" 2>&1 || fail "the second uninstall failed"
    [ ! -e "$HOME/.tmux.conf" ] || fail "an old backup is the config now"
}

test_start_files_without_content() {
    : > "$HOME/.bashrc"
    snapshot > "$WORK/before"
    install "$SRC"; uninstall
    same_as_before
}

test_a_start_file_that_became_a_link() {
    install "$SRC"
    mkdir "$HOME/dotfiles"; mv "$HOME/.bashrc" "$HOME/dotfiles/bashrc"
    ln -s dotfiles/bashrc "$HOME/.bashrc"
    uninstall
    [ -L "$HOME/.bashrc" ] || fail "the user's link is gone"
}

test_a_list_that_leads_out_of_the_folder() {
    install "$SRC"
    echo "keep" | tee "$HOME/one" > "$HOME/two"
    printf '0  ../one\n0  lib/../../two\n' >> "$DIR/.files"
    uninstall
    [ -e "$HOME/one" ] && [ -e "$HOME/two" ] || fail "it deleted a file outside its folder"
}

# The tests have no systemd: this only writes down what it was asked.
fake_loginctl() {
    printf '#!/bin/bash\necho "$*" >> "%s"\n' "$WORK/loginctl.log" > "$WORK/bin/loginctl"
    : > "$WORK/loginctl.log"
}
test_lingering_goes_off_when_ptty_switched_it_on() {
    install "$SRC"; fake_loginctl; touch "$DIR/.linger"; uninstall
    grep -q disable-linger "$WORK/loginctl.log" || fail "lingering is still on"
}
test_lingering_that_ptty_did_not_switch_on_stays() {
    install "$SRC"; fake_loginctl; uninstall
    not grep -q disable-linger "$WORK/loginctl.log" || fail "it switched lingering off"
}
test_lingering_stays_when_something_needs_it() {
    install "$SRC"; fake_loginctl; touch "$DIR/.linger"
    inner new-session -d -s work "sleep 1000"
    uninstall
    not grep -q disable-linger "$WORK/loginctl.log" || fail "the user's session ends at logout"
    says "sudo loginctl disable-linger"
}
