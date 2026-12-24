#!/bin/bash
# ptty-set.sh - `ptty set`: show and change the settings in ~/.config/ptty/config.
# Sourced by ptty after config.sh and rc-files.sh.

INSTALL_DIR="$HOME/.tmux-persistent-console" # where rc-files.sh notes what the uninstaller has to remove

show_settings() {
    printf '%-9s%-5s%s\n' \
        login "$(setting login)" "on: \`ssh HOST\` opens the console you used last" \
        icons "$(setting icons)" "on: the status bar has icons. Your terminal needs a Nerd Font" \
        awake "$(setting awake)" "1-10: how many consoles start by themselves" \
        updates "$(setting updates)" "on: the help (F12) says when a new version is out"
    printf '\nChange one: ptty set icons on\nThey are kept in %s\n' "$CONFIG"
}

apply_login() { # <on|off>
    local file
    if [ "$1" = off ]; then
        clean_rc_files "${PTTY_LOGIN_FILES[@]}"
        add_shell_block
        echo "login is off. \`ssh HOST\` opens a normal shell. \`ssh -t HOST ptty\` still opens a console."
        return
    fi
    add_login_block
    file=$(login_file)
    grep -qsF "${PTTY_LOGIN_BLOCK%%$'\n'*}" "$file" || exit 1 # it has said what to do
    [ -f "$INSTALL_DIR/login.sh" ] || die 1 "login.sh is missing, so \`ssh HOST\` still opens a shell. Get it back with: ptty doctor"
    echo "login is on. \`ssh HOST\` now opens the console you used last, and exit ends the connection."
    echo "For a normal shell: ssh -t HOST bash"
}

# A full disk still lets us delete a file. The start file does nothing without login.sh.
login_off_without_writing() {
    rm -f "$INSTALL_DIR/login.sh" 2> /dev/null ||
        die 1 "cannot write $CONFIG. Nothing has changed." "For a normal shell: ssh -t HOST bash"
    echo "login is off. $CONFIG could not be written, so login.sh is deleted."
    echo "The next update brings it back. Run this again when the file can be written."
}

apply_icons() { # <on|off>
    tmux set-option -g @ptty_icons "$1" 2> /dev/null
    if [ "$1" = on ]; then echo "icons are on. From 93 columns up every tab has one too."
    else echo "icons are off. The status bar has plain characters."; fi
}

apply_updates() { # <on|off>
    if [ "$1" = on ]; then echo "updates is on. The help (F12) asks GitHub for the newest version, once a day at most."
    else echo "updates is off. pTTY asks GitHub only when you run: ptty update"; fi
}

cmd_set() {
    local name="${1:-}" value="${2:-}" values="on or off"
    if [ $# -eq 0 ]; then show_settings; return; fi
    case "$name" in
        login|icons|updates) ;;
        awake) values="a number from 1 to 10" ;;
        *) usage_error "no setting '$name'. There are login, icons, awake and updates." ;;
    esac
    [ -n "$value" ] || usage_error "$name needs a value: $values."
    [ $# -eq 2 ] && setting_accepts "$name" "$value" || usage_error "$name must be $values, not '${*:2}'."
    [ "$name=$value" != login=on ] || login_file > /dev/null ||
        die 1 "login works with bash and zsh, and your shell is ${SHELL:-unknown}." "Use this instead: ssh -t HOST bin/ptty"
    if ! write_setting "$name" "$value" 2> /dev/null; then
        [ "$name=$value" != login=off ] || { login_off_without_writing; return; }
        die 1 "cannot write $CONFIG. Nothing has changed."
    fi
    case "$name" in
        login) apply_login "$value" ;;
        icons) apply_icons "$value" ;;
        awake) echo "awake is $value. Consoles that run already stay."; bash "$DIR/setup.sh" ;;
        updates) apply_updates "$value" ;;
    esac
}
