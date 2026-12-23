#!/bin/bash
# changelog-section.sh X.Y.Z - print the changelog text of one version, without
# its heading. Fails when there is none. Used for release notes and pull requests.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

version="${1:?usage: changelog-section.sh X.Y.Z}"
section="$(awk -v heading="## [$version]" '
    /^## \[/ { inside = (index($0, heading) == 1); next }
    inside' CHANGELOG.md)"
[ -n "${section//[[:space:]]/}" ] || { echo "CHANGELOG.md says nothing about $version" >&2; exit 1; }
sed '/./,$!d' <<< "$section"
