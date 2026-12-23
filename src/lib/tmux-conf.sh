#!/bin/bash
# tmux-conf.sh - puts the pTTY config into ~/.tmux.conf and gives the user's own back.
# Sourced by install.sh and uninstall.sh, which set $INSTALL_DIR.
#
# A config that is not from pTTY is moved to ~/.tmux.conf.backup.<date>. So is one
# from pTTY that the user has changed. Nothing the user wrote is ever deleted.

TMUX_CONF="$HOME/.tmux.conf"
TMUX_CONF_MARK="# tmux-persistent-console config"
# src/tmux.conf of 0.2.0 and 0.2.1, which left a copy behind on every upgrade.
OLD_TMUX_CONF_SHA256="151140bcf66bda4daedca4c1d3276e45c11d8f857caba98bdc9a4098b5ad8321"

# True also for a link to a file that is gone.
exists() { [ -e "$1" ] || [ -L "$1" ]; }

# The first versions of pTTY ran from ~/.vps/sessions and were linked, not copied.
links_to_old_install() { [ -L "$1" ] && [[ "$(readlink "$1")" == */.vps/sessions/* || "$(readlink "$1")" == .vps/sessions/* ]]; }

comes_from_ptty() { # <file>
    grep -qsE "^($TMUX_CONF_MARK|[^#]*/\.(vps/sessions|tmux-persistent-console)/)" "$1"
}

# True when nobody has changed the file since install.sh wrote it.
is_unchanged() { # <file>
    local first
    IFS= read -r first 2>/dev/null < "$1" && [ "$first" = "$TMUX_CONF_MARK" ] || return 1
    tail -n +2 "$1" | cmp -s - "$INSTALL_DIR/tmux.conf" ||
        [ "$(tail -n +2 "$1" | sha256sum | cut -d' ' -f1)" = "$OLD_TMUX_CONF_SHA256" ]
}

# A name that is free. It ends in the second it was made in, so wait for the next one.
new_backup_name() {
    local name
    while name="$TMUX_CONF.backup.$(date +%Y%m%d_%H%M%S)"; exists "$name"; do sleep 1; done
    echo "$name"
}

# Before an install. Needs the tmux.conf of the version that is installed now.
set_tmux_conf_aside() {
    local copy
    exists "$TMUX_CONF" || return 0
    if links_to_old_install "$TMUX_CONF"; then rm -f "$TMUX_CONF"; return; fi
    ! is_unchanged "$TMUX_CONF" || return 0
    copy=$(new_backup_name)
    if comes_from_ptty "$TMUX_CONF"; then
        cp "$TMUX_CONF" "$copy" || return
        echo "   You have changed ~/.tmux.conf. Your version is now ~/${copy##*/}"
    else
        # A link moves as a link, so the file in a dotfiles folder is not touched.
        mv "$TMUX_CONF" "$copy" || return
        echo "   Your own tmux config is now ~/${copy##*/}. uninstall-console puts it back."
    fi
}

write_tmux_conf() {
    { echo "$TMUX_CONF_MARK" && cat "$INSTALL_DIR/tmux.conf"; } > "$TMUX_CONF"
}

# Sets OWN_CONF to the user's own config: the one in place, or else the oldest
# backup that is not from pTTY. Deletes backups that hold nothing else, and adds
# the others to KEPT.
find_own_conf() {
    local file
    OWN_CONF=""
    ! exists "$TMUX_CONF" || links_to_old_install "$TMUX_CONF" || comes_from_ptty "$TMUX_CONF" || OWN_CONF="$TMUX_CONF"
    for file in "$TMUX_CONF".backup.[0-9]*_[0-9]*; do
        exists "$file" || continue
        if is_unchanged "$file" || { [ -n "$OWN_CONF" ] && cmp -s "$OWN_CONF" "$file"; }; then rm -f "$file"
        elif comes_from_ptty "$file"; then KEPT+=("~/${file##*/}   a tmux config of pTTY with your changes")
        elif [ -z "$OWN_CONF" ]; then OWN_CONF="$file"
        else KEPT+=("~/${file##*/}   an older tmux config of yours")
        fi
    done
}

# On uninstall. Safe to run again after it stopped half way.
restore_tmux_conf() {
    local copy
    find_own_conf
    [ "$OWN_CONF" != "$TMUX_CONF" ] || return 0
    if [ -e "$TMUX_CONF" ] && ! links_to_old_install "$TMUX_CONF" && ! is_unchanged "$TMUX_CONF"; then
        copy=$(new_backup_name)
        if [ -L "$TMUX_CONF" ]; then cp "$TMUX_CONF" "$copy"; else mv "$TMUX_CONF" "$copy"; fi || return
        KEPT+=("~/${copy##*/}   the tmux config of pTTY with your changes")
    fi
    if [ -z "$OWN_CONF" ]; then
        rm -f "$TMUX_CONF"
        echo "   ✓ Removed ~/.tmux.conf"
        return
    fi
    if [ -L "$TMUX_CONF" ] && [ -e "$TMUX_CONF" ] && ! links_to_old_install "$TMUX_CONF"; then
        # An old installer wrote through this link, into the user's dotfiles.
        cat "$OWN_CONF" > "$TMUX_CONF" && rm -f "$OWN_CONF"
    else
        mv -f "$OWN_CONF" "$TMUX_CONF"
    fi || return
    echo "   ✓ ~/.tmux.conf is your own again"
}
