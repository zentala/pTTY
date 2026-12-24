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

test_a_boot_starts_the_first_four() {
    install_files
    setup
    [ "$(names)" = "console-1 console-2 console-3 console-4" ] || fail "sessions are: $(names)"
}

test_setup_adds_only_the_missing_consoles() {
    install_files
    # console-10 also starts with the letters of console-1, which must not count.
    tmux new-session -d -s console-10
    local pid; pid=$(tmux display-message -p -t =console-10: '#{pane_pid}')
    setup
    [ "$(names)" = "console-1 console-2 console-3 console-4 console-10" ] || fail "sessions are: $(names)"
    [ "$(tmux display-message -p -t =console-10: '#{pane_pid}')" = "$pid" ] || fail "console-10 was restarted"
}

test_stop_leaves_other_sessions_alone() {
    [ -x /usr/bin/tmux ] || skip "the service file expects /usr/bin/tmux"
    install_files
    awake 10; setup
    tmux new-session -d -s console-notes
    tmux new-session -d -s work
    stop_service
    [ "$(names)" = "console-notes work" ] || fail "sessions left: $(names)"
}

# Without lingering systemd ends what a user service has started when the user logs out.
# Seen on Debian 13: every program in the consoles was gone 11 seconds after the logout.
no_service_is_used() { # <what it says>
    build_release
    sed -i 's|/\.dockerenv|/not-in-a-container|' "$RELEASE/install.sh"
    printf '#!/bin/bash\necho "$*" >> "%s/systemctl.log"\n%s\n' "$WORK" "$2" > "$WORK/bin/systemctl"
    chmod +x "$WORK/bin/systemctl"
    INNER=default
    (cd "$HOME" && env -u CI -u CONTAINER bash "$RELEASE/install.sh" --icons off) > "$WORK/install.log" 2>&1 ||
        { cat "$WORK/install.log"; fail "the installation stopped"; }
    grep -qF "$1" "$WORK/install.log" || { cat "$WORK/install.log"; fail "it does not say: $1"; }
    not grep -qE -- "enable|start" "$WORK/systemctl.log" || fail "it uses the service: $(cat "$WORK/systemctl.log")"
    [ -e "$HOME/.tmux-persistent-console/.no-systemd" ] || fail "an update would set the service up"
    [ "$(names)" = "console-1 console-2 console-3 console-4" ] || fail "sessions are: $(names)"
}

test_no_service_without_lingering() {
    command -v fzf > /dev/null || skip "fzf is not installed"
    source "$HERE/release.sh"
    printf '#!/bin/sh\nexit 1\n' | tee "$WORK/bin/loginctl" > "$WORK/bin/sudo"
    no_service_is_used "Lingering is off" 'exit 0'
}

# `su - user`, LXC and WSL often have systemctl, and no systemd that answers.
test_no_service_when_systemd_does_not_answer() {
    command -v fzf > /dev/null || skip "fzf is not installed"
    source "$HERE/release.sh"
    no_service_is_used "systemd does not answer" 'echo "Failed to connect to user scope bus" >&2; exit 1'
}
