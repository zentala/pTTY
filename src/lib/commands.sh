#!/bin/bash
# commands.sh - the commands that pTTY puts into ~/bin.
# Sourced by install.sh and uninstall.sh after changed-files.sh and tmux-conf.sh.

# <command>:<script in the install folder>
PTTY_COMMANDS="ptty:ptty setup-console-sessions:setup.sh connect-console:connect.sh
    console-help:help-reference.sh ptty-doctor:doctor.sh uninstall-console:uninstall.sh"

# A script that install.sh wrote, or a link of the first versions.
is_ptty_command() { # <file>
    links_to_old_install "$1" || { [ ! -L "$1" ] && grep -qsE '^exec ~/\.tmux-persistent-console/' "$1"; }
}

# Copies a command of pTTY that the user has changed.
keep_changed_command() { # <file>
    local as_written='^#!/bin/bash'$'\n''exec ~/\.tmux-persistent-console/[a-z-]+(\.sh)? "\$@"$'
    if ! is_ptty_command "$1" || [ -L "$1" ] || [[ "$(cat "$1")" =~ $as_written ]]; then return 0; fi
    keep_copy "$1" || return
    KEPT+=("~/bin/${COPY##*/}   the command with your changes")
}

keep_changed_commands() {
    local entry
    for entry in $PTTY_COMMANDS; do keep_changed_command "$HOME/bin/${entry%:*}" || return; done
}

# Another program of the same name steps aside until pTTY is uninstalled.
install_commands() {
    local entry file aside
    keep_changed_commands || return
    for entry in $PTTY_COMMANDS; do
        file="$HOME/bin/${entry%:*}"
        if exists "$file" && ! is_ptty_command "$file"; then
            aside="$file.before-ptty"
            ! exists "$aside" || aside+="-$(date +%s)"
            mv "$file" "$aside" || return
            echo "   Your own ~/bin/${file##*/} is now ~/bin/${aside##*/}"
        fi
        printf '#!/bin/bash\nexec ~/.tmux-persistent-console/%s "$@"\n' "${entry#*:}" > "$STAGE/.command" &&
            chmod +x "$STAGE/.command" && put_file "$STAGE/.command" "$file" || return
    done
}

# Adds to KEPT what is left under the name of the command.
remove_command() { # <command>
    local file="$HOME/bin/$1" aside
    ! is_ptty_command "$file" || rm -f "$file"
    if exists "$file.before-ptty" && ! exists "$file"; then mv "$file.before-ptty" "$file"; fi
    for aside in "$file".before-ptty*; do
        ! exists "$aside" || KEPT+=("~/bin/${aside##*/}   your own $1 from before pTTY")
    done
}
