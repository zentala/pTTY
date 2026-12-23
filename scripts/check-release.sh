#!/bin/bash
# check-release.sh - may this tree become main?
#
# install.sh is served from main, but it downloads the files of tag
# v$PTTY_VERSION and checks them against the hashes it carries. So main must be
# one of two things:
#   - a tree whose installed files are those of the tag that exists already, or
#   - a prepared release: a newer version, fresh hashes, a changelog section.
# Anything else breaks every new install. Needs the tags (git fetch --tags).

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

die() { echo "check-release: $*" >&2; exit 1; }

version="$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' install.sh)"
[ -n "$version" ] || die "install.sh has no PTTY_VERSION"
tag="v$version"
advice="Prepare a release on dev: scripts/release.sh X.Y.Z"

bash tools/gen-sha256sums.sh --check \
    || die "installed files changed after $tag was prepared. $advice"

if git rev-parse -q --verify "refs/tags/$tag" > /dev/null; then
    git diff --quiet "refs/tags/$tag" -- SHA256SUMS \
        || die "installed files differ from the published $tag. $advice"
    echo "OK: installs the published $tag"
    exit 0
fi

newest="$(git tag --list 'v[0-9]*' | sort -V | tail -1)"
[ "$(printf '%s\n%s\n' "$newest" "$tag" | sort -V | tail -1)" = "$tag" ] || die "$tag is older than $newest"
scripts/changelog-section.sh "$version" > /dev/null || die "write the changelog of $version"
echo "OK: merging this publishes $tag"
