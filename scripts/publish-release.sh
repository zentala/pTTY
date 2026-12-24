#!/bin/bash
# publish-release.sh - tag HEAD and publish it as a GitHub release.
# Run by .github/workflows/release.yml on every push to main; not for people.
#
# Does nothing when the version in install.sh is released already. When a run died
# half way, the next one finishes the job, also from a later commit of main.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

die() { echo "::error::$*" >&2; exit 1; }

version="$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' install.sh)"
tag="v$version"
head="$(git rev-parse HEAD)"
repo="${GITHUB_REPOSITORY:-zentala/pTTY}"

git fetch -q --tags origin
scripts/check-release.sh || die "main does not fit $tag, see the line above. New installs may fail until this is fixed"
if git rev-parse -q --verify "refs/tags/$tag" > /dev/null; then
    if gh release view "$tag" --repo "$repo" > /dev/null 2>&1; then
        echo "$tag is already released, nothing to do."
        exit 0
    fi
else
    # Until the tag exists the public installer gets a 404, so this comes first.
    git -c user.name="github-actions[bot]" \
        -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
        tag -a "$tag" -m "pTTY $tag"
    git push -q origin "refs/tags/$tag"
    echo "Tagged $head as $tag."
fi

# GitHub may serve a new tag late: it caches a 404 for about five minutes.
url="https://raw.githubusercontent.com/$repo/$tag/SHA256SUMS"
for ((attempt = 1; ; attempt++)); do
    curl -fsSL "$url" | cmp -s - SHA256SUMS && break
    [ "$attempt" -lt 72 ] || die "$url does not serve the manifest of $tag"
    sleep "${RETRY_SECONDS:-5}"
done
echo "$tag serves SHA256SUMS."

# Not a pipe: gh would publish a release with empty notes when the section is missing.
notes="$(scripts/changelog-section.sh "$version")" || die "$tag has a tag but no release: add its changelog section"
gh release create "$tag" --repo "$repo" --verify-tag --title "pTTY $tag" --notes-file - <<< "$notes"
echo "Published $tag."
