#!/bin/bash
# Help (F12): one screen, no scrolling at 80x24, closes with any key. On a screen
# too small for it the arrows and the wheel scroll, and any other key closes.
# Runs inside a popup opened by popup.sh.

VERSION="0.3.0"  # `ptty version` prints it too; only scripts/release.sh changes it

# Without a UTF-8 locale bash counts the bytes of an arrow, and the columns shift.
case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) ;;
    *) unset LC_ALL; export LC_CTYPE=C.UTF-8 ;;
esac

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The help must open without these too.
# shellcheck source=lib/config.sh
source "$DIR/lib/config.sh" 2> /dev/null
# shellcheck source=lib/ptty-update.sh
source "$DIR/lib/ptty-update.sh" 2> /dev/null

B=$'\033[1m'; CYAN=$'\033[1;38;5;39m'; DIM=$'\033[38;5;246m'; OFF=$'\033[0m'
CAP=$'\033[38;5;255;48;5;238m'

# keycap <key> <text>: a key drawn as a cap, padded so the texts line up.
keycap() {
    local pad=$((14 - ${#1}))
    printf ' %s %s %s%*s%s' "$CAP" "$1" "$OFF" "$pad" "" "$2"
}

# Two sections side by side. On a narrow screen the right one waits in $below
# and end_pair prints it under the left one.
heads() {
    if [ "$COLS" -lt 76 ]; then
        printf ' %s%s%s\n' "$CYAN" "$1" "$OFF"; below=" $CYAN$2$OFF"
    else
        printf ' %s%-39s%s%s\n' "$CYAN" "$1" "$2" "$OFF"
    fi
}

row() {
    keycap "$1" "$2"
    if [ "$COLS" -lt 76 ]; then
        below+=$'\n'"$(keycap "$3" "$4")"
    else
        printf '%*s' $((22 - ${#2})) ""; keycap "$3" "$4"
    fi
    echo
}

end_pair() {
    [ "$COLS" -lt 76 ] && printf '\n%s\n' "$below"
    echo
}

# Clicks on the status bar need tmux 3.4.
click="open a tab"; menu="tab menu"
tmux_version=$(tmux display-message -p '#{version}' 2>/dev/null || tmux -V | cut -d' ' -f2)
if [ "$(printf '3.4\n%s\n' "${tmux_version#next-}" | sort -V | head -1)" != "3.4" ]; then
    click="needs tmux 3.4"; menu="needs tmux 3.4"
fi

render() {
    heads "SWITCH" "MANAGE"
    row "Ctrl+F1-F10" "console 1-10"     "Ctrl+F11"   "all consoles"
    row "Ctrl+Shift+← →" "previous, next awake" "Ctrl+B R"   "reset this console"
    row "Ctrl+B 1-0"  "if F-keys fail"   "Ctrl+Alt+R" "repair the screen"
    end_pair
    heads "LEAVE" "MOUSE"
    row "exit"        "leave, keep all"  "Click"      "$click"
    row "Ctrl+B D"    "same, in any program" "Right-click" "$menu"
    row "Lost SSH?"   "just reconnect"   "Wheel"      "scroll back"
    row '\exit'       "really end the shell" "Shift+drag" "select to copy"
    end_pair
    # Every line fits 37 columns on a narrow screen, so no word breaks there.
    local nl="" more=" " sep=" · "
    [ "$COLS" -lt 76 ] && { nl=$'\n'; more=$'\n      '; sep=$'\n '; }
    printf ' %sTABS%s%s Asleep consoles start when opened.%s\n' "$CYAN" "${nl:- }" "$DIM" "$OFF"
    printf ' \033[1;38;5;16;48;5;39m F1 %s you are here  \033[1;38;5;114m F2 %s running  %s \033[1;38;5;16;48;5;214m F3 %s needs you %s F4 %s idle \033[38;5;239m F5 %s asleep\n' \
        "$OFF" "$OFF" "$nl" "$OFF" "$DIM" "$OFF" "$OFF"
    echo
    printf ' %sWHAT SURVIVES%s\n' "$CYAN" "$OFF"
    printf ' %sYes%s  lost SSH, closed laptop,%snew network: programs go on.\n' "$B" "$OFF" "$more"
    printf ' %sNo%s   server reboot: the consoles%sstart again, empty.\n' "$B" "$OFF" "$more"
    echo
    local note="ptty doctor checks the setup"
    [ -z "$(known_update 2> /dev/null)" ] || note=$'\033[38;5;214m'"New version: ptty update$DIM"
    printf ' %spTTY v%s%s%s%sgithub.com/zentala/pTTY%s' "$DIM" "$VERSION" "$sep" "$note" "$sep" "$OFF"
}

# Mouse tracking makes a click and the wheel arrive as input. Ctrl+C in
# console-help must give the cursor and the mouse back too.
take_input() {
    trap give_back_input EXIT
    trap 'exit 130' INT
    printf '\033[?25l\033[?1000h\033[?1006h'
}
give_back_input() {
    # The rest of a click or an arrow key would land in the shell (console-help).
    while read -rsn1 -t 0.02; do :; done
    printf '\033[?1000l\033[?1006l\033[?25h'
}

# Sets $key to one key with all its bytes, and leaves the next key for later: a
# held arrow sends many at once.
read_key() {
    local byte
    IFS= read -rsn1 key || return
    [ "$key" = $'\033' ] || return 0
    while IFS= read -rsn1 -t 0.02 byte; do
        key+="$byte"
        [[ "$key" =~ ^.(\[[0-9\;\<]*[^0-9\;\<\[]|O.|[^O\[])$ ]] && break
    done
    return 0
}

# Not less: there Esc does not close, and a finger on a phone does not scroll.
scroll_page() {
    local lines rows last top=0
    mapfile -t lines <<< "$page"
    while true; do
        rows=$(($(tput lines) - 1))
        last=$((${#lines[@]} > rows ? ${#lines[@]} - rows : 0))
        top=$((top > last ? last : top < 0 ? 0 : top))
        printf '\033[H'
        printf '%s\033[K\n' "${lines[@]:top:rows}"
        printf ' %sarrows scroll, other keys close%s\033[J' "$DIM" "$OFF"
        read_key || return
        case "$key" in
            $'\033[A' | $'\033OA') top=$((top - 1)) ;;
            $'\033[B' | $'\033OB') top=$((top + 1)) ;;
            $'\033[<64;'*)   top=$((top - 3)) ;; # the wheel
            $'\033[<65;'*)   top=$((top + 3)) ;;
            $'\033[5~')      top=$((top - rows)) ;;
            $'\033[6~')      top=$((top + rows)) ;;
            *) return ;;
        esac
    done
}

COLS=$(tput cols)
page=$(render)
check_in_background 2> /dev/null
clear
take_input
if [ "$(wc -l <<< "$page")" -gt "$(tput lines)" ]; then
    scroll_page
    clear
else
    printf '%s' "$page"
    read_key
fi
