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
