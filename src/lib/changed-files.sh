#!/bin/bash
# changed-files.sh - keeps what the user has changed in a file of pTTY.
# Sourced by install.sh and uninstall.sh, which set $INSTALL_DIR and $UNIT.
#
# $INSTALL_DIR/.files lists what was installed, as sha256sum prints it. A file that
# differs is copied to <file>.changed-<date> before it is replaced or deleted.

SHIPPED="what pTTY installed" # install.sh names the version when there is no list

command -v sha256sum > /dev/null || sha256sum() { shasum -a 256 "$@"; } # macOS

# True also for a link to a file that is gone.
exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Puts a copy of <source> in the place of <target>. After a full disk or a kill the
# target is the old file or the new one, never empty or half. A link is replaced.
put_file() { # <source> <target>
    local new="${2%/*}/.ptty-new.$$"
    if cp "$1" "$new" && mv -f "$new" "$2"; then return 0; fi
    rm -f "$new"
    return 1
}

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
    put_file "$1" "$COPY" || return
    echo "   ~${1#"$HOME"} differs from $SHIPPED. It is kept as ~${COPY#"$HOME"}"
}

# Names in the install folder. A line that leads out of it is not from install.sh.
installed_files() {
    [ ! -f "$INSTALL_DIR/.files" ] || sed 's/^[^ ]* [ *]//' "$INSTALL_DIR/.files" | grep -vE '^/|\.\.' | sort -u
}

# True when .files has the text on stdin under this name.
is_listed() { # <name>
    grep -qsxF -- "$(sha256sum | cut -d' ' -f1)  $1" "$INSTALL_DIR/.files"
}

keep_changed_files() {
    local file
    while read -r file; do
        [ -f "$INSTALL_DIR/$file" ] || continue
        is_listed "$file" < "$INSTALL_DIR/$file" || keep_copy "$INSTALL_DIR/$file" || return
    done < <(installed_files)
    if [ -f "$UNIT" ] && ! is_listed "$UNIT" < "$UNIT"; then
        keep_copy "$UNIT" || return
        KEPT+=("~${COPY#"$HOME"}   the service with your changes")
    fi
}
