#!/bin/bash
# 35. `ptty update`, and the notice that a new version is out

source "$HERE/home.sh"
source "$HERE/release.sh"

NOTICE="New version: ptty update"
OLD_VERSION=$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' "$SRC/install.sh")
curl_is() { printf '#!/bin/bash\necho "$*" >> "%s/curl.log"\n%s\n' "$WORK" "$1" > "$WORK/bin/curl"; }
questions() { grep -c main/install.sh "$WORK/curl.log" 2> /dev/null; }
asked() { [ "$(questions)" = "$1" ]; }

# update <exit code> <text> [option]: one line, on stderr when it failed.
update() {
    local code
    (cd "$HOME" && env -u TMUX "$HOME/bin/ptty" update ${3:+"$3"}) > "$WORK/out" 2> "$WORK/err"; code=$?
    cat "$WORK/out" "$WORK/err" > "$WORK/said"
    [ "$code" = "$1" ] || fail "exit code $code: $(cat "$WORK/said")"
    grep -qF -- "$2" "$WORK/said" || fail "it does not say '$2': $(cat "$WORK/said")"
    [ "$code" = 0 ] || [ ! -s "$WORK/out" ] || [ -z "${3:-}" ] || fail "an error on stdout: $(cat "$WORK/out")"
    [ -z "${3:-}" ] || [ "$(wc -l < "$WORK/said")" = 1 ] || fail "more than one line: $(cat "$WORK/said")"
}
version_is() { [ "$("$HOME/bin/ptty" version)" = "pTTY v$1" ] || fail "the version is $("$HOME/bin/ptty" version), not $1"; }

test_update_installs_the_new_version_and_ends_nothing() {
    install "$SRC"
    run_in 2 "sleep 1000"
    expect "a program runs" running 2 sleep
    local pid; pid=$(pane_info 2 '#{pane_pid}')
    build_release 99.0.0
    update 0 "pTTY v99.0.0 is out, you have v$OLD_VERSION. Update with: ptty update" --check
    version_is "$OLD_VERSION"
    update 0 "pTTY v$OLD_VERSION is now v99.0.0."
    version_is 99.0.0
    running 2 sleep && [ "$(pane_info 2 '#{pane_pid}')" = "$pid" ] || fail "the program has ended"
    update 0 "pTTY v99.0.0 is current." --check
}

test_current_and_newer_versions_stay() {
    install "$SRC"
    build_release
    snapshot > "$WORK/before"
    update 0 "pTTY v$OLD_VERSION is current." --check
    update 0 "pTTY v$OLD_VERSION is current."
    build_release 0.0.9
    update 0 "pTTY v$OLD_VERSION is newer than the published v0.0.9." --check
    update 0 "pTTY v$OLD_VERSION is newer than the published v0.0.9."
    diff "$WORK/before" <(snapshot) || fail "it changed something"
}

test_no_network_and_rubbish_change_nothing() {
    install "$SRC"
    snapshot > "$WORK/before"
    local answer
    for answer in 'exit 6' 'exit 28' \
        'echo "<html>Please log in</html>" > "${!#}"' ': > "${!#}"' 'head -c 9000 /dev/urandom > "${!#}"' \
        'echo "PTTY_VERSION=\"\$(touch ~/run)\"" > "${!#}"' 'echo "PTTY_VERSION=\"99.0\"" > "${!#}"'; do
        curl_is "$answer"
        update 1 "ptty: no answer with a version from GitHub" --check
        update 1 "ptty: no answer with a version from GitHub"
    done
    diff "$WORK/before" <(snapshot) || fail "it changed something"
    grep -q -- "--connect-timeout 3 --max-time 5 " "$WORK/curl.log" || fail "the check has no time limit"
}

test_an_update_that_fails_keeps_the_old_version() {
    install "$SRC"
    build_release 99.0.0
    rm "$RELEASE/src/leave.sh"
    update 1 "has stopped, see above. Run it again: ptty update"
    version_is "$OLD_VERSION"
}

# The installer stops at the first file in lib, after the status bar and the version.
full_disk() {
    printf '#!/bin/bash\ncase "${!#}" in */.tmux-persistent-console/lib/*) echo "cp: No space left on device" >&2; exit 1 ;; esac\nexec /bin/cp "$@"\n' > "$WORK/bin/cp"
    chmod +x "$WORK/bin/cp"
}

# The version is in the ninth file of the list, so it is new long before the rest.
test_an_update_that_stops_halfway_is_finished_by_the_next() {
    install "$SRC"
    build_release 99.0.0
    printf '\n# from the new version\n' >> "$RELEASE/src/lib/commands.sh"
    seal_release
    full_disk
    update 1 "has stopped, see above. Run it again: ptty update"
    version_is 99.0.0
    not grep -q "from the new version" "$HOME/.tmux-persistent-console/lib/commands.sh" || fail "the update did not stop halfway"
    not "$HOME/bin/ptty-doctor" > "$WORK/said" || fail "the doctor finds nothing"
    grep -q "has stopped halfway" "$WORK/said" || fail "the doctor says: $(cat "$WORK/said")"
    rm "$WORK/bin/cp"
    update 0 "has stopped halfway. Finish it with: ptty update" --check
    update 0 "is now v99.0.0."
    grep -q "from the new version" "$HOME/.tmux-persistent-console/lib/commands.sh" || fail "old files stay"
    update 0 "pTTY v99.0.0 is current."
}

