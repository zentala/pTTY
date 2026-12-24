#!/bin/bash
# 30. Uninstall gives the home directory back as it was

source "$HERE/home.sh"

user_home() {
    printf 'alias ll="ls -l"\nexport EDITOR=vi\n' > "$HOME/.bashrc"
    echo "set -g status-keys vi # mine" > "$HOME/.tmux.conf"
    mkdir "$HOME/bin"
    echo "echo mine" > "$HOME/bin/mytool"; chmod +x "$HOME/bin/mytool"
}

test_a_home_with_own_files_is_as_it_was() {
    user_home
    snapshot > "$WORK/before"
    install "$SRC"; install "$SRC" --update; uninstall
    same_as_before
    [ "$(consoles)" = 0 ] || fail "consoles are still running"
}

test_ptty_uninstall_does_the_same() {
    UNINSTALL="ptty uninstall --yes"
    user_home
    echo "echo my own" > "$HOME/bin/ptty"
    snapshot > "$WORK/before"
    install "$SRC"
    local command
    for command in "ptty uninstall" "ptty uninstall --help" "uninstall-console --help"; do
        # shellcheck disable=SC2086
        "$HOME"/bin/$command > "$WORK/uninstall.log" 2>&1
        [ $? = 2 ] || fail "$command did not end with 2"
        says "Nothing is removed"
        [ "$(consoles)" = 4 ] || fail "$command closed consoles"
    done
    uninstall
    says "pTTY is removed"
    same_as_before
    [ "$(consoles)" = 0 ] || fail "consoles are still running"
}

# As when the connection drops: nobody reads the output any more.
test_it_goes_on_when_its_output_closes() {
    user_home
    snapshot > "$WORK/before"
    install "$SRC"
    "$HOME/bin/ptty" uninstall --yes 2> /dev/null | head -1 > "$WORK/uninstall.log"
    same_as_before
    [ "$(consoles)" = 0 ] || fail "consoles are still running"
}

test_an_empty_home_is_as_it_was() {
    snapshot > "$WORK/before"
    install "$SRC"; uninstall
    same_as_before
}

test_links_to_dotfiles_come_back() {
    mkdir "$HOME/dotfiles"
    echo "# mine" | tee "$HOME/dotfiles/tmux.conf" > "$HOME/dotfiles/bashrc"
    ln -s dotfiles/tmux.conf "$HOME/.tmux.conf"
    ln -s dotfiles/bashrc "$HOME/.bashrc"
    snapshot > "$WORK/before"
    install "$SRC"; install "$SRC"; uninstall
    same_as_before
}

# 0.2.1 copied the config on every upgrade, its own config too.
test_after_upgrades_from_v0_2_1() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    user_home
    mkdir "$HOME/.config"
    snapshot > "$WORK/before"
    install "$OLD"
    wait_a_second
    install "$OLD"
    [ "$(ls -d "$HOME"/.tmux.conf.backup.* | wc -l)" = 2 ] || fail "0.2.1 left other backups than expected"
    install "$SRC" --update; uninstall
    # 0.2.1 put an empty line above its lines in .bashrc.
    sed -i '${/^$/d}' "$HOME/.bashrc"
    same_as_before
}

test_the_line_that_keeps_exit_safe_goes_too() {
    user_home
    echo 'export EDITOR=vi' > "$HOME/.bash_profile"
    snapshot > "$WORK/before"
    install "$SRC"
    grep -q '^# >>> pTTY shell >>>$' "$HOME/.bash_profile" || fail "no line in .bash_profile"
    uninstall
    same_as_before
}

test_changes_to_the_ptty_config_are_kept() {
    user_home
    install "$SRC"
    echo "set -g mouse off # my change" >> "$HOME/.tmux.conf"
    uninstall
    grep -q "status-keys vi" "$HOME/.tmux.conf" || fail "the own config did not come back"
    grep -q "# my change" "$HOME"/.tmux.conf.backup.* || fail "the change is gone"
    says "a tmux config of pTTY with your changes"
}

test_a_config_written_after_the_install_stays() {
    user_home
    install "$SRC"
    echo "# newer" > "$HOME/.tmux.conf"
    uninstall
    [ "$(cat "$HOME/.tmux.conf")" = "# newer" ] || fail "it replaced a config that is not from pTTY"
    grep -q "status-keys vi" "$HOME"/.tmux.conf.backup.* || fail "the older config is gone"
    says "another tmux config of yours"
}

# What the user had when pTTY took its place, not the first config ever seen.
test_the_newest_own_config_comes_back() {
    user_home
    install "$SRC"
    echo "# newer" > "$HOME/.tmux.conf"
    install "$SRC"; uninstall
    [ "$(cat "$HOME/.tmux.conf")" = "# newer" ] || fail "it brought back: $(cat "$HOME/.tmux.conf")"
    grep -q "status-keys vi" "$HOME"/.tmux.conf.backup.* || fail "the older config is gone"
    says "another tmux config of yours"
}

test_the_newest_own_config_comes_back_after_v0_2_1() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    user_home
    install "$OLD"; uninstall
    echo "# newer" > "$HOME/.tmux.conf"
    wait_a_second
    install "$OLD"; install "$SRC"; uninstall
    [ "$(cat "$HOME/.tmux.conf")" = "# newer" ] || fail "it brought back: $(cat "$HOME/.tmux.conf")"
    grep -q "status-keys vi" "$HOME"/.tmux.conf.backup.* || fail "the older config is gone"
    says "another tmux config of yours"
}

