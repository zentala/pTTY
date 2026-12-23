#!/bin/bash
# pTTY uninstaller. Removes what the installer made and nothing else, and says
# what it kept. When it stops half way, run it again: the console it runs in, its
# own files and the command that starts it go last.

INSTALL_DIR="$HOME/.tmux-persistent-console"
UNIT="$HOME/.config/systemd/user/tmux-console.service"
# This script needs these until the end.
OWN_FILES=(uninstall.sh lib/tmux-conf.sh lib/rc-files.sh lib/commands.sh)
KEPT=()

LIB="$(dirname "${BASH_SOURCE[0]}")/lib"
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
    OWN_CONSOLE=""
    [ -z "${TMUX_PANE:-}" ] || OWN_CONSOLE=$(tmux display-message -p -t "$TMUX_PANE" '#{session_name}' 2>/dev/null)
    [[ "$OWN_CONSOLE" =~ ^console-([1-9]|10)$ ]] || OWN_CONSOLE=""
    for n in {1..10}; do
        [ "console-$n" = "$OWN_CONSOLE" ] || tmux kill-session -t "=console-$n" 2>/dev/null
    done
    echo "   ✓ Closed the consoles"
}

other_sessions() { tmux list-sessions -F '#{session_name}' 2>/dev/null | grep -vxF -- "$OWN_CONSOLE"; }

# Without lingering, services, containers and tmux end when the user logs out. So
# it stays on when the user has any.
needs_lingering() {
    compgen -G "$HOME/.config/systemd/user/*.wants/*" > /dev/null ||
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
    [ -f "$INSTALL_DIR/.files" ] || return 0
    while read -r _ file; do
        [[ " ${OWN_FILES[*]} " == *" $file "* || "$file" == /* || "$file" == *..* ]] || rm -f "$INSTALL_DIR/$file"
    done < "$INSTALL_DIR/.files"
    rm -f "$INSTALL_DIR/.no-systemd" "$INSTALL_DIR/.linger"
}

# Folders that the installer made, when they are empty.
remove_empty_folders() {
    local folder
    sort -r <<< "$1" | while read -r folder; do [ -z "$folder" ] || rmdir "$folder" 2>/dev/null; done
    rmdir "$INSTALL_DIR/lib" "$INSTALL_DIR" 2>/dev/null
    [ -d "$INSTALL_DIR" ] || return 0
    if [ -d "$INSTALL_DIR/.git" ]; then KEPT+=("~/${INSTALL_DIR##*/}   a git clone. Delete it when you no longer need it")
    else KEPT+=("~/${INSTALL_DIR##*/}   it holds files that the installer did not put there: $(ls -A "$INSTALL_DIR" | paste -sd' ')"); fi
}

main() {
    local entry f folders last
    trap '' HUP # goes on when the terminal closes
    echo "Removing pTTY. Programs in the consoles will end."
    remove_service
    restore_tmux_conf || KEPT+=("~/.tmux.conf   could not change it, see above")
    for f in ~/.bashrc ~/.zshrc ~/.zshenv; do clean_rc_file "$f"; done
    for entry in $PTTY_COMMANDS; do
        [ "${entry%:*}" = uninstall-console ] || remove_command "${entry%:*}"
    done
    echo "   ✓ Removed the commands from ~/bin"
    # What `ptty read --new` remembers holds terminal content.
    rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/ptty"
    close_other_consoles
    restore_lingering

    remove_files
    folders=$(cat "$INSTALL_DIR/.dirs" 2>/dev/null)
    last=("${OWN_FILES[@]/#/$INSTALL_DIR/}" "$INSTALL_DIR/.files" "$INSTALL_DIR/.dirs")
    ! is_ptty_command ~/bin/uninstall-console || last+=(~/bin/uninstall-console)
    rm -f "${last[@]}"
    remove_command uninstall-console
    remove_empty_folders "$folders"

    [ ! -e ~/.config/ptty/config ] || KEPT+=("~/.config/ptty/config   your settings, for the next install")
    KEPT+=("tmux and fzf   other programs may use them")
    printf '\npTTY is removed. Kept:\n'
    printf '   %s\n' "${KEPT[@]}"
    [ -z "$(other_sessions)" ] ||
        printf '\nThe running tmux keeps the pTTY keys and status bar until you restart it.\n'
    [ -z "$OWN_CONSOLE" ] || tmux kill-session -t "=$OWN_CONSOLE"
}

main
exit
