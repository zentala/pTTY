#!/bin/bash
# changed-files.sh - keeps what the user has changed in a file of pTTY.
# Sourced by install.sh and uninstall.sh, which set $INSTALL_DIR and $UNIT.
#
# $INSTALL_DIR/.files lists what was installed, as sha256sum prints it. A file that
# differs is copied to <file>.changed-<date> before it is replaced or deleted.

command -v sha256sum > /dev/null || sha256sum() { shasum -a 256 "$@"; } # macOS

# True also for a link to a file that is gone.
exists() { [ -e "$1" ] || [ -L "$1" ]; }

# A name that is free. It ends in the second it was made in, so wait for the next one.
free_name() { # <start of the name>
    local name
    while name="$1$(date +%Y%m%d_%H%M%S)"; exists "$name"; do sleep 1; done
    echo "$name"
}

# Sets COPY. A run that stopped half way may have made the same copy already.
keep_copy() { # <file> [start of the name]
    local start="${2:-$1.changed-}"
    for COPY in "$start"*; do
        if [ ! -L "$COPY" ] && cmp -s "$1" "$COPY"; then return 0; fi
    done
    COPY=$(free_name "$start")
    cp "$1" "$COPY" || { rm -f "$COPY"; return 1; }
    echo "   You have changed ~${1#"$HOME"}. Your version is now ~${COPY#"$HOME"}"
}

# Names in the install folder. A line that leads out of it is not from install.sh.
installed_files() {
    [ ! -f "$INSTALL_DIR/.files" ] || sed 's/^[^ ]* [ *]//' "$INSTALL_DIR/.files" | grep -vE '^/|\.\.' | sort -u
}

keep_changed_files() {
    local file hash
    while read -r file; do
        [ -f "$INSTALL_DIR/$file" ] || continue
        hash=$(sha256sum < "$INSTALL_DIR/$file" | cut -d' ' -f1)
        grep -qxF -- "$hash  $file" "$INSTALL_DIR/.files" || keep_copy "$INSTALL_DIR/$file" || return
    done < <(installed_files)
    if [ -f "$UNIT" ] && ! cmp -s "$UNIT" "$INSTALL_DIR/tmux-console.service"; then
        keep_copy "$UNIT" || return
        KEPT+=("~${COPY#"$HOME"}   the service with your changes")
    fi
}
