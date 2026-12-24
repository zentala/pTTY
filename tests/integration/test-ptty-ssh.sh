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
    "$WORK/ssh" "$user@127.0.0.1" "$@"
}

show_as() { # prints the call and its output, for the test report
    echo "\$ ssh server ${*:2}"
    as "$@"
    echo "(exit $?)"
}
show() { show_as testuser "$@"; }

# --- `ptty set login on` ----------------------------------------------------

# A person at a terminal: connects, types <text> after <seconds>, reads the answer.
person() { # <user> <seconds> <text> [command on the server]
    local user="$1" wait="$2" text="$3"
    shift 3
    { sleep "$wait"; printf '%s' "$text"; sleep 3; } | TERM="${TERMINAL:-xterm}" timeout $((wait + 12)) \
        "$WORK/ssh" -tt "$user@127.0.0.1" "$@" 2>&1
}
ASK=$'echo "tmux=[$TMUX]"\rexit\r'
gets_a_shell() { # <description> <what they saw>
    check "$1" "a shell outside tmux" "$(grep -q 'tmux=\[\]' <<< "$2" && echo "a shell outside tmux" || echo "$2")"
}
says_goodbye() { # <description>
    check "$1: the note fits, no second shell" "1 1 0" "$(for text in "Console 3 keeps running" "the same ssh command" "normal shell"; do
        grep -ac "$text" "$WORK/said"; done | paste -sd' ')"
}
looks_at() { on_server "su - $1 -c \"tmux list-clients -F '#{client_session}'\""; }
in_place_of_tmux() { on_server 'cat > /usr/bin/tmux && chmod +x /usr/bin/tmux'; }

login_checks() { # <user> <start file>
    local user="$1" file="$2" before said
    before=$(on_server "cat ~$user/$file 2>/dev/null")
    gets_a_shell "$user, off: ssh opens a shell" "$(person "$user" 2 "$ASK")"
    show_as "$user" ptty set login on
    check "$user: the setting is on" on "$(as "$user" ptty set | sed -n 's/^login *\([a-z]*\) .*/\1/p')"

    person "$user" 2 $'\002d' ptty open 3 > /dev/null
    person "$user" 4 $'exit\r' > "$WORK/said" & sleep 3
    check "$user: ssh opens the last console" console-3 "$(looks_at "$user")"
    wait $!
    check "$user: exit ends the connection" 0 $?
    says_goodbye "$user: exit"
    grep -a -A 2 "keeps running" "$WORK/said"
    check "$user: the note says how to empty the console" 1 "$(grep -ac "^Empty it:  come back, then Ctrl+B and R" "$WORK/said")"
    person "$user" 1 $'exit\r' > "$WORK/said"
    check "$user: exit at once ends it too" 0 $?
    says_goodbye "$user: exit at once"
    person "$user" 3 $'\002d' ptty 3 > "$WORK/said"
    says_goodbye "$user: ssh -t HOST ptty 3, Ctrl+B D"

    check "$user: ssh HOST CMD prints only its output" hi "$(as "$user" echo hi 2>&1)"
    check "$user: ssh HOST ptty list" 10 "$(as "$user" ptty list | grep -c ' console-')"
    gets_a_shell "$user: ssh -t HOST bash" "$(person "$user" 2 "$ASK" bash)"
    gets_a_shell "$user: ssh -t HOST bash -l" "$(person "$user" 2 "$ASK" bash -l)"
    said=$(TERMINAL=dumb person "$user" 2 "$ASK")
    gets_a_shell "$user: Emacs" "$said"
    check "$user: pTTY says nothing to Emacs" 0 "$(grep -c "pTTY could not" <<< "$said")"
    gets_a_shell "$user: a terminal inside VS Code" "$(person "$user" 2 "$ASK" 'script -qec "bash -c \"exec -a -$SHELL $SHELL\"" /dev/null')"
    check "$user: VS Code starts its server" "ok ok" "$(printf 'echo ok\nbash -lic "echo ok"\n' | as "$user" -T bash 2> /dev/null | grep -x ok | paste -sd' ')"
    gets_a_shell "$user: a local login" "$( (sleep 2; printf '%s' "$ASK"; sleep 2) | docker exec -i "$NAME" timeout 15 script -qec "su - $user" /dev/null)"
    copies "$user"

    on_server 'mv /usr/bin/tmux /usr/bin/tmux.real'
    said=$(person "$user" 2 "$ASK")
    gets_a_shell "$user: tmux is missing" "$said"
    check "$user: it says why" 1 "$(grep -c 'No console is open, so this is a normal shell' <<< "$said")"
    echo "$said"
    printf '#!/bin/sh\nexit 1\n' | in_place_of_tmux
    gets_a_shell "$user: tmux fails" "$(person "$user" 2 "$ASK")"
    printf '#!/bin/sh\nsleep 100\n' | in_place_of_tmux
    gets_a_shell "$user: tmux does not answer" "$(person "$user" 7 "$ASK")"
    printf '#!/bin/sh\n[ "$1" = attach-session ] || exec tmux.real "$@"\n' | in_place_of_tmux
    gets_a_shell "$user: the console ends at once" "$(person "$user" 2 "$ASK")"
    on_server 'mv /usr/bin/tmux.real /usr/bin/tmux'

    on_server "echo PTTY_LOGIN=off >> ~$user/.config/ptty/config"
    gets_a_shell "$user: off written by hand" "$(person "$user" 2 "$ASK")"
    show_as "$user" ptty set login off
    gets_a_shell "$user, off again: ssh opens a shell" "$(person "$user" 2 "$ASK")"
    check "$user: $file is as it was" "$before" "$(on_server "cat ~$user/$file 2>/dev/null")"
}