test_an_old_backup_does_not_become_the_config() {
    echo "# long ago" > "$HOME/.tmux.conf.backup.20250101_000000"
    snapshot > "$WORK/before"
    install "$SRC"; uninstall
    same_as_before
}

test_files_and_settings_of_the_user_stay() {
    install "$SRC"
    echo "keep me" > "$DIR/notes.txt"
    awake 6
    uninstall
    [ "$(cd "$HOME" && find . -type f | sort | paste -sd' ')" = "./.config/ptty/config ./.tmux-persistent-console/notes.txt" ] ||
        fail "left: $(cd "$HOME" && find . -type f)"
    says "~/.config/ptty/config"
    says "notes.txt"
}

# Somebody may have a ptty command already: a script, or a link to one.
test_the_users_own_commands_come_back() {
    user_home
    mkdir "$HOME/mine"
    echo '# calls ~/.tmux-persistent-console/ptty' > "$HOME/mine/ptty"
    ln -s "$HOME/mine/ptty" "$HOME/bin/ptty"
    echo "echo my help" > "$HOME/bin/console-help"
    snapshot > "$WORK/before"
    install "$SRC"
    [ -x "$HOME/bin/console-help" ] || fail "console-help is not the one of pTTY"
    uninstall
    same_as_before
}

test_a_second_own_ptty_is_kept_too() {
    mkdir "$HOME/bin"; echo "echo first" > "$HOME/bin/ptty"
    install "$SRC"
    echo "echo second" > "$HOME/bin/ptty"
    install "$SRC"; uninstall
    [ "$(cat "$HOME/bin/ptty")" = "echo first" ] || fail "the first own ptty did not come back"
    grep -qx "echo second" "$HOME"/bin/ptty.before-ptty-* || fail "the second own ptty is gone"
    says "ptty.before-ptty-"
}

test_from_inside_a_console() { ends_its_own_console "~/bin/uninstall-console"; }
test_ptty_uninstall_from_inside_a_console() { ends_its_own_console "ptty uninstall --yes"; }
ends_its_own_console() { # <command>
    user_home
    printf '. ~/.bashrc\n' > "$HOME/.bash_profile"
    snapshot > "$WORK/before"
    install "$SRC"
    attach a 120x30 2
    run_here "unset HISTFILE; $1"
    expect "the consoles are gone" eval '[ "$(consoles)" = 0 ]'
    echo "ran inside console-2" > "$WORK/uninstall.log"
    same_as_before
}

test_other_tmux_sessions_stay() {
    inner -f /dev/null new-session -d -s work "sleep 1000"
    install "$SRC"; uninstall
    [ "$(inner list-sessions -F '#{session_name}')" = work ] || fail "sessions left: $(inner list-sessions)"
    not grep -qF "keeps the pTTY keys" "$WORK/uninstall.log" || fail "this tmux never had the keys of pTTY"
    install "$SRC"; inner source-file "$HOME/.tmux.conf"; uninstall
    [ "$(inner list-sessions -F '#{session_name}')" = work ] || fail "sessions left: $(inner list-sessions)"
    says "keeps the pTTY keys"
}

# Kills the uninstaller at its first, second, third... call of rm, mv or rmdir and
# runs it again.
test_it_can_stop_anywhere_and_run_again() { stops_anywhere; }

# The same command goes on. Only just before the last step ptty is gone already.
test_ptty_uninstall_can_stop_anywhere_and_run_again() {
    UNINSTALL="ptty uninstall --yes"
    stops_anywhere
    [ "$gone" -le 1 ] || fail "ptty was missing after $gone stops, uninstall-console was not"
}
stops_anywhere() {
    local real name n=0
    gone=0
    user_home
    for name in rm mv rmdir; do
        real=$(command -v "$name")
        printf '#!/bin/bash\n[ ! -s "$STOP_AT" ] || { echo $(($(cat "$STOP_AT") - 1)) > "$STOP_AT"
[ "$(cat "$STOP_AT")" -gt 0 ] || { : > "$STOP_AT"; kill -9 $PPID; exit 1; }; }\nexec %s "$@"\n' "$real" > "$WORK/bin/$name"
        chmod +x "$WORK/bin/$name"
    done
    export STOP_AT="$WORK/stop-at"
    : > "$STOP_AT"
    snapshot > "$WORK/before"
    while [ $((n += 1)) ]; do
        install "$SRC"
        echo "$n" > "$STOP_AT"
        # shellcheck disable=SC2086
        ! { "$HOME"/bin/$UNINSTALL > "$WORK/uninstall.log" 2>&1; } 2>/dev/null || break
        : > "$STOP_AT"
        if [ -e "$HOME/bin/${UNINSTALL%% *}" ]; then uninstall
        elif [ -e "$HOME/bin/uninstall-console" ]; then gone=$((gone + 1)); UNINSTALL=uninstall-console uninstall; fi
        rmdir "${DIR:?}/lib" "${DIR:?}" 2>/dev/null   # stopped after the last file
        same_as_before
    done
    [ "$n" -gt 10 ] || fail "it was stopped only $n times"
}
