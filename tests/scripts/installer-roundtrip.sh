#!/bin/bash
# Installs pTTY for real, checks the systemd service, uninstalls it and checks
# what is left. It changes the account it runs in and uses the default tmux
# socket, so it runs only on a throwaway machine: the CI runner sets CI=true.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

UNIT=tmux-console.service
UNITS="$HOME/.config/systemd/user"

fail() {
    echo "FAIL: $*" >&2
    systemctl --user status "$UNIT" --no-pager || true
    journalctl --user -u "$UNIT" -n 50 --no-pager || true
    exit 1
}
consoles() { tmux ls 2>/dev/null | grep -c '^console-' || true; }

lingers() { loginctl show-user "$(id -un)" 2>/dev/null | grep -q '^Linger=yes' && echo yes || echo no; }
# Every place the installer writes to.
snapshot() {
    find "$HOME" -maxdepth 1 | sort
    find "$HOME/bin" "$UNITS" -printf '%p %M %l\n' 2>/dev/null | sort
    sha256sum "$HOME"/.{tmux.conf,bashrc,zshrc,zshenv} 2>/dev/null || true
    echo "lingering: $(lingers)"
}

[ "${CI:-}" = true ] || { echo "refusing to run outside CI, see the header" >&2; exit 2; }

# With CI set, install.sh skips the service, which is the part under test.
unset CI CONTAINER
mkdir -p "$UNITS" "$HOME/.config/ptty"
echo PTTY_UPDATES=off > "$HOME/.config/ptty/config" # a test does not ask GitHub
[ -e "$HOME/.tmux.conf" ] || echo "set -g status-keys vi" > "$HOME/.tmux.conf"
# The shells in the consoles save what was typed in them. That file is theirs, not ours.
touch "$HOME/.bash_history"
before="$(snapshot)"
# The service of the first versions, whose folder is gone.
printf '[Service]\nExecStart=/bin/bash %%h/.vps/sessions/src/setup.sh\n[Install]\nWantedBy=default.target\n' > "$UNITS/$UNIT"
mkdir -p "$UNITS/default.target.wants"
ln -s "$UNITS/$UNIT" "$UNITS/default.target.wants/$UNIT"

bash install.sh || fail "install.sh failed"
"$HOME/bin/ptty-doctor" || fail "ptty-doctor finds a problem"
systemctl --user is-enabled "$UNIT" || fail "the service is not enabled"
systemctl --user is-active "$UNIT" || fail "the service does not run"
[ "$(consoles)" -eq 4 ] || fail "expected 4 consoles, found $(consoles)"

# The service passes its limits on to every program in the consoles.
tmux send-keys -t =console-2: 'sudo -n true && touch ~/sudo-works' Enter
for _ in {1..20}; do [ -e "$HOME/sudo-works" ] && break; sleep 0.5; done
rm "$HOME/sudo-works" || fail "sudo does not work in a console: $(tmux capture-pane -p -t =console-2:)"

# Asking systemd to restart the service must not end what runs in the consoles.
panes="$(tmux list-panes -a -F '#{session_name} #{pane_pid}')"
! systemctl --user restart "$UNIT" 2>/dev/null || fail "systemd restarted the service"
! systemctl --user stop "$UNIT" 2>/dev/null || fail "systemd stopped the service"
[ "$(tmux list-panes -a -F '#{session_name} #{pane_pid}')" = "$panes" ] || fail "a console was closed"

# After a reboot there is no tmux server and only the service starts one.
# install.sh creates missing consoles itself, so the check above proves less.
# A new user manager is what a reboot gives this account.
sudo systemctl restart "user@$(id -u).service" || fail "the user manager does not restart"
for _ in {1..20}; do [ "$(consoles)" -ge 4 ] && break; sleep 0.5; done
[ "$(consoles)" -eq 4 ] || fail "the service made $(consoles) consoles instead of 4"

bash "$HOME/bin/uninstall-console" || fail "the uninstaller failed"
! systemctl --user is-enabled "$UNIT" 2>/dev/null || fail "the service is still enabled"
[ "$(consoles)" -eq 0 ] || fail "$(consoles) consoles are still there"
diff <(echo "$before") <(snapshot) || fail "the home directory is not as it was, see above"

# Who chose no service keeps none after an update.
bash install.sh --no-systemd || fail "install.sh --no-systemd failed"
bash install.sh --update || fail "the update failed"
[ ! -e "$UNITS/$UNIT" ] || fail "the update installed the service"
[ "lingering: $(lingers)" = "$(tail -n 1 <<< "$before")" ] || fail "the update switched lingering on"
bash "$HOME/bin/uninstall-console" || fail "the second uninstall failed"
diff <(echo "$before") <(snapshot) || fail "the second uninstall left something, see above"
echo "PASS: installed, ran as a service, uninstalled"
