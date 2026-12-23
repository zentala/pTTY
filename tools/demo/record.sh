#!/bin/bash
# Records the demo on Linux: this checkout in a private HOME and tmux socket,
# with scripted stand-ins for the AI agents. Your own sessions are not touched.
# usage: tools/demo/record.sh [outdir]      then: node render.mjs (see README.md)
set -eu

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
DEMO=/tmp/ptty-demo
MARK=.made-by-record.sh
mkdir -p "${1:-$HERE/out}"
OUT="$(cd "${1:-$HERE/out}" && pwd)"

# tmux silently uses the default socket, so the user's own server, when the folder
# in TMUX_TMPDIR is missing. Hence the check here, and -S in stop_demo.
in_demo() {
    [ -d "$DEMO/tmux" ] || { echo "$DEMO/tmux is missing" >&2; return 1; }
    env -i HOME="$DEMO/home" USER=dev SHELL=/bin/bash TERM=xterm-256color \
        LANG=C.UTF-8 LC_ALL=C.UTF-8 TMUX_TMPDIR="$DEMO/tmux" \
        PATH="$DEMO/home/bin:/usr/local/bin:/usr/bin:/bin" "$@"
}

stop_demo() {
    if [ -L "$DEMO" ] || { [ -e "$DEMO" ] && ! { [ -O "$DEMO" ] && [ -e "$DEMO/$MARK" ]; }; }; then
        echo "$DEMO exists and this script did not make it. Remove it first." >&2
        return 1
    fi
    local socket="$DEMO/tmux/tmux-$(id -u)/default"
    if [ -S "$socket" ]; then tmux -S "$socket" kill-server 2>/dev/null || true; fi
    # The shells that just ended may still write their history.
    rm -rf "$DEMO" 2>/dev/null || { sleep 1; rm -rf "$DEMO"; }
}

prepare() {
    stop_demo || return
    mkdir -m 700 "$DEMO"
    touch "$DEMO/$MARK"
    mkdir -p "$DEMO/home/bin" "$DEMO/home/api" "$DEMO/home/billing" "$DEMO/tmux"
    chmod 700 "$DEMO/tmux"
    local app="$DEMO/home/.tmux-persistent-console"
    cp -r "$ROOT/src" "$app"
    chmod +x "$app"/*.sh
    cp "$app/tmux.conf" "$DEMO/home/.tmux.conf"
    # The prompt and the exit guard, as install.sh would set them up.
    # shellcheck disable=SC2016
    echo 'PATH="$HOME/bin:$PATH"
PS1="\[\e[38;5;78m\]dev@server\[\e[0m\]:\[\e[38;5;39m\]\w\[\e[0m\]$ "
. ~/.tmux-persistent-console/safe-exit.sh' > "$DEMO/home/.bashrc"
    echo '. ~/.bashrc' > "$DEMO/home/.profile"
    # exec -a: tmux shows argv[0] as the running program.
    local agent
    for agent in claude codex vite; do
        cp "$HERE/agents/$agent" "$DEMO/$agent"
        printf '#!/bin/bash\nexec -a %s bash %s/%s\n' "$agent" "$DEMO" "$agent" > "$DEMO/home/bin/$agent"
    done
    chmod +x "$DEMO/home/bin/"*
    declare -f in_demo > "$DEMO/env.sh"
    sed -i "1i DEMO=$DEMO" "$DEMO/env.sh"
    cp "$HERE"/stage/*.sh "$DEMO/"
}

start_consoles() {
    cd "$DEMO/home"
    in_demo bash "$DEMO/home/.tmux-persistent-console/setup.sh" > /dev/null
    in_demo tmux send-keys -t console-1 'cd ~/api; clear; claude' Enter
    in_demo tmux send-keys -t console-2 'cd ~/billing; clear; codex' Enter
    in_demo tmux send-keys -t console-4 'clear; vite' Enter
    sleep 3
}

# The tests source this file for its functions.
[ "${BASH_SOURCE[0]}" = "$0" ] || return 0

python3 "$HERE/scenes.py" "$OUT"
for scene in tour full phone; do
    prepare
    # Slower in the animation: the screen should change once a second at most.
    if [ "$scene" = tour ]; then echo 'export DEMO_PACE=1.1' >> "$DEMO/home/.bashrc"; fi
    start_consoles
    python3 "$HERE/record.py" "$OUT/$scene.json" "$OUT/$scene.jsonl"
done
cd / && stop_demo
echo "Recorded to $OUT"
