#!/bin/bash
# 18. The public one-liner installs a release and refuses a broken one

# What the next release would look like: this tree with fresh hashes, built the
# way scripts/release.sh does it. A stub curl serves it as raw.githubusercontent.com.
build_release() {
    [ -f "$SRC/tools/gen-sha256sums.sh" ] || skip "this tree has no manifest tool"
    RELEASE="$WORK/release"
    mkdir "$RELEASE"
    cp -r "$SRC/src" "$SRC/scripts" "$SRC/tools" "$SRC/install.sh" "$RELEASE/"
    bash "$RELEASE/tools/gen-sha256sums.sh" > /dev/null || fail "no manifest"
    local hash; hash=$(sha256sum "$RELEASE/SHA256SUMS" | cut -d' ' -f1)
    sed -i "s/^MANIFEST_SHA256=.*/MANIFEST_SHA256=\"$hash\"/" "$RELEASE/install.sh"
    version=$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' "$RELEASE/install.sh")
    {
        printf '#!/bin/bash\nroot="%s" tag="v%s"\n' "$RELEASE" "$version"
        cat <<'STUB'
while [ $# -gt 0 ]; do
    case "$1" in -o) out="$2"; shift ;; http*) url="$1" ;; esac
    shift
done
file="$root/${url#https://raw.githubusercontent.com/zentala/pTTY/$tag/}"
[ -f "$file" ] || { echo "curl: (22) The requested URL returned error: 404" >&2; exit 22; }
cp "$file" "$out"
STUB
    } > "$WORK/bin/curl"
    chmod +x "$WORK/bin/curl"
    touch "$HOME/.bashrc"
}

# As `curl ... | bash` does: the script arrives on stdin, in a directory without src/.
one_liner() { (cd "$HOME" && CI=1 bash < "$RELEASE/install.sh") > "$WORK/install.log" 2>&1; }

test_installs_every_file_the_config_uses() {
    build_release
    one_liner || { cat "$WORK/install.log"; fail "the one-liner failed"; }
    local file dir="$HOME/.tmux-persistent-console"
    for file in $(grep -oE '~/.tmux-persistent-console/[A-Za-z0-9_./-]+' "$dir/tmux.conf" | sort -u); do
        [ -f "$HOME/${file#\~/}" ] || fail "tmux.conf uses $file, which was not installed"
    done
    [ -f "$dir/lib/session-list.sh" ] || fail "the manager's library was not installed"
    tmux has-session -t =console-10 || fail "the consoles were not created"
}

test_says_when_a_release_is_being_published() {
    build_release
    rm "$RELEASE/SHA256SUMS"
    not one_liner || fail "it installed without a manifest"
    grep -q "release is being published" "$WORK/install.log" || { cat "$WORK/install.log"; fail "the message does not explain it"; }
    [ ! -e "$HOME/.tmux.conf" ] || fail "it left a half-finished install"
}

test_refuses_a_changed_file() {
    build_release
    echo "# changed after the release" >> "$RELEASE/src/setup.sh"
    not one_liner || fail "it installed a file that does not match its hash"
    grep -q "sha256 mismatch for src/setup.sh" "$WORK/install.log" || { cat "$WORK/install.log"; fail "wrong reason"; }
    [ ! -e "$HOME/.tmux.conf" ] || fail "it left a half-finished install"
}
