#!/bin/bash
# Installs pTTY for real, checks the systemd service, uninstalls it and checks
# what is left. It changes the account it runs in and uses the default tmux
# socket, so it runs only on a throwaway machine: the CI runner sets CI=true.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

UNIT=tmux-console.service

fail() {
    echo "FAIL: $*" >&2
    systemctl --user status "$UNIT" --no-pager || true
    journalctl --user -u "$UNIT" -n 50 --no-pager || true
    exit 1
}
consoles() { tmux ls 2>/dev/null | grep -c '^console-' || true; }

[ "${CI:-}" = true ] || { echo "refusing to run outside CI, see the header" >&2; exit 2; }

# With CI set, install.sh skips the service, which is the part under test.
unset CI CONTAINER
bash install.sh || fail "install.sh failed"
systemctl --user is-enabled "$UNIT" || fail "the service is not enabled"
systemctl --user is-active "$UNIT" || fail "the service does not run"
[ "$(consoles)" -eq 4 ] || fail "expected 4 consoles, found $(consoles)"

# Asking systemd to restart the service must not end what runs in the consoles.
before="$(tmux list-panes -a -F '#{session_name} #{pane_pid}')"
! systemctl --user restart "$UNIT" 2>/dev/null || fail "systemd restarted the service"
! systemctl --user stop "$UNIT" 2>/dev/null || fail "systemd stopped the service"
[ "$(tmux list-panes -a -F '#{session_name} #{pane_pid}')" = "$before" ] || fail "a console was closed"

# After a reboot there is no tmux server and only the service starts one.
# install.sh creates missing consoles itself, so the check above proves less.
# A new user manager is what a reboot gives this account.
sudo systemctl restart "user@$(id -u).service" || fail "the user manager does not restart"
for _ in {1..20}; do [ "$(consoles)" -ge 4 ] && break; sleep 0.5; done
[ "$(consoles)" -eq 4 ] || fail "the service made $(consoles) consoles instead of 4"

bash "$HOME/bin/uninstall-console" || fail "the uninstaller failed"
! systemctl --user is-enabled "$UNIT" 2>/dev/null || fail "the service is still enabled"
[ ! -e "$HOME/.config/systemd/user/$UNIT" ] || fail "the unit file is still there"
[ "$(consoles)" -eq 0 ] || fail "$(consoles) consoles are still there"
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [ ! -f "$rc" ] || ! grep -qF "# >>> pTTY >>>" "$rc" || fail "$rc still has the pTTY block"
done
echo "PASS: installed, ran as a service, uninstalled"
