#!/bin/bash
# pTTY uninstaller, run by `ptty uninstall --yes` and `uninstall-console`. Removes
# what the installer made and nothing else, and says what it kept. When it stops half
# way, run it again: the console it runs in, its own files and the commands that
# start it go last.

INSTALL_DIR="$HOME/.tmux-persistent-console"
UNIT="$HOME/.config/systemd/user/tmux-console.service"
# This script needs these until the end.
OWN_FILES=(ptty uninstall.sh lib/changed-files.sh lib/tmux-conf.sh lib/rc-files.sh lib/commands.sh)
KEPT=()

LIB="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/changed-files.sh
source "$LIB/changed-files.sh"
# shellcheck source=lib/tmux-conf.sh
source "$LIB/tmux-conf.sh"
# shellcheck source=lib/rc-files.sh
source "$LIB/rc-files.sh"
# shellcheck source=lib/commands.sh
source "$LIB/commands.sh"

remove_service() {
    exists "$UNIT" || return 0
    # No --now: the unit refuses to be stopped. The consoles are closed below.
    systemctl --user disable tmux-console.service 2>/dev/null
    rm -f "$UNIT"
    systemctl --user daemon-reload 2>/dev/null
    echo "   ✓ Removed the systemd service"
}

# The console this runs in is closed at the very end, or it would take the
# uninstaller with it.
close_other_consoles() {
    local n
    CLOSED=0
    OWN_CONSOLE=""
    [ -z "${TMUX_PANE:-}" ] || OWN_CONSOLE=$(tmux display-message -p -t "$TMUX_PANE" '#{session_name}' 2>/dev/null)
    [[ "$OWN_CONSOLE" =~ ^console-([1-9]|10)$ ]] || OWN_CONSOLE=""
    for n in {1..10}; do
        [ "console-$n" != "$OWN_CONSOLE" ] || continue
        ! tmux kill-session -t "=console-$n" 2>/dev/null || CLOSED=$((CLOSED + 1))
    done
    [ "$CLOSED" -eq 0 ] || echo "   ✓ Consoles closed: $CLOSED"
    [ -z "$OWN_CONSOLE" ] || echo "   ✓ The console you are in closes at the end"
    [ "$CLOSED" -eq 0 ] && [ -z "$OWN_CONSOLE" ] || return 0
    echo "   ! No console runs on this tmux server. If you run this inside another tmux, or with"
    echo "     another TMUX_TMPDIR, consoles may still run. Close them there: tmux kill-session -t =console-1"
}

other_sessions() { tmux list-sessions -F '#{session_name}' 2>/dev/null | grep -vxF -- "$OWN_CONSOLE"; }

# Without lingering, services, containers and tmux end when the user logs out. So
# it stays on when the user has any, or when consoles may run on another tmux server.
needs_lingering() {
    { [ "$CLOSED" -eq 0 ] && [ -z "$OWN_CONSOLE" ]; } || compgen -G "$HOME/.config/systemd/user/*.wants/*" > /dev/null ||
        [ -d "$HOME/.config/containers/systemd" ] || [ -n "$(other_sessions)" ]
}

restore_lingering() {
    [ -f "$INSTALL_DIR/.linger" ] || return 0
    if ! needs_lingering && { loginctl disable-linger || sudo -n loginctl disable-linger "$(id -un)"; } 2>/dev/null; then
        echo "   ✓ Switched lingering off again"
    else
        KEPT+=("lingering   the installer switched it on. To switch it off: sudo loginctl disable-linger \$USER")
    fi
}

# Only files that the installer has listed. What else is there may be the user's.
remove_files() {
    local file
    while read -r file; do
        [[ " ${OWN_FILES[*]} " == *" $file "* ]] || rm -f "$INSTALL_DIR/$file"
    done < <(installed_files)
    rm -f "$INSTALL_DIR/.no-systemd" "$INSTALL_DIR/.linger" "$INSTALL_DIR/.unfinished"
    # Left by an install that was killed.
    rm -f {"$INSTALL_DIR","$INSTALL_DIR/lib","$HOME","$HOME/bin","${UNIT%/*}"}/.ptty-new.*
}

# Folders that the installer made, when they are empty.
remove_empty_folders() {
    local folder
    sort -r <<< "$1" | while read -r folder; do [ -z "$folder" ] || rmdir "$folder" 2>/dev/null; done
    rmdir "$INSTALL_DIR/lib" "$INSTALL_DIR" 2>/dev/null
    [ -d "$INSTALL_DIR" ] || return 0
    if [ -d "$INSTALL_DIR/.git" ]; then KEPT+=("~/${INSTALL_DIR##*/}   a git clone. Delete it when you no longer need it")
    else KEPT+=("~/${INSTALL_DIR##*/}   it holds files that the installer did not put there: $(ls -A "$INSTALL_DIR" | paste -sd' ' -)"); fi
}

main() {
    local entry made last
    [ $# -eq 0 ] || { echo "uninstall takes no arguments. Nothing is removed." >&2; exit 2; }
    trap '' HUP PIPE # goes on when the terminal or the ssh connection closes
    echo "Removing pTTY. Programs in the consoles will end."
    if ! keep_changed_files || ! keep_changed_commands || ! keep_changed_tmux_conf; then
        echo "No copy of your changes could be made. Nothing is removed. Is the disk full?"
        exit 1
    fi
    made=$(cat "$INSTALL_DIR/.made" 2>/dev/null)
    close_other_consoles
    remove_service
    restore_tmux_conf || KEPT+=("~/.tmux.conf   could not change it, see above")
    clean_rc_files ~/.bashrc ~/.zshrc ~/.zshenv "${PTTY_LOGIN_FILES[@]}"
    # The installer made it for the icons, and there is nothing else in it.
    ! grep -qxF ~/.config/ptty/config <<< "$made" || grep -qsv '^PTTY_ICONS=' ~/.config/ptty/config || rm -f ~/.config/ptty/config
    for entry in $PTTY_COMMANDS; do
        case "${entry%:*}" in ptty|uninstall-console) ;; *) remove_command "${entry%:*}" ;; esac
    done
    echo "   ✓ Removed the commands from ~/bin"
    # What `ptty read --new` remembers holds terminal content.
    rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/ptty"
    restore_lingering

    remove_files
    # Before the last step, because the user's own ptty may have to come back.
    remove_command ptty
    last=("${OWN_FILES[@]/#/$INSTALL_DIR/}" "$INSTALL_DIR"/.{files,made,own-conf})
    ! is_ptty_command ~/bin/uninstall-console || last+=(~/bin/uninstall-console)
    rm -f "${last[@]}"
    remove_command uninstall-console
    remove_empty_folders "$made"

    [ ! -e ~/.config/ptty/config ] || KEPT+=("~/.config/ptty/config   your settings, for the next install")
    KEPT+=("tmux and fzf   other programs may use them")
    printf '\npTTY is removed. Kept:\n'
    printf '   %s\n' "${KEPT[@]}"
    [ -z "$(other_sessions)" ] || ! tmux list-keys -T root 2>/dev/null | grep -q ' C-F1 .*console-1' ||
        printf '\nThe running tmux keeps the pTTY keys and status bar until you restart it.\n'
    [ -z "$OWN_CONSOLE" ] || tmux kill-session -t "=$OWN_CONSOLE"
}

main "$@"
exit
