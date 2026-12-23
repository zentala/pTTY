#!/bin/bash
# Prepares a pTTY release on the dev branch: one commit that bumps every
# embedded version, stamps the changelog and regenerates the hashes. It does not
# tag, push or publish. Merging that commit into main does: see
# .github/workflows/release.yml and scripts/publish-release.sh.
#
# Usage:
#   scripts/release.sh 0.2.2            # make the release commit
#   scripts/release.sh 0.2.2 --dry-run  # print the plan, change nothing
#
# Never edit PTTY_VERSION, MANIFEST_SHA256, SHA256SUMS or tags by hand.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

VERSION="${1:-}"
TAG="v$VERSION"
DRY_RUN=0
[ "${2:-}" = "--dry-run" ] && DRY_RUN=1

# Scripts that show the version to the user.
VERSIONED=(src/mission-control.sh src/help-reference.sh)

die() { echo "release: $*" >&2; exit 1; }

preflight() {
    [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: scripts/release.sh X.Y.Z [--dry-run]"
    [ -z "$(git status --porcelain)" ] || die "the working tree is not clean, commit first"
    local branch; branch="$(git rev-parse --abbrev-ref HEAD)"
    [ "$branch" = dev ] || die "releases are prepared on dev (this is '$branch')"

    git fetch -q --tags origin main dev
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/dev)" ] || die "dev differs from origin/dev, pull or push first"
    git merge-base --is-ancestor origin/main HEAD || die "dev lacks commits from main: git merge origin/main"
    [ -z "$(git ls-remote --tags origin "refs/tags/$TAG")" ] || die "tag $TAG already exists, pick a new version"
    local newest; newest="$(git tag --list 'v[0-9]*' | sort -V | tail -1)"
    [ "$(printf '%s\n%s\n' "$newest" "$TAG" | sort -V | tail -1)" = "$TAG" ] || die "$TAG is older than $newest"
    grep -q '^## \[Unreleased\]' CHANGELOG.md || die "CHANGELOG.md needs a '## [Unreleased]' section, write it first"
}

plan() {
    cat <<PLAN
Release commit for $TAG:
  1. install.sh, ${VERSIONED[*]}: version $VERSION
  2. CHANGELOG.md: [Unreleased] becomes [$VERSION]
  3. SHA256SUMS and its hash in install.sh: regenerated
  4. commit 'chore(release): $TAG' on dev
PLAN
}

make_commit() {
    local file hash changed=(install.sh SHA256SUMS CHANGELOG.md "${VERSIONED[@]}")
    sed -i "s/^PTTY_VERSION=\"[^\"]*\"/PTTY_VERSION=\"$VERSION\"/" install.sh
    sed -i "s/^VERSION=\"[^\"]*\"/VERSION=\"$VERSION\"/" "${VERSIONED[@]}"
    grep -q "^PTTY_VERSION=\"$VERSION\"" install.sh || die "install.sh has no PTTY_VERSION line"
    for file in "${VERSIONED[@]}"; do
        grep -q "^VERSION=\"$VERSION\"" "$file" || die "$file has no VERSION line"
    done
    sed -i "s/^## \[Unreleased\].*/## [$VERSION] — $(date +%Y-%m-%d)/" CHANGELOG.md
    scripts/changelog-section.sh "$VERSION" > /dev/null || die "the changelog section is empty"

    bash tools/gen-sha256sums.sh > /dev/null
    hash="$(sha256sum SHA256SUMS | cut -d' ' -f1)"
    sed -i "s/^MANIFEST_SHA256=\"[0-9a-f]*\"/MANIFEST_SHA256=\"$hash\"/" install.sh
    bash tools/gen-sha256sums.sh --check || die "the regenerated manifest does not match"

    git commit -q -m "chore(release): $TAG" -- "${changed[@]}"
}

preflight
plan
if [ "$DRY_RUN" -eq 1 ]; then
    echo "Dry run, nothing changed."
    exit 0
fi
make_commit
cat <<NEXT
Committed. To publish it, push dev and merge this pull request with a merge commit:
  git push origin dev
  gh pr create --base main --head dev --title "Release $TAG" --body "\$(scripts/changelog-section.sh $VERSION)"
NEXT
