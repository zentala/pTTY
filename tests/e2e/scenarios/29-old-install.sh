#!/bin/bash
# 29. An install of the first versions, which ran from ~/.vps/sessions, works again

INNER=default   # the socket install.sh uses, in the private TMUX_TMPDIR of this case
UNIT="$HOME/.config/systemd/user/tmux-console.service"

# The folder is gone, and everything that points to it is dead.
broken_old_install() {
    local old="$HOME/.vps/sessions/src"
    mkdir -p "$HOME/bin" "${UNIT%/*}/default.target.wants"
    ln -s "$old/connect.sh" "$HOME/bin/connect-console"
    ln -s "$old/uninstall.sh" "$HOME/bin/uninstall-console"
    ln -s "$old/status.sh" "$HOME/bin/console-status"
    ln -s "$old/tmux.conf" "$HOME/.tmux.conf"
    ln -s /nowhere/else "$HOME/bin/mine"
    printf '[Service]\nExecStart=/bin/bash %%h/.vps/sessions/src/setup.sh\n' > "$UNIT"
    ln -s "$UNIT" "${UNIT%/*}/default.target.wants/tmux-console.service"
}
state() {
    (cd "$HOME" && find . -printf '%p %M %l\n' | sort && find . -type f -exec sha256sum {} + | sort -k2)
}

test_it_is_repaired_once() {
    broken_old_install
    install "$SRC"
    [ -z "$(find "$HOME" -lname '*.vps/sessions*')" ] || fail "links to the old folder: $(find "$HOME" -lname '*.vps/sessions*')"
    [ ! -e "$UNIT" ] && [ ! -L "${UNIT%/*}/default.target.wants/tmux-console.service" ] || fail "the old service is still there"
    [ -L "$HOME/bin/mine" ] || fail "it took a link of the user"
    not compgen -G "$HOME/.tmux.conf.backup.*" > /dev/null || fail "it kept a dead link as a backup"
    "$HOME/bin/ptty-doctor" || fail "ptty-doctor still finds a problem"
    state > "$WORK/once"
    install "$SRC"
    diff "$WORK/once" <(state) || fail "a second run changes something, see above"
}

# The folder is still there: its files are not pTTY's to delete.
test_an_old_folder_stays() {
    mkdir -p "$HOME/.vps/sessions/src" "$HOME/bin"
    echo "echo old" > "$HOME/.vps/sessions/src/connect.sh"
    ln -s "$HOME/.vps/sessions/src/connect.sh" "$HOME/bin/connect-console"
    install "$SRC"
    [ "$(cat "$HOME/.vps/sessions/src/connect.sh")" = "echo old" ] || fail "it wrote into the old folder"
    [ ! -L "$HOME/bin/connect-console" ] || fail "the command still starts the old version"
    grep -q "vps/sessions belongs to an old version" "$WORK/install.log" || fail "it does not mention the folder"
}
