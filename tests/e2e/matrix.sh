#!/bin/bash
# Runs the end-to-end tests on every tmux version pTTY supports. Needs Docker.
#
#   tests/e2e/matrix.sh                       # all four
#   tests/e2e/matrix.sh debian:12             # one of them
#   tests/e2e/matrix.sh --src DIR debian:12   # another source tree
#   tests/e2e/matrix.sh debian:12 -- 09       # arguments after -- go to run.sh

set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
SRC="$ROOT"
# tmux 3.2a, 3.3a, 3.4 and 3.5a
ALL=(ubuntu:22.04 debian:12 ubuntu:24.04 debian:13)
BASES=()
while [ $# -gt 0 ]; do
    case "$1" in
        --src) SRC="$(cd "$2" && pwd)" || exit 2; shift 2 ;;
        --)    shift; break ;;
        -*)    sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 2 ;;
        *)     BASES+=("$1"); shift ;;
    esac
done
[ ${#BASES[@]} -gt 0 ] || BASES=("${ALL[@]}")

# OLD: a directory with the old release, for a checkout without git.
if [ -z "${OLD:-}" ]; then
    OLD="$(mktemp -d)"
    trap 'rm -rf "$OLD"' EXIT
    chmod 755 "$OLD"
    "$HERE/lib/old-release.sh" "$OLD" || exit 2
fi

installer_value() { sed -n "s/^$1=\"\(.*\)\"/\1/p" "$ROOT/install.sh"; }

run_on() {
    local base="$1" image="ptty-e2e:${1//:/-}"; shift
    docker build -q -t "$image" --build-arg BASE="$base" \
        --build-arg GUM_VERSION="$(installer_value GUM_VERSION)" \
        --build-arg GUM_SHA256="$(installer_value GUM_SHA256)" \
        - < "$HERE/Dockerfile" > /dev/null || return
    docker run --rm --init --network none \
        -v "$ROOT:/ptty:ro" -v "$SRC:/src-under-test:ro" -v "$OLD:/old:ro" -e OLD=/old \
        "$image" --src /src-under-test "$@"
}

summary=() status=0
for base in "${BASES[@]}"; do
    printf '\n=== %s\n' "$base"
    if run_on "$base" "$@"; then
        summary+=("PASS  $base")
    else
        summary+=("FAIL  $base"); status=1
    fi
done
printf '\n=== result\n'
printf '%s\n' "${summary[@]}"
exit "$status"
