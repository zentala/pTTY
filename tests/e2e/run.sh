#!/bin/bash
# End-to-end tests on a real tmux. Linux only; needs bash, tmux and fzf.
#
#   tests/e2e/run.sh                    # test this checkout
#   tests/e2e/run.sh --src DIR          # test another source tree
#   tests/e2e/run.sh -j 1 09 reload     # one at a time, matching scenarios or cases
#
# Exits 1 when a case fails. Skipped cases say why and do not fail the run.

set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(cd "$HERE/../.." && pwd)"
JOBS="$(nproc)"
FILTERS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --src) SRC="$(cd "$2" && pwd)" || exit 2; shift 2 ;;
        -j)    JOBS="$2"; shift 2 ;;
        -*)    sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 2 ;;
        *)     FILTERS+=("$1"); shift ;;
    esac
done
[ -f "$SRC/src/tmux.conf" ] || { echo "no src/tmux.conf in $SRC" >&2; exit 2; }

RESULTS="$(mktemp -d /tmp/ptty-e2e-results-XXXXXX)"
trap 'rm -rf "$RESULTS"' EXIT

# matrix.sh passes OLD in, because its containers have no git.
if [ -z "${OLD:-}" ]; then
    OLD="$RESULTS/old-release"
    mkdir "$OLD"
    "$HERE/lib/old-release.sh" "$OLD" || OLD=""
fi
export OLD

wanted() {
    [ ${#FILTERS[@]} -eq 0 ] && return 0
    local f
    for f in "${FILTERS[@]}"; do [[ "$1" == *"$f"* ]] && return 0; done
    return 1
}

list_cases() {
    local file name
    for file in "$HERE"/scenarios/*.sh; do
        while read -r name; do
            wanted "$(basename "$file" .sh).$name" && printf '%s\0%s\0' "$file" "$name"
        done < <(grep -oE '^test_[a-z0-9_]+' "$file")
    done
}

# Prints one scenario; counts into passed, failed and skipped.
report() {
    local file="$1" base status case_file name
    base="$(basename "$file" .sh)"
    compgen -G "$RESULTS/$base.*.status" > /dev/null || return
    printf '\n%s\n' "$(sed -n '2s/^# //p' "$file")"
    while read -r name; do
        case_file="$RESULTS/$base.$name"
        [ -f "$case_file.status" ] || continue
        status="$(cat "$case_file.status")"
        name="${name#test_}"
        printf '  %-4s  %s%s\n' "${status%% *}" "${name//_/ }" "$([[ "$status" == SKIP* ]] && echo " (${status#SKIP })")"
        case "$status" in
            PASS)  passed=$((passed + 1)) ;;
            SKIP*) skipped=$((skipped + 1)) ;;
            *)     failed=$((failed + 1)); sed 's/^/        | /' "$case_file.log" ;;
        esac
    done < <(grep -oE '^test_[a-z0-9_]+' "$file")
}

echo "$(tmux -V), fzf $(fzf --version 2>/dev/null || echo missing), $(bash -c 'echo "bash $BASH_VERSION"')"
list_cases | xargs -0 -r -n 2 -P "$JOBS" \
    timeout -k 5 240 bash "$HERE/lib/run-case.sh" "$RESULTS" "$SRC"

passed=0 failed=0 skipped=0
for file in "$HERE"/scenarios/*.sh; do report "$file"; done
expected=$(($(list_cases | tr -cd '\0' | wc -c) / 2))
lost=$((expected - passed - failed - skipped))
printf '\n%s passed, %s failed, %s skipped' "$passed" "$failed" "$skipped"
[ "$lost" -gt 0 ] && printf ', %s never finished' "$lost"
echo
[ $((failed + lost)) -eq 0 ] && [ "$passed" -gt 0 ]
