#!/bin/bash
# tmux-conf.sh - puts the pTTY config into ~/.tmux.conf and gives the user's own back.
# Sourced by install.sh and uninstall.sh after changed-files.sh.
#
# A config that is not from pTTY is moved to ~/.tmux.conf.backup.<date>, and
# $OWN_CONF_NOTE holds that name (nothing when there was no config). One from pTTY
# that the user has changed is copied there. Nothing the user wrote is ever deleted.

TMUX_CONF="$HOME/.tmux.conf"
TMUX_CONF_MARK="# tmux-persistent-console config"
OWN_CONF_NOTE="$INSTALL_DIR/.own-conf"
# src/tmux.conf of 0.2.0 and 0.2.1, which left a copy behind on every upgrade.
OLD_TMUX_CONF_SHA256="151140bcf66bda4daedca4c1d3276e45c11d8f857caba98bdc9a4098b5ad8321"

# The first versions of pTTY ran from ~/.vps/sessions and were linked, not copied.
links_to_old_install() { [ -L "$1" ] && [[ "$(readlink "$1")" == */.vps/sessions/* || "$(readlink "$1")" == .vps/sessions/* ]]; }

# Every installer has written this line.
comes_from_ptty() { grep -qsxF -- "$TMUX_CONF_MARK" "$1"; } # <file>

# True when nobody has changed the file since install.sh wrote it.
is_unchanged() { # <file>
    local first
    IFS= read -r first 2>/dev/null < "$1" && [ "$first" = "$TMUX_CONF_MARK" ] || return 1
    tail -n +2 "$1" | is_listed tmux.conf ||
        [ "$(tail -n +2 "$1" | sha256sum | cut -d' ' -f1)" = "$OLD_TMUX_CONF_SHA256" ]
}

# On uninstall, before anything is removed. The link that was set aside is looked at
# too: restore_tmux_conf writes the user's own config into its file.
keep_changed_tmux_conf() {
    local file
    for file in "$TMUX_CONF" "$HOME/$(cat "$OWN_CONF_NOTE" 2>/dev/null)"; do
        [ -f "$file" ] && comes_from_ptty "$file" && ! links_to_old_install "$file" || continue
        is_unchanged "$file" || keep_copy "$file" "$TMUX_CONF.backup." || return
    done
}

# Before an install. Needs .files of the version that is installed now.
set_tmux_conf_aside() {
    local copy
    if links_to_old_install "$TMUX_CONF"; then rm -f "$TMUX_CONF"; return; fi
    if ! exists "$TMUX_CONF"; then
        # 0.2.1 kept no note, so after it the question stays open.
        [ -e "$OWN_CONF_NOTE" ] || [ -f "$INSTALL_DIR/setup.sh" ] || : > "$OWN_CONF_NOTE"
        return
    fi
    if [ ! -L "$TMUX_CONF" ] && comes_from_ptty "$TMUX_CONF"; then
        is_unchanged "$TMUX_CONF" || keep_copy "$TMUX_CONF" "$TMUX_CONF.backup."
        return
    fi
    # A link moves as a link, so the file in a dotfiles folder is not touched.
    copy=$(free_name "$TMUX_CONF.backup.")
    echo "${copy##*/}" > "$STAGE/.own-conf" && put_file "$STAGE/.own-conf" "$OWN_CONF_NOTE" && mv "$TMUX_CONF" "$copy" || return
    echo "   Your own ~/.tmux.conf is now ~/${copy##*/}. \`ptty uninstall\` puts it back."
}

# 0.2.1 wrote its config through a link, into the user's dotfiles. When the link was
# set aside like that, it comes back first and restore_tmux_conf repairs its file.
put_overwritten_link_back() {
    local link="$HOME/$(cat "$OWN_CONF_NOTE" 2>/dev/null)"
    [ -L "$link" ] && comes_from_ptty "$link" || return 0
    mv -f "$link" "$TMUX_CONF" && rm -f "$OWN_CONF_NOTE"
}

# Sets OWN_CONF: the user's config in place, or else the one that was there before
# pTTY. Without a note that is the newest backup that is not from pTTY, and a link in
# place is one that 0.2.1 wrote through: THROUGH_LINK=1.
find_own_conf() {
    local file
    OWN_CONF="" THROUGH_LINK=0
    # Uninstalled before: a backup that is left is not what the user has now.
    exists "$TMUX_CONF" || [ -e "$OWN_CONF_NOTE" ] || return 0
    if exists "$TMUX_CONF" && ! links_to_old_install "$TMUX_CONF" && ! comes_from_ptty "$TMUX_CONF"; then
        OWN_CONF="$TMUX_CONF"
        return
    fi
    if [ -e "$OWN_CONF_NOTE" ]; then
        file=$(cat "$OWN_CONF_NOTE")
        [ -n "$file" ] || return 0
        if exists "$HOME/$file"; then OWN_CONF="$HOME/$file"; return; fi
    fi
    if [ ! -e "$OWN_CONF_NOTE" ] || [ -L "$TMUX_CONF" ]; then
        [ ! -L "$TMUX_CONF" ] || links_to_old_install "$TMUX_CONF" || THROUGH_LINK=1
        for file in "$TMUX_CONF".backup.[0-9]*_[0-9]*; do
            ! exists "$file" || comes_from_ptty "$file" || OWN_CONF="$file"
        done
    fi
}

# Deletes backups that hold nothing of their own and adds the others to KEPT.
sort_out_backups() {
    local file
    for file in "$TMUX_CONF".backup.[0-9]*_[0-9]*; do
        exists "$file" && [ "$file" != "$OWN_CONF" ] || continue
        if [ ! -L "$file" ] && { is_unchanged "$file" || cmp -s "$OWN_CONF" "$file"; }; then rm -f "$file"
        elif comes_from_ptty "$file"; then KEPT+=("~/${file##*/}   a tmux config of pTTY with your changes")
        else KEPT+=("~/${file##*/}   another tmux config of yours")
        fi
    done
}

# On uninstall. Safe to run again after it stopped half way.
restore_tmux_conf() {
    put_overwritten_link_back || return
    find_own_conf
    sort_out_backups
    [ "$OWN_CONF" != "$TMUX_CONF" ] || return 0
    if [ -z "$OWN_CONF" ] && [ "$THROUGH_LINK" = 1 ]; then
        KEPT+=("~/.tmux.conf   your link. Its file holds the tmux config of pTTY, and there is no older one")
        return
    fi
    if [ -z "$OWN_CONF" ]; then
        rm -f "$TMUX_CONF"
        echo "   ✓ Removed ~/.tmux.conf"
        return
    fi
    if [ "$THROUGH_LINK" = 1 ]; then
        put_file "$OWN_CONF" "$(readlink -f "$TMUX_CONF")" && rm -f "$OWN_CONF"
    else
        mv -f "$OWN_CONF" "$TMUX_CONF"
    fi || return
    echo "   ✓ Your own ~/.tmux.conf is back. It was ~/${OWN_CONF##*/}"
}
