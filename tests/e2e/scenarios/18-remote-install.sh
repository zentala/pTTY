#!/bin/bash
# 18. The public one-liner installs a release and refuses a broken one

source "$HERE/release.sh"

# As `curl ... | bash` does: the script arrives on stdin, in a directory without src/.
one_liner() { (cd "$HOME" && CI=1 bash < "$RELEASE/install.sh") > "$WORK/install.log" 2>&1; }

test_installs_every_file() {
    build_release
    one_liner || { cat "$WORK/install.log"; fail "the one-liner failed"; }
    local file dir="$HOME/.tmux-persistent-console"
    for file in $(grep -oE '~/.tmux-persistent-console/[A-Za-z0-9_./-]+' "$dir/tmux.conf" | sort -u); do
        [ -f "$HOME/${file#\~/}" ] || fail "tmux.conf uses $file, which was not installed"
    done
    # No file is left out on purpose. If one ever is, name it here.
    local wrong; wrong="$(diff -rq "$SRC/src" "$dir" | grep -v "^Only in $dir")"
    [ -z "$wrong" ] || fail "not installed as released: $wrong"
    cmp "$SRC/scripts/doctor.sh" "$dir/doctor.sh" || fail "doctor.sh was not installed"
    tmux has-session -t =console-4 || fail "the consoles were not created"
}

test_names_the_causes_of_a_failed_download() {
    build_release
    rm "$RELEASE/SHA256SUMS"
    not one_liner || fail "it installed without a manifest"
    local cause
    for cause in "network is down" "release may be on its way"; do
        grep -q "$cause" "$WORK/install.log" || { cat "$WORK/install.log"; fail "it does not say: $cause"; }
    done
    [ ! -e "$HOME/.tmux.conf" ] || fail "it left a half-finished install"
}

# Whoever can change a file can change the list of hashes too.
test_refuses_a_changed_list_of_hashes() {
    build_release
    echo "# changed after the release" >> "$RELEASE/src/setup.sh"
    bash "$RELEASE/tools/gen-sha256sums.sh" > /dev/null
    not one_liner || fail "it trusts a list that does not match the installer"
    grep -q "manifest sha256 mismatch" "$WORK/install.log" || { cat "$WORK/install.log"; fail "wrong reason"; }
    [ ! -e "$HOME/.tmux-persistent-console" ] || fail "it left files behind"
}

test_refuses_a_changed_file() {
    build_release
    echo "# changed after the release" >> "$RELEASE/src/setup.sh"
    not one_liner || fail "it installed a file that does not match its hash"
    grep -q "sha256 mismatch for src/setup.sh" "$WORK/install.log" || { cat "$WORK/install.log"; fail "wrong reason"; }
    [ ! -e "$HOME/.tmux.conf" ] || fail "it left a half-finished install"
}

# The installer looks for packages only outside a container, and these tests run in one.
# The package manager reads what the installer left on standard input, as pacman does.
one_liner_without() { # <missing program> <status of the package manager>
    build_release
    sed -i 's|/\.dockerenv|/not-in-a-container|' "$RELEASE/install.sh"
    grep -q not-in-a-container "$RELEASE/install.sh" || fail "the test does not switch the check off"
    printf '#!/bin/bash\nexec "$@"\n' > "$WORK/bin/sudo"
    printf '#!/bin/bash\necho "$*" >> "%s/apt.log"\ncat > "%s/eaten"\nexit %s\n' "$WORK" "$WORK" "$2" > "$WORK/bin/apt-get"
    chmod +x "$WORK/bin/apt-get"
    hide_commands "$1" systemctl
    (cd "$HOME" && env -u CI -u CONTAINER bash < "$RELEASE/install.sh") > "$WORK/install.log" 2>&1
}

# Rocky has no fzf, a user may have no sudo. Only the manager needs it.
test_installs_without_fzf() {
    command -v fzf > /dev/null || skip "fzf is not installed"
    one_liner_without fzf 100 || { cat "$WORK/install.log"; fail "without fzf it does not install"; }
    grep -q "fzf could not be installed" "$WORK/install.log" || { cat "$WORK/install.log"; fail "it does not say what is missing"; }
    grep -qx update "$WORK/apt.log" || fail "it did not refresh the package lists first: $(cat "$WORK/apt.log")"
    [ ! -s "$WORK/eaten" ] || fail "the package manager read a part of the installer: $(head -c 200 "$WORK/eaten")"
    tmux has-session -t =console-4 || fail "the consoles were not created"
}

test_stops_without_tmux() {
    not one_liner_without tmux 100 || fail "it installed without tmux"
    grep -q "tmux could not be installed" "$WORK/install.log" || { cat "$WORK/install.log"; fail "wrong reason"; }
    [ ! -e "$HOME/.tmux-persistent-console" ] || fail "it left files behind"
}

# The connection breaks during the download.
test_half_an_installer_does_nothing() {
    build_release
    head -c 20000 "$RELEASE/install.sh" > "$WORK/half.sh"
    not eval '(cd "$HOME" && CI=1 bash < "$WORK/half.sh") > "$WORK/install.log" 2>&1' || fail "it ends with 0"
    [ -z "$(ls -A "$HOME" | grep -v '^\.bashrc$')" ] || fail "it did something: $(ls -A "$HOME")"
    not grep -q INSTALLER "$WORK/install.log" || fail "it started: $(cat "$WORK/install.log")"
}
