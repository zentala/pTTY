#!/bin/bash
# rc-files.sh - what pTTY adds to the start files of a shell, and takes out again.
# Sourced by install.sh and uninstall.sh. A file is always written in place,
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
    awk '/^# >>> pTTY( path)? >>>$/ { bad = bad || open; open = 1 }
         /^# <<< pTTY( path)? <<<$/ { open = 0 }
         END { exit !(bad || open) }'
}

# Sets CLEAN_TEXT to the text without the lines of pTTY.
clean_text() { # <text>
    CLEAN_TEXT=$(sed -e '/^# >>> pTTY path >>>$/,/^# <<< pTTY path <<<$/d' \
        -e '/^# >>> pTTY >>>$/,/^# <<< pTTY <<<$/d' <<< "${1}x" | without_unmarked_blocks)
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

# A file that install.sh made goes away when it holds nothing else.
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
