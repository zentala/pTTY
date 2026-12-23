#!/bin/bash
# pTTY uninstaller

echo "==================================="
echo "          pTTY REMOVAL             "
echo "==================================="
echo ""

# Stop + remove systemd autostart so sessions don't get re-created on next boot
if command -v systemctl &> /dev/null; then
    if [ -f "$HOME/.config/systemd/user/tmux-console.service" ]; then
        echo "🛑 Disabling systemd autostart..."
        # No --now: the unit refuses to be stopped. The consoles are closed below.
        systemctl --user disable tmux-console.service 2>/dev/null || true
        rm -f "$HOME/.config/systemd/user/tmux-console.service"
        systemctl --user daemon-reload 2>/dev/null || true
        echo "   ✓ Removed tmux-console.service"
    fi

    # Drop linger only if no other user services rely on it.
    if loginctl show-user "$USER" 2>/dev/null | grep -q "Linger=yes"; then
        other_user_units=$(systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null | wc -l)
        if [ "$other_user_units" -eq 0 ]; then
            echo "🧹 Disabling user lingering (no other user services need it)..."
            loginctl disable-linger "$USER" 2>/dev/null || sudo loginctl disable-linger "$USER" 2>/dev/null || \
                echo "   ⚠ Could not disable lingering — run manually: sudo loginctl disable-linger $USER"
        else
            echo "ℹ️  Keeping linger=yes ($other_user_units other user services still enabled)"
        fi
    fi
fi

# Kill all console sessions
echo "🔄 Stopping console sessions..."
for i in {1..10}; do
    if tmux has-session -t "=console-$i" 2>/dev/null; then
        tmux kill-session -t "=console-$i"
        echo "   ✓ Stopped console-$i"
    fi
done

# Remove tmux config if it was installed by us
if [ -f ~/.tmux.conf ] && grep -q "# tmux-persistent-console config" ~/.tmux.conf 2>/dev/null; then
    echo "🗑️  Removing tmux configuration..."
    rm ~/.tmux.conf
    echo "   ✓ Removed ~/.tmux.conf"
fi

# shellcheck source=lib/rc-files.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/rc-files.sh"

echo "🗑️  Removing PATH/safe-exit hooks..."
for f in ~/.bashrc ~/.zshrc ~/.zshenv; do clean_rc_file "$f"; done

# What `ptty read --new` remembers holds terminal content.
rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/ptty"

if grep -qs tmux-persistent-console ~/bin/ptty; then rm -f ~/bin/ptty; fi
[ ! -e ~/bin/ptty.before-ptty ] || mv ~/bin/ptty.before-ptty ~/bin/ptty
rm -f ~/bin/setup-console-sessions ~/bin/connect-console ~/bin/console-help ~/bin/ptty-doctor ~/bin/uninstall-console

echo ""
echo "✅ pTTY has been removed!"
echo "   Sessions stopped, config cleaned up."
echo ""
echo "💡 Tip: You can reinstall anytime with:"
echo "   curl -sSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash"
echo ""
