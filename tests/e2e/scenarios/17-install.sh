#!/bin/bash
# 17. Install, install again, uninstall

# CI=1: no packages, no systemd. The installer uses the default socket name,
# which lives in the private TMUX_TMPDIR of this case.
install() {
    (cd "$SRC" && CI=1 bash install.sh) > "$WORK/install.log" 2>&1 && return
    cat "$WORK/install.log"; fail "install.sh failed"
}
uninstall() {
    "$HOME/bin/uninstall-console" > "$WORK/uninstall.log" 2>&1 && return
    cat "$WORK/uninstall.log"; fail "the uninstaller failed"
}
consoles() { tmux list-sessions -F '#{session_name}' 2>/dev/null | grep -c '^console-'; }
rc_blocks() { grep -c '>>> pTTY >>>' "$HOME/.bashrc"; }

user_home() {
    printf 'alias ll="ls -l"\nexport EDITOR=vi\n' > "$HOME/.bashrc"
    cp "$HOME/.bashrc" "$WORK/bashrc.before"
}
own_lines_intact() { grep -qxF 'alias ll="ls -l"' "$HOME/.bashrc" && grep -qxF 'export EDITOR=vi' "$HOME/.bashrc"; }

test_into_an_empty_home() {
    user_home
    install
    [ "$(consoles)" = 10 ] || fail "$(consoles) consoles instead of 10"
    own_lines_intact || fail "the user's lines in .bashrc changed"
    [ "$(rc_blocks)" = 1 ] || fail "no pTTY block in .bashrc"
    grep -q 'C-F11' <<< "$(tmux list-keys)" || fail "Ctrl+F11 is not bound"
}

test_again_over_itself() {
    user_home
    install
    local pid; pid=$(tmux display-message -p -t =console-3: '#{pane_pid}')
    install
    [ "$(consoles)" = 10 ] || fail "$(consoles) consoles instead of 10"
    [ "$(tmux display-message -p -t =console-3: '#{pane_pid}')" = "$pid" ] || fail "console-3 was restarted"
    [ "$(rc_blocks)" = 1 ] || fail "the pTTY block is in .bashrc twice"
}

test_uninstall_leaves_the_users_files_alone() {
    user_home
    install; install; uninstall
    own_lines_intact || fail "the user's lines in .bashrc changed"
    not grep -qi ptty "$HOME/.bashrc" || fail ".bashrc still mentions pTTY"
    [ "$(consoles)" = 0 ] || fail "consoles are still running"
}

test_uninstall_leaves_nothing_behind() {
    user_home
    install; install; uninstall
    local left; left="$(cd "$HOME" && find . -mindepth 1 -maxdepth 1 ! -name .bashrc | sort | paste -sd' ')"
    cmp -s "$WORK/bashrc.before" "$HOME/.bashrc" || left+=" a changed .bashrc"
    [ -z "$left" ] || known_bug "src/uninstall.sh leaves $left"
}
