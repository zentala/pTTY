#!/bin/bash
# 17. Install, install again, uninstall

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
    install "$SRC"
    [ "$(consoles)" = 10 ] || fail "$(consoles) consoles instead of 10"
    own_lines_intact || fail "the user's lines in .bashrc changed"
    [ "$(rc_blocks)" = 1 ] || fail "no pTTY block in .bashrc"
    grep -q 'C-F11' <<< "$(tmux list-keys)" || fail "Ctrl+F11 is not bound"
}

test_again_over_itself() {
    user_home
    install "$SRC"
    local pid; pid=$(tmux display-message -p -t =console-3: '#{pane_pid}')
    install "$SRC"
    [ "$(consoles)" = 10 ] || fail "$(consoles) consoles instead of 10"
    [ "$(tmux display-message -p -t =console-3: '#{pane_pid}')" = "$pid" ] || fail "console-3 was restarted"
    [ "$(rc_blocks)" = 1 ] || fail "the pTTY block is in .bashrc twice"
}

# In 0.2.1 help was a session of its own, and a terminal may still show it.
test_upgrade_moves_a_terminal_off_the_old_help() {
    user_home
    install "$SRC"
    tmux new-session -d -s help 'sleep 300 # help-reference.sh'
    outer -f /dev/null new-session -d -s a 'tmux -L default attach -t =help'
    expect "a terminal shows the old help" eval '[ "$(tmux list-clients -F "#{client_session}")" = help ]'
    install "$SRC"
    [ "$(tmux list-clients -F '#{client_session}')" = console-1 ] || fail "the terminal was disconnected"
    not tmux has-session -t =help 2>/dev/null || fail "the old help is still there"
}

test_upgrade_keeps_a_session_with_a_similar_name() {
    user_home
    install "$SRC"
    tmux new-session -d -s helpdesk 'sleep 300 # help-reference.sh'
    install "$SRC"
    tmux has-session -t =helpdesk || fail "the installer stopped the user's session"
}

test_uninstall_leaves_the_users_files_alone() {
    user_home
    install "$SRC"; install "$SRC"; uninstall
    own_lines_intact || fail "the user's lines in .bashrc changed"
    not grep -qi ptty "$HOME/.bashrc" || fail ".bashrc still mentions pTTY"
    [ "$(consoles)" = 0 ] || fail "consoles are still running"
}

# Somebody may have a ptty command already: a script, or a link to one.
test_the_users_own_ptty_steps_aside() {
    user_home
    mkdir "$HOME/bin" "$HOME/mine"
    echo '# calls ~/.tmux-persistent-console/ptty' > "$HOME/mine/ptty"
    ln -s "$HOME/mine/ptty" "$HOME/bin/ptty"
    install "$SRC"
    [ "$(cat "$HOME/mine/ptty")" = '# calls ~/.tmux-persistent-console/ptty' ] || fail "the script behind the link was overwritten"
    [ -L "$HOME/bin/ptty.before-ptty" ] || fail "the link is gone"
    echo 'echo second' > "$HOME/bin/ptty"
    install "$SRC"
    [ -L "$HOME/bin/ptty.before-ptty" ] || fail "the first own ptty was overwritten"
    grep -qx 'echo second' "$HOME"/bin/ptty.before-ptty-* || fail "the second own ptty is gone"
    uninstall
    [ "$(readlink "$HOME/bin/ptty")" = "$HOME/mine/ptty" ] || fail "the own ptty did not come back"
}

test_uninstall_leaves_nothing_behind() {
    user_home
    install "$SRC"; install "$SRC"; uninstall
    local left; left="$(cd "$HOME" && find . -mindepth 1 -maxdepth 1 ! -name .bashrc | sort | paste -sd' ')"
    cmp -s "$WORK/bashrc.before" "$HOME/.bashrc" || left+=" a changed .bashrc"
    [ -z "$left" ] || known_bug "src/uninstall.sh leaves $left"
}
