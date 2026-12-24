#!/bin/bash
# Prove that the recorder leaves other people's sessions and files alone.
# Usage, from the repository root. Only in a throwaway container:
#   docker run --rm --init --hostname server -v "$PWD:/ptty:ro" --entrypoint bash \
#       <image with tmux, fzf, git> /ptty/site/capture/check-safety.sh
# RECORD=1 also makes a complete recording and prints it as a tar on stdout.
# RECORD_PARTS="stage" records only those parts: remote, stage, use.
set -u
[ -e /.dockerenv ] || { echo "Run this in a container: it starts decoys in /tmp." >&2; exit 2; }

readonly COPY=/tmp/copy
failed=0
check() { if "${@:2}"; then echo "ok    $1" >&2; else echo "FAIL  $1" >&2; failed=1; fi; }
stage() { (cd "$COPY/site/capture" && python3 -c "import stage; stage.$1()" 2>&1); }
# shellcheck disable=SC2329  # the checks are called through "$@"
decoy_lives() { env -u TMUX_TMPDIR tmux has-session -t decoy 2>/dev/null; }
# shellcheck disable=SC2329  # the checks are called through "$@"
foreign_file_lives() { [ "$(cat /home/dev/foreign 2>/dev/null)" = "keep me" ]; }
# shellcheck disable=SC2329  # the checks are called through "$@"
nothing_left() { [ ! -e /home/dev ] && [ ! -e /tmp/ptty-site-demo ]; }

cp -R /ptty "$COPY" && cd / || exit 1
git config --global --add safe.directory '*'
tmux new-session -d -s decoy

# 1. The state that ended the default server: HOME is there, the socket folder is not.
mkdir /home/dev && echo "keep me" > /home/dev/foreign
said=$(stage prepare)
check "a foreign /home/dev stops the recorder" grep -q "did not make it" <<< "$said"
check "the session on the default socket survives" decoy_lives
check "the foreign file survives" foreign_file_lives
rm -r /home/dev

# 2. A foreign demo folder.
mkdir /tmp/ptty-site-demo && said=$(stage prepare)
check "a foreign demo folder stops the recorder" grep -q "did not make it" <<< "$said"
check "the foreign demo folder survives" test -d /tmp/ptty-site-demo
rmdir /tmp/ptty-site-demo

# 3. What a stopped run leaves: marked folders, one of them already gone.
stage prepare
rm -r /tmp/ptty-site-demo
stage clean_up
check "the rest of a stopped run is removed" nothing_left
check "the session on the default socket survives that" decoy_lives

# 4. A complete run.
if [ "${RECORD:-}" = 1 ]; then
    # shellcheck disable=SC2086  # the parts are separate words
    python3 "$COPY/site/capture/capture.py" ${RECORD_PARTS:-} >&2 || failed=1
    check "a complete run leaves nothing behind" nothing_left
    check "a complete run leaves the default server alone" decoy_lives
    check "only the default server is left" [ "$(pgrep -c '^tmux')" = 1 ]
    tar -C "$COPY/site/src/data" -c .
fi
exit "$failed"
