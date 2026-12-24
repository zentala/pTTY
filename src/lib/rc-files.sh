#!/bin/bash
# rc-files.sh - what pTTY adds to the start files of a shell, and takes out again.
# Sourced by install.sh, uninstall.sh and ptty. A file is always written in place,
# because it may be a link into a dotfiles repository.

# `ssh host ptty list` runs a shell that is not interactive. Many .bashrc files
# return early there, and zsh reads only .zshenv, so PATH goes to the top.
# shellcheck disable=SC2016
PTTY_PATH_BLOCK='# >>> pTTY path >>>
case ":$PATH:" in *":$HOME/bin:"*) ;; *) export PATH="$HOME/bin:$PATH" ;; esac
# <<< pTTY path <<<'
# shellcheck disable=SC2016
PTTY_RC_BLOCK='# >>> pTTY >>>
export PATH="$HOME/bin:$PATH"
[ -f ~/.tmux-persistent-console/safe-exit.sh ] && source ~/.tmux-persistent-console/safe-exit.sh
# <<< pTTY <<<'
# For `ptty set login on`. sh reads .profile too, so this is not only for bash. A desktop
# login reads it with sh, which gives up when login.sh is damaged: hence the first test.
# shellcheck disable=SC2016
PTTY_LOGIN_BLOCK='# >>> pTTY login >>>
case "$-" in *i*) [ ! -f ~/.tmux-persistent-console/login.sh ] || . ~/.tmux-persistent-console/login.sh ;; esac
# <<< pTTY login <<<'
# The consoles start login shells. Bash reads .bashrc there only when the login file says so,
# and without safe-exit.sh `exit` would close the console. sh reads .profile too.
# shellcheck disable=SC2016
PTTY_SHELL_BLOCK='# >>> pTTY shell >>>
case "${BASH_VERSION:+bash}$-" in bash*i*) [ ! -f ~/.tmux-persistent-console/safe-exit.sh ] || . ~/.tmux-persistent-console/safe-exit.sh ;; esac
# <<< pTTY shell <<<'
PTTY_LOGIN_FILES=("$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile" "$HOME/.zprofile")

# The file that a login shell of the user reads: bash takes the first that exists.
login_file() {
    local file
    case "${SHELL:-}" in
        */zsh) echo "$HOME/.zprofile" ;;
        */bash) for file in "${PTTY_LOGIN_FILES[@]:0:3}"; do [ ! -r "$file" ] || break; done; echo "$file" ;;
        *) return 1 ;;
    esac
}

# Notes for the uninstaller what was not there before.
note_new() { [ -e "$1" ] || echo "$1" >> "$INSTALL_DIR/.made"; }

add_login_block() {
    local file
    file=$(login_file) || return
    note_new "$file"
    add_to_rc_file "$file" bottom "$PTTY_LOGIN_BLOCK"
}

# For bash whose login file does not read .bashrc, or that has none.
add_shell_block() {
    local file
    [[ "${SHELL:-}" == */bash ]] || return 0
    file=$(login_file)
    ! grep -qsE 'bashrc|^# >>> pTTY shell >>>$' "$file" || return 0
    note_new "$file"
    add_to_rc_file "$file" bottom "$PTTY_SHELL_BLOCK"
}

# Sets RC_TEXT. The x keeps the line breaks at the end.
read_rc_file() {
    RC_TEXT=""
    [ -e "$1" ] || return 0
    RC_TEXT=$(cat "$1" && echo x) || return 1
    RC_TEXT="${RC_TEXT%x}"
}

# The copy next to the file stays until the new text is complete, for a full
# disk or a power cut halfway.
write_rc_file() { # <file> <text>
    local file="$1" copy="$1.before-ptty"
    if [ ! -e "$file" ]; then
        printf '%s' "$2" > "$file"
        return
    fi
    [ -w "$file" ] || return 1
    if [ -e "$copy" ]; then
        echo "   ⚠ $copy is left from an interrupted run, or yours. Compare it with $file, then move it away."
        return 1
    fi
    cp -p "$file" "$copy" || { rm -f "$copy"; return 1; }
    if ! printf '%s' "$2" > "$file"; then
        cat "$copy" > "$file" && rm -f "$copy"
        return 1
    fi
    rm -f "$copy"
}

