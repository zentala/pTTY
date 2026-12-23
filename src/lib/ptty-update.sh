#!/bin/bash
# ptty-update.sh - is there a newer version, and `ptty update`.
# Sourced by ptty, the help and ptty-doctor after config.sh. They set $DIR to the
# install folder. Everything here reads one public file and sends nothing.

UPDATE_URL="https://raw.githubusercontent.com/zentala/pTTY/main/install.sh"
# Holds the newest version that the background check has seen. The date of the file is
# the date of that check. No reader of `ptty read --as` can have a name with a dot.
UPDATE_NOTE="${XDG_STATE_HOME:-$HOME/.local/state}/ptty/.newest"

# help-reference.sh holds a version that scripts/release.sh keeps current.
installed_version() { sed -n 's/^VERSION="\([^"]*\)".*/\1/p' "$DIR/help-reference.sh"; }

is_version() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; }

is_newer() { # <version> <than this one>
    [ "$1" != "$2" ] && [ "$(printf '%s\n' "$1" "$2" | sort -V | tail -n 1)" = "$1" ]
}

# Sets PUBLISHED. Without a version in the answer it was a login page or an error.
fetch_installer() { # <file> <longest time in seconds>
    curl -fsSL --connect-timeout 3 --max-time "$2" "$UPDATE_URL" -o "$1" 2> /dev/null || return
    PUBLISHED=$(LC_ALL=C sed -n 's/^PTTY_VERSION="\(.*\)"$/\1/p' "$1")
    is_version "$PUBLISHED"
}

# Sets PUBLISHED, in 5 seconds at most.
ask_for_version() {
    local file status
    file=$(mktemp) || return
    fetch_installer "$file" 5
    status=$?
    rm -f "$file"
    return $status
}

# For the help: prints the version that the last check has found, when it is newer.
known_update() {
    local newest
    is_on updates && read -r newest 2> /dev/null < "$UPDATE_NOTE" && is_version "$newest" &&
        is_newer "$newest" "$(installed_version)" && echo "$newest"
}

# Once a day, also when nobody answers. It outlives the popup of the help.
check_in_background() {
    is_on updates && [ -z "$(find "$UPDATE_NOTE" -mtime -1 2> /dev/null)" ] || return 0
    (
        trap '' HUP
        umask 077
        mkdir -p "${UPDATE_NOTE%/*}" && touch "$UPDATE_NOTE" && ask_for_version &&
            echo "$PUBLISHED" > "$UPDATE_NOTE"
    ) < /dev/null > /dev/null 2>&1 &
}

cmd_update() {
    local folder installed unfinished=""
    [ $# -eq 0 ] || [ "$*" = --check ] || usage_error "update takes only --check."
    command -v curl > /dev/null || die 1 "update needs curl."
    installed=$(installed_version)
    folder=$(mktemp -d) || die 1 "cannot write to ${TMPDIR:-/tmp}."
    # shellcheck disable=SC2064
    trap "rm -rf '$folder'" EXIT
    fetch_installer "$folder/install.sh" "$([ $# -gt 0 ] && echo 5 || echo 60)" ||
        die 1 "no answer with a version from GitHub. Is this server online?"
    # The version is in one file, so after an installation that stopped it says nothing
    # about the others.
    [ "$PUBLISHED" != "$installed" ] || [ ! -e "$DIR/.unfinished" ] || unfinished=1
    if [ -n "$unfinished" ] && [ $# -gt 0 ]; then
        echo "The installation of pTTY v$installed has stopped halfway. Finish it with: ptty update"
    elif [ -z "$unfinished" ] && [ "$PUBLISHED" = "$installed" ]; then
        echo "pTTY v$installed is current."
    elif is_newer "$installed" "$PUBLISHED"; then
        # GitHub can answer with an old copy for some minutes after a release.
        [ ! -e "$DIR/.unfinished" ] ||
            die 1 "the installation of v$installed has stopped halfway, and GitHub still answers with v$PUBLISHED. Try again later: ptty update"
        echo "pTTY v$installed is newer than the published v$PUBLISHED."
    elif [ $# -gt 0 ]; then
        echo "pTTY v$PUBLISHED is out, you have v$installed. Update with: ptty update"
    else
        # In a folder without src/, or it would install the files that lie there.
        (cd "$folder" && bash install.sh --update) ||
            die 1 "the update from v$installed to v$PUBLISHED has stopped, see above. Run it again: ptty update"
        [ -z "$unfinished" ] || installed="$installed, half installed,"
        echo "pTTY v$installed is now v$PUBLISHED. The programs in the consoles keep running."
    fi
}
