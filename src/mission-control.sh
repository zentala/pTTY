#!/bin/bash
# Manager (F11): every console with what runs in it and a live preview.
# Runs inside a popup opened by popup.sh:  mission-control.sh <unused> <client>

# Without a UTF-8 locale fzf draws the symbols of the list wrong.
case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) ;;
    *) unset LC_ALL; export LC_CTYPE=C.UTF-8 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/session-list.sh
source "$SCRIPT_DIR/lib/session-list.sh"

# Preview mode: fzf runs "$0 --preview <session>" for the highlighted row. The
# name arrives as an argument, never as text a shell parses again.
live_preview() {
    local target="=$1:" rows="${FZF_PREVIEW_LINES:-20}" screen last=""
    while screen=$(tmux capture-pane -ep -t "$target" 2>/dev/null); do
        # $() already dropped the empty lines below the last output.
        screen=$(tail -n "$rows" <<< "$screen")
        if [ "$screen" != "$last" ]; then
            # Clear and redraw in place: fzf treats ESC[2J as "start over".
            printf '\033[2J%s\033[0m\n' "$screen"
            last="$screen"
        fi
        sleep 0.5
    done
    echo "This console is closed. Press Enter to start it again."
}

if [ "${1:-}" = "--preview" ]; then
    live_preview "${2:-}"
    exit 0
fi

# Every tmux command below names this client. Without a name tmux takes the most
# recently active one, and keys typed in a popup do not count as activity.
CLIENT="${2:-}"
CURRENT_SESSION=$(tmux list-clients -F '#{client_name} #{client_session}' 2>/dev/null \
    | grep -F -- "$CLIENT " | head -1)
CURRENT_SESSION="${CURRENT_SESSION#* }"

fzf_version_ge() {
    local have
    have=$(fzf --version | cut -d' ' -f1)
    [ "$(printf '%s\n%s\n' "$1" "$have" | sort -V | head -1)" = "$1" ]
}

# Prints the pressed key on line 1 and the chosen row on line 2.
pick_console() {
    local rows="$1" pos="$2"
    local opts=(
        --ansi --reverse --no-sort --cycle --delimiter=$'\t' --with-nth=2..
        --prompt="find > " --no-info --height=100%
        --header=$'Enter open  ^R reset  ^D leave\n '
        --expect="ctrl-r,ctrl-d,f1,f2,f3,f4,f5,f6,f7,f8,f9,f10"
        --color="fg+:255,bg+:237,hl:214,hl+:214,pointer:39,prompt:39,header:246,border:240,gutter:-1"
    )
    # Start on the console you came from (needs a newer fzf than some distros ship).
    fzf_version_ge 0.36.0 && opts+=(--bind="load:pos($pos)")
    fzf_version_ge 0.33.0 && opts+=(--no-separator)
    fzf_version_ge 0.52.0 && opts+=(--highlight-line)
    fzf_version_ge 0.58.0 && opts+=(--pointer="▌")
    # A small screen gets the full width for the list, without a preview.
    local cols size="right:60%"
    cols=$(tput cols)
    if [ "$cols" -ge 90 ]; then
        [ "$cols" -lt 130 ] && size="right:50%"
        fzf_version_ge 0.56.0 && size="$size:noinfo"
        opts+=(--preview="bash '$SCRIPT_DIR/mission-control.sh' --preview {1}" --preview-window="$size")
        fzf_version_ge 0.58.0 && opts+=(--preview-border=left)
    fi
    fzf "${opts[@]}" <<< "$rows"
}

open_console() {
    wake_session "$1"
    tmux switch-client -c "$CLIENT" -t "=$1"
}

leave() {
    local note=()
    [[ "$CURRENT_SESSION" =~ ^console-([1-9]|10)$ ]] && note=(-E "exec bash ~/.tmux-persistent-console/leave.sh ${BASH_REMATCH[1]}")
    tmux detach-client -t "$CLIENT" "${note[@]}"
}

main() {
    if ! command -v fzf &>/dev/null; then
        echo "The manager needs fzf. Install it with: sudo apt-get install fzf"
        echo "Ctrl+F1..F10 work without it."
        read -rsn1
        return 1
    fi

    local rows pos picked key session
    while true; do
        rows=$(build_session_list)
        pos=$(cut -f1 <<< "$rows" | grep -nxF "$CURRENT_SESSION" | cut -d: -f1)
        picked=$(pick_console "$rows" "${pos:-1}") || return 0
        key=$(head -1 <<< "$picked")
        session=$(parse_session_from_line "$(sed -n 2p <<< "$picked")")
        case "$key" in
            f[0-9]*) open_console "console-${key#f}"; return ;;
            ctrl-d)  leave; return ;;
            ctrl-r)  bash "$SCRIPT_DIR/restart-confirm.sh" "$session" ;;
            *)       open_console "$session"; return ;;
        esac
    done
}

main
