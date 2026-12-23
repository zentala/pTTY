#!/bin/bash
# ptty over plain ssh: a fresh install on Ubuntu with a real sshd, reached with
# `ssh host ptty ...`, the way another machine or an agent does it. Needs docker.

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
IMAGE="ptty-ssh-test:$$"
NAME="ptty-ssh-test-$$"
WORK=$(mktemp -d)
cleanup() {
    docker rm -f "$NAME" > /dev/null 2>&1
    docker rmi "$IMAGE" > /dev/null 2>&1
    rm -rf "$WORK"
}
trap cleanup EXIT

FAILURES=0
CHECKS=0

check() { # <description> <expected> <actual>
    CHECKS=$((CHECKS + 1))
    if [ "$2" = "$3" ]; then echo "ok: $1"; return; fi
    printf 'FAIL: %s\n--- expected\n%s\n--- got\n%s\n' "$1" "$2" "$3"
    FAILURES=$((FAILURES + 1))
}

on_server() { docker exec -i "$NAME" bash -c "$1"; }

# Lets this machine's throwaway key in as <user>.
authorize() {
    on_server "install -d -m 700 -o $1 -g $1 ~$1/.ssh &&
        cat > ~$1/.ssh/authorized_keys && chown $1 ~$1/.ssh/authorized_keys" < "$WORK/key.pub"
}

as() { # <user> <command>...
    local user="$1"
    shift
    ssh -F /dev/null -i "$WORK/key" -p "$PORT" -o BatchMode=yes -o LogLevel=ERROR \
        -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$user@127.0.0.1" "$@"
}

show() { # prints the call and its output, for the test report
    echo "\$ ssh server $*"
    as testuser "$@"
    echo "(exit $?)"
}

echo "building the server image..."
docker build -q -t "$IMAGE" -f "$ROOT_DIR/tests/docker/Dockerfile.server" "$ROOT_DIR" > /dev/null || exit 1
docker run -d --name "$NAME" -p 127.0.0.1::22 "$IMAGE" > /dev/null || exit 1
PORT=$(docker port "$NAME" 22 | sed 's/.*://;q')
ssh-keygen -q -t ed25519 -N '' -f "$WORK/key"
for _ in {1..60}; do on_server 'pgrep -x sshd' > /dev/null && break; sleep 0.5; done
authorize testuser

check ".bashrc has the PATH block at the top" "# >>> pTTY path >>>" "$(as testuser head -1 .bashrc)"
show ptty list
check "ten consoles" 10 "$(as testuser ptty list | grep -c ' console-')"
check "JSON arrives as UTF-8 without a locale" 1 "$(on_server \
    "su - testuser -c \"tmux select-pane -t =console-2: -T 'Zażółć'\"" ; as testuser ptty list --json | grep -c '"title":"Zażółć"')"

show ptty send 5 "'echo hello from another machine; sleep 2'"
show ptty wait 5
show ptty read 5 --new
check "the second --new read is empty" "" "$(as testuser ptty read 5 --new)"
check "stdin goes through ssh" 0 "$(printf 'echo pasted-line\n' | as testuser ptty send 5 -; echo $?)"
as testuser ptty wait 5 > /dev/null
check "--new prints only what was pasted since" yes \
    "$(as testuser ptty read 5 --new | grep -qx pasted-line && echo yes)"
show ptty wait 5 --for text --match never --timeout 1
check "the exit code comes back" 124 "$(as testuser ptty wait 5 --for text --match never --timeout 1 2> /dev/null; echo $?)"
check "ssh without -t cannot attach" 1 "$(as testuser ptty open 5 2> /dev/null; echo $?)"
check "ssh -t attaches" 1 "$( (sleep 3; printf '\002d') | TERM=xterm as testuser -tt ptty open 5 > /dev/null 2>&1 &
    sleep 2; on_server "su - testuser -c 'tmux display-message -p -t =console-5: \"#{session_attached}\"'")"

# Installing again adds nothing; uninstalling gives .bashrc back.
on_server "su - devuser -c 'cd /tmp/ptty && CI=1 bash install.sh'" > /dev/null
check "one PATH block after a second install" 1 "$(on_server "grep -c '>>> pTTY path' ~devuser/.bashrc")"
on_server "su - devuser -c 'bash ~/.tmux-persistent-console/uninstall.sh'" > /dev/null
check "uninstall restores .bashrc" "" "$(on_server 'diff -B /etc/skel/.bashrc ~devuser/.bashrc')"

# zsh reads only .zshenv when it is not interactive.
on_server 'apt-get update && apt-get install -y zsh && useradd -m -s /bin/zsh zshuser' > /dev/null 2>&1
authorize zshuser
on_server "su - zshuser -c 'cd /tmp/ptty && CI=1 bash install.sh'" > /dev/null
check "zsh finds ptty over ssh" 10 "$(as zshuser ptty list | grep -c ' console-')"
as zshuser ptty send 5 'echo from-zsh'
check "wait knows an idle zsh" idle "$(as zshuser ptty wait 5 --timeout 10)"
on_server "su - zshuser -c 'bash ~/.tmux-persistent-console/uninstall.sh'" > /dev/null
check "uninstall removes the .zshenv it created" no "$(on_server '[ -e ~zshuser/.zshenv ] && echo yes || echo no')"

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed"