# Adds a block once. A block that is there stays where the user has it.
add_to_rc_file() { # <file> <top|bottom> <block>
    local text
    if read_rc_file "$1"; then
        [[ "$RC_TEXT" != *"${3%%$'\n'*}"* ]] || return 0
        text=$(without_unmarked_blocks <<< "${RC_TEXT}x"); text="${text%x}"
        if [ "$2" = top ]; then
            text="$3"$'\n'"$text"
        else
            [ -z "$text" ] || [[ "$text" == *$'\n' ]] || text+=$'\n'
            text+="$3"$'\n'
        fi
        write_rc_file "$1" "$text" && return
    fi
    echo "   ⚠ Could not change $1. Add these lines yourself:"
    printf '%s\n' "$3"
}

# Installs from before the markers wrote these lines.
without_unmarked_blocks() {
    sed -e '/^# tmux-persistent-console$/{N;N;d;}' -e '/^# Safe exit wrapper for tmux sessions$/{N;d;}'
}

# True when a start mark has lost its end mark: the text below it may be the user's.
has_open_block() {
    awk '/^# >>> pTTY( path| login| shell)? >>>$/ { bad = bad || open; open = 1 }
         /^# <<< pTTY( path| login| shell)? <<<$/ { open = 0 }
         END { exit !(bad || open) }'
}

# Sets CLEAN_TEXT to the text without the lines of pTTY.
clean_text() { # <text>
    CLEAN_TEXT=$(sed -e '/^# >>> pTTY path >>>$/,/^# <<< pTTY path <<<$/d' \
        -e '/^# >>> pTTY >>>$/,/^# <<< pTTY <<<$/d' \
        -e '/^# >>> pTTY shell >>>$/,/^# <<< pTTY shell <<<$/d' \
        -e '/^# >>> pTTY login >>>$/,/^# <<< pTTY login <<<$/d' <<< "${1}x" | without_unmarked_blocks)
    CLEAN_TEXT="${CLEAN_TEXT%x}"
}

# A run that stopped after its last write left the copy. It holds nothing more
# than the file when both are the same without the lines of pTTY.
remove_finished_copy() { # <file>
    local text
    [ -f "$1.before-ptty" ] && read_rc_file "$1" || return 0
    clean_text "$RC_TEXT"; text="$CLEAN_TEXT"
    read_rc_file "$1.before-ptty" || return 0
    clean_text "$RC_TEXT"
    [ "$text" != "$CLEAN_TEXT" ] || rm -f "$1.before-ptty"
}

clean_rc_files() { # <file>...
    local file
    for file in "$@"; do
        if grep -qsxF -- "$file" "$INSTALL_DIR/.made"; then clean_rc_file "$file" made; else clean_rc_file "$file"; fi
    done
}

# A file that pTTY made goes away when it holds nothing else.
clean_rc_file() { # <file> [made]
    [ -f "$1" ] || return 0
    remove_finished_copy "$1"
    if read_rc_file "$1" && ! has_open_block <<< "$RC_TEXT"; then
        clean_text "$RC_TEXT"
        [ "$CLEAN_TEXT" != "$RC_TEXT" ] || return 0
        if [ -n "${2:-}" ] && [ -z "${CLEAN_TEXT//[[:space:]]/}" ] && [ ! -L "$1" ]; then rm -f "$1"
        else write_rc_file "$1" "$CLEAN_TEXT"; fi && echo "   ✓ Removed the pTTY lines from $1" && return
    fi
    echo "   ⚠ Could not change $1. Remove the pTTY lines yourself."
}