# GitHub answers with an old copy for a while.
test_an_old_answer_does_not_hide_a_stopped_update() {
    install "$SRC"
    build_release 99.0.0
    full_disk
    update 1 "has stopped, see above. Run it again: ptty update"
    rm "$WORK/bin/cp"
    build_release 98.0.0
    update 1 "has stopped halfway, and GitHub still answers with v98.0.0. Try again later" --check
    update 1 "has stopped halfway, and GitHub still answers with v98.0.0. Try again later"
    version_is 99.0.0
}

# stopped_and_repeated [option...]: the second run gets no options.
stopped_and_repeated() {
    full_disk
    (cd "$SRC" && CI=1 bash install.sh "$@") > "$WORK/install.log" 2>&1 && fail "it did not stop"
    [ -e "$HOME/.tmux-persistent-console/.no-systemd" ] || fail "the choice about systemd is not kept"
    rm "$WORK/bin/cp"
    install "$SRC"
    grep -qx PTTY_ICONS=on "$HOME/.config/ptty/config" || fail "the icons are gone"
}

test_a_stopped_installation_keeps_the_choices() {
    touch "$HOME/.bashrc"
    stopped_and_repeated --no-systemd --icons on
}

test_a_stopped_upgrade_from_v0_2_1_keeps_the_icons() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    touch "$HOME/.bashrc"
    install "$OLD"
    stopped_and_repeated
}

open_help() { key C-F12; expect "help opens" sees "github.com/zentala/pTTY"; }
close_help() { type_text q; expect "help closes" not sees "github.com/zentala/pTTY"; }

test_the_help_tells_about_a_new_version() {
    install "$SRC"
    build_release 99.0.0
    # The network is slow: the help neither waits for it nor ends the question.
    sed -i '2i sleep 2' "$WORK/bin/curl"
    attach a 80x24
    open_help
    not sees "$NOTICE" || fail "it knows a version before it has asked"
    close_help
    expect "the answer arrives after the help is closed" grep -qsx 99.0.0 "$HOME/.local/state/ptty/.newest"
    open_help
    sees "$NOTICE" || fail "no notice"
    sees SWITCH || fail "the first line is not on the screen"
    close_help
    asked 1 || fail "it asked $(questions) times in a day"
    attach b 40x50; open_help; sees "$NOTICE" || fail "no notice on a phone"; close_help
    touch -d "25 hours ago" "$HOME/.local/state/ptty/.newest"
    open_help; close_help
    expect "it asks again on the next day" asked 2
    "$HOME/bin/ptty" update > /dev/null || fail "the update failed"
    open_help
    not sees "$NOTICE" || fail "the notice stays after the update"
}

test_offline_the_help_asks_once_and_says_nothing() {
    install "$SRC"
    curl_is 'exit 6'
    attach a 80x24
    open_help; close_help
    expect "it asks" asked 1
    open_help
    not sees "$NOTICE" || fail "a notice without an answer"
    close_help
    holds "it does not ask again" asked 1
}

test_updates_off() {
    install "$SRC"
    build_release 99.0.0
    mkdir -p "$HOME/.local/state/ptty"; echo 98.0.0 > "$HOME/.local/state/ptty/.newest"
    touch -d "3 days ago" "$HOME/.local/state/ptty/.newest"
    "$HOME/bin/ptty" set updates off | grep -q "only when you run: ptty update" || fail "it does not say what off means"
    attach a 80x24
    open_help
    not sees "$NOTICE" || fail "a notice although it is off"
    close_help
    "$HOME/bin/ptty-doctor" > "$WORK/said"
    not grep -q "is out" "$WORK/said" || fail "the doctor asked"
    [ ! -e "$WORK/curl.log" ] || fail "it asked: $(cat "$WORK/curl.log")"
    update 0 "pTTY v99.0.0 is out" --check
}

test_the_doctor() {
    install "$SRC"
    "$HOME/bin/ptty-doctor" > "$WORK/said" || fail "offline is a problem: $(cat "$WORK/said")"
    grep -q "^ ! GitHub does not say" "$WORK/said" || fail "no hint: $(cat "$WORK/said")"
    build_release 99.0.0
    "$HOME/bin/ptty-doctor" > "$WORK/said" || fail "a new version is a problem: $(cat "$WORK/said")"
    grep -q "^ ! pTTY v99.0.0 is out. Update with: ptty update" "$WORK/said" || fail "no hint: $(cat "$WORK/said")"
    build_release
    "$HOME/bin/ptty-doctor" > "$WORK/said"
    grep -q "✓ pTTY v$OLD_VERSION is current" "$WORK/said" || fail "it says: $(cat "$WORK/said")"
}
