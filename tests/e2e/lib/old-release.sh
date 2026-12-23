#!/bin/bash
# old-release.sh <empty directory> - unpack the release that the upgrade cases
# start from. Needs its tag in this clone.

TAG=v0.2.1
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"

git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG" > /dev/null 2>&1 || {
    echo "The upgrade cases need the tag $TAG. Get it with: git fetch --tags" >&2
    exit 1
}
git -C "$ROOT" archive "$TAG" | tar -xf - -C "$1"
