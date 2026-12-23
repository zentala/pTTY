#!/bin/bash
# 32. A full disk or a kill leaves no half file, and loses nothing of the user

source "$HERE/home.sh"

# cp_that <what it does> <pattern>: a cp that fails when its arguments match. It has
# written a part of the file by then.
cp_that() {
    cat > "$WORK/bin/cp" <<STUB
#!/bin/bash
case "\$*" in $2) head -c "\${HALF:-0}" "\$1" > "\${!#}"; $1; exit 1 ;; esac
exec /bin/cp "\$@"
STUB
    chmod +x "$WORK/bin/cp"
}
disk_is_full() { cp_that 'echo "cp: No space left on device" >&2' "$1"; }
works_again() { rm "$WORK/bin/cp"; }
try_install() { (cd "$SRC" && TMPDIR="$WORK" CI=1 bash install.sh "$@") > "$WORK/install.log" 2>&1; }

test_the_tmux_config_is_never_empty() {
    echo "# mine" > "$HOME/.tmux.conf"
    snapshot > "$WORK/before"
    install "$SRC"
    disk_is_full "*/.tmux.conf\ $HOME/*"
    not try_install --update || fail "the installer did not notice the full disk"
    [ -s "$HOME/.tmux.conf" ] || fail "the config is empty"
    works_again
    install "$SRC" --update; uninstall
    same_as_before
}

test_a_killed_install_makes_no_false_copies() {
    snapshot > "$WORK/before"
    install "$SRC"
    export HALF=100
    cp_that 'kill -9 $PPID' "*/popup.sh\ $HOME/*"
    not try_install --update || fail "the installer was not killed"
    works_again
    install "$SRC" --update
    not grep "differs from\|You have changed" "$WORK/install.log" || fail "the user has changed nothing"
    uninstall
    same_as_before
}

test_uninstall_stops_when_it_cannot_keep_a_copy() {
    local file
    for file in "$HOME/.tmux.conf" "$DIR/popup.sh" "$HOME/bin/ptty"; do
        install "$SRC"
        echo "# mine" >> "$file"
        disk_is_full '*'
        not "$HOME/bin/uninstall-console" > "$WORK/uninstall.log" 2>&1 || fail "it went on without a copy of $file"
        says "Nothing is removed"
        [ "$(tail -n 1 "$file")" = "# mine" ] || fail "$file is not as it was"
        [ "$(consoles)" = 4 ] && [ -e "$DIR/setup.sh" ] || fail "it removed something"
        works_again
    done
}
