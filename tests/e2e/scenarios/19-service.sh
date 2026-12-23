#!/bin/bash
# 19. The boot service creates and stops its own consoles only

setup() { bash "$HOME/.tmux-persistent-console/setup.sh" > /dev/null 2>&1; }
# The command systemd would run. $(...) and $i are for the shell inside it.
stop_service() {
    local command; command="$(sed -n "s/^ExecStop=\/bin\/bash -c '\(.*\)'$/\1/p" "$SRC/src/tmux-console.service")"
    [ -n "$command" ] || fail "no ExecStop in the service file"
    bash -c "$command"
}
names() { tmux list-sessions -F '#{session_name}' 2>/dev/null | sort -V | paste -sd' '; }

test_setup_adds_only_the_missing_consoles() {
    install_files
    # console-10 also starts with the letters of console-1, which must not count.
    tmux new-session -d -s console-10
    local pid; pid=$(tmux display-message -p -t =console-10: '#{pane_pid}')
    setup
    [ "$(names)" = "$(printf 'console-%s ' {1..10} | sed 's/ $//')" ] || fail "sessions are: $(names)"
    [ "$(tmux display-message -p -t =console-10: '#{pane_pid}')" = "$pid" ] || fail "console-10 was restarted"
}

test_stop_leaves_other_sessions_alone() {
    [ -x /usr/bin/tmux ] || skip "the service file expects /usr/bin/tmux"
    install_files
    setup
    tmux new-session -d -s console-notes
    tmux new-session -d -s work
    stop_service
    [ "$(names)" = "console-notes work" ] || fail "sessions left: $(names)"
}
