#!/bin/bash
# release.sh - for the scenarios that download pTTY. Sourced by them. A stub named curl
# stands in for GitHub, so no test needs a network.

# After any change in $RELEASE: the hashes that the installer checks.
seal_release() {
    bash "$RELEASE/tools/gen-sha256sums.sh" > /dev/null || fail "no manifest"
    local hash; hash=$(sha256sum "$RELEASE/SHA256SUMS" | cut -d' ' -f1)
    sed -i "s/^MANIFEST_SHA256=.*/MANIFEST_SHA256=\"$hash\"/" "$RELEASE/install.sh"
}

# What the next release would look like: this tree with fresh hashes, built the way
# scripts/release.sh does it. The stub serves it as main and as the tag of its version.
build_release() { # [version]
    [ -f "$SRC/tools/gen-sha256sums.sh" ] || skip "this tree has no manifest tool"
    RELEASE="$WORK/release"
    rm -rf "$RELEASE"; mkdir "$RELEASE"
    cp -r "$SRC/src" "$SRC/scripts" "$SRC/tools" "$SRC/install.sh" "$RELEASE/"
    if [ -n "${1:-}" ]; then
        sed -i "s/^PTTY_VERSION=.*/PTTY_VERSION=\"$1\"/" "$RELEASE/install.sh"
        sed -i "s/^VERSION=\"[^\"]*\"/VERSION=\"$1\"/" "$RELEASE/src/help-reference.sh"
    fi
    seal_release
    version=$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' "$RELEASE/install.sh")
    {
        printf '#!/bin/bash\nroot="%s" tag="v%s"\necho "$*" >> "%s/curl.log"\n' "$RELEASE" "$version" "$WORK"
        cat <<'STUB'
while [ $# -gt 0 ]; do
    case "$1" in -o) out="$2"; shift ;; http*) url="$1" ;; esac
    shift
done
file="${url#https://raw.githubusercontent.com/zentala/pTTY/}"
case "$file" in "$tag"/*) file="$root/${file#"$tag/"}" ;; main/*) file="$root/${file#main/}" ;; esac
[ -f "$file" ] || { echo "curl: (22) The requested URL returned error: 404" >&2; exit 22; }
cp "$file" "$out"
STUB
    } > "$WORK/bin/curl"
    chmod +x "$WORK/bin/curl"
    touch "$HOME/.bashrc"
}
