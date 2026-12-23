#!/bin/bash
# run-case.sh <results dir> <source tree> <scenario file> <case>
# Runs one case in its own home, with its own tmux servers, and cleans up.
# Leaves <case>.status (PASS, FAIL or SKIP reason) and <case>.log behind.

results="$1" SRC="$2" file="$3" name="$4"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d /tmp/ptty-e2e-XXXXXX)"
report="$results/$(basename "$file" .sh).$name"

# shellcheck source=harness.sh
source "$HERE/harness.sh"

# A shell that was just stopped may still write its history: try twice.
finish() { stop_all; rm -rf "$WORK" 2>/dev/null || { sleep 1; rm -rf "$WORK"; }; }
trap finish EXIT
trap 'exit 1' INT TERM

make_home
# shellcheck disable=SC1090
source "$file"
( "$name" ) > "$report.log" 2>&1
case $? in
    0)  echo PASS > "$report.status" ;;
    77) echo "SKIP $(cat "$WORK/skip")" > "$report.status" ;;
    *)  echo FAIL > "$report.status" ;;
esac
exit 0
