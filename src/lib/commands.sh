#!/bin/bash
# commands.sh - the commands that pTTY puts into ~/bin.
# Sourced by install.sh and uninstall.sh after tmux-conf.sh.

# <command>:<script in the install folder>
PTTY_COMMANDS="ptty:ptty setup-console-sessions:setup.sh connect-console:connect.sh
    console-help:help-reference.sh ptty-doctor:doctor.sh uninstall-console:uninstall.sh"

# A script that install.sh wrote, or a link of the first versions.
is_ptty_command() { # <file>
    links_to_old_install "$1" || { [ ! -L "$1" ] && grep -qsE '^exec ~/\.tmux-persistent-console/' "$1"; }
}

# Another program of the same name steps aside until pTTY is uninstalled.
install_commands() {
    local entry file aside
    for entry in $PTTY_COMMANDS; do
        file="$HOME/bin/${entry%:*}"
        if exists "$file" && ! is_ptty_command "$file"; then
            aside="$file.before-ptty"
            ! exists "$aside" || aside+="-$(date +%s)"
            mv "$file" "$aside" || return
            echo "   Your own ~/bin/${file##*/} is now ~/bin/${aside##*/}"
        fi
        rm -f "$file" # a link would be written through
        printf '#!/bin/bash\nexec ~/.tmux-persistent-console/%s "$@"\n' "${entry#*:}" > "$file" &&
            chmod +x "$file" || return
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