# scp, sftp, rsync and git over the same connection.
copies() { # <user>
    echo content > "$WORK/file"
    scp -q -S "$WORK/ssh" "$WORK/file" "$1@127.0.0.1:by-scp"
    echo "put $WORK/file by-sftp" | sftp -q -b - -S "$WORK/ssh" "$1@127.0.0.1" > /dev/null
    rsync -e "$WORK/ssh" "$WORK/file" "$1@127.0.0.1:by-rsync"
    check "$1: scp, sftp and rsync" "content content content" "$(on_server "cat ~$1/by-scp ~$1/by-sftp ~$1/by-rsync" | paste -sd' ')"
    on_server "su - $1 -c 'git init -q repo; git -C repo -c user.name=a -c user.email=a commit -q --allow-empty -m x'"
    check "$1: git" 1 "$(GIT_SSH="$WORK/ssh" git ls-remote "$1@127.0.0.1:repo" | grep -c HEAD)"
}

# shellcheck source=tests/integration/broken-login.sh
source "$ROOT_DIR/tests/integration/broken-login.sh"

echo "building the server image..."
docker build -q -t "$IMAGE" -f "$ROOT_DIR/tests/integration/Dockerfile" "$ROOT_DIR" > /dev/null || exit 1
docker run -d --name "$NAME" -p 127.0.0.1::22 --tmpfs /full:size=8m,mode=1777,exec "$IMAGE" > /dev/null || exit 1
PORT=$(docker port "$NAME" 22 | sed 's/.*://;q')
# A program, because scp, sftp and git take no options for ssh.
printf '#!/bin/sh\nexec ssh -F /dev/null -i "%s" -p %s -o BatchMode=yes -o LogLevel=ERROR -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$@"\n' "$WORK/key" "$PORT" > "$WORK/ssh"
chmod +x "$WORK/ssh"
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
on_server "su - devuser -c 'ptty set login on && bash ~/.tmux-persistent-console/uninstall.sh'" > /dev/null
check "uninstall restores .profile" "" "$(on_server 'diff /etc/skel/.profile ~devuser/.profile')"
check "uninstall restores .bashrc" "" "$(on_server 'diff -B /etc/skel/.bashrc ~devuser/.bashrc')"

# zsh reads only .zshenv when it is not interactive.
on_server 'apt-get update && apt-get install -y zsh rsync && useradd -m -s /bin/zsh zshuser && install -o zshuser /dev/null ~zshuser/.zshrc' > /dev/null 2>&1
authorize zshuser
on_server "su - zshuser -c 'cd /tmp/ptty && CI=1 bash install.sh'" > /dev/null
check "zsh finds ptty over ssh" 10 "$(as zshuser ptty list | grep -c ' console-')"
as zshuser ptty send 5 'echo from-zsh'
check "wait knows an idle zsh" idle "$(as zshuser ptty wait 5 --timeout 10)"
login_checks testuser .profile
login_checks zshuser .zprofile
broken_login_checks
for user in testuser zshuser; do as "$user" ptty set login off > /dev/null; done
show_as zshuser ptty uninstall --yes > "$WORK/said"
cat "$WORK/said"
check "ptty uninstall works without a terminal" "1 1" "$(grep -c '^pTTY is removed' "$WORK/said") $(grep -c '^(exit 0)' "$WORK/said")"
check "ptty uninstall leaves no console and no file" "0 no" "$(on_server "su - zshuser -c 'tmux list-sessions 2> /dev/null' | grep -c '^console-'; [ -e ~zshuser/.tmux-persistent-console ] && echo yes || echo no" | paste -sd' ')"
check "uninstall removes the .zshenv it created" no "$(on_server '[ -e ~zshuser/.zshenv ] && echo yes || echo no')"

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed"
