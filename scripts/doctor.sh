#!/bin/bash
# doctor.sh - says what is wrong with this pTTY install and which command fixes it.
#
#   ptty doctor              for the screen
#   ptty doctor --markdown   for an issue on GitHub
#
# `ptty-doctor` is the same, for when `ptty` itself does not start.
#
# Ends with 1 when something is broken. Hints do not count. It changes nothing, and
# prints no user name, session name or content of your files.

set -u

INSTALL_DIR="$HOME/.tmux-persistent-console"
DIR="$INSTALL_DIR" # for ptty-update.sh
UNIT="$HOME/.config/systemd/user/tmux-console.service"
INSTALL="curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash -s -- --update"
BELL_HELP="https://github.com/zentala/pTTY/blob/main/docs/AGENTS.md#make-the-ai-cli-ring-the-bell"
COMMANDS="ptty setup-console-sessions connect-console console-help ptty-doctor uninstall-console"

RED="" GREEN="" YELLOW="" NC="" BULLET=" " TICK=""
broken=0

case "${1:-}" in
    "")         [ ! -t 1 ] || { RED=$'\e[31m' GREEN=$'\e[32m' YELLOW=$'\e[33m' NC=$'\e[0m'; } ;;
    --markdown) BULLET="- " TICK='`' ;;
    *)          echo "Usage: ptty doctor [--markdown]"; [ "$1" = --help ] || [ "$1" = -h ]; exit $(($? * 2)) ;;
esac

line() { printf '%s%s%s%s %s\n' "$BULLET" "$1" "$2" "$NC" "$3"; }
fix()  { printf '%s  Fix: %s%s%s\n' "${BULLET//?/ }" "$TICK" "$1" "$TICK"; }
ok()   { line "$GREEN" "✓" "$1"; }
bad()  { line "$RED" "✗" "$1"; fix "$2"; broken=$((broken + 1)); }
hint() { line "$YELLOW" "!" "$1. ${2:-}"; }

exists() { [ -e "$1" ] || [ -L "$1" ]; }
old_link() { [ -L "$1" ] && [[ "$(readlink "$1")" == *.vps/sessions/* ]]; }
at_least() { [ "$(printf '%s\n' "$2" "$1" | sort -V | head -n 1)" = "$2" ]; } # <have> <need>
command -v sha256sum > /dev/null || sha256sum() { shasum -a 256 "$@"; } # macOS

check_programs() {
    local version
    if ! command -v tmux > /dev/null; then
        bad "tmux is missing" "sudo apt-get install tmux"
    else
        version=$(tmux -V); version="${version#tmux }"
        if [[ "$version" == [a-z]* ]]; then ok "tmux $version, a build from source"
        elif ! at_least "$version" 3.2; then bad "tmux $version is too old, pTTY needs 3.2" "sudo apt-get install --only-upgrade tmux"
        elif ! at_least "$version" 3.4; then hint "tmux $version" "Clicks on tabs need tmux 3.4, Shift+Enter needs 3.5"
        elif ! at_least "$version" 3.5; then hint "tmux $version" "Shift+Enter needs tmux 3.5"
        else ok "tmux $version"; fi
    fi
    if ! command -v fzf > /dev/null; then
        bad "fzf is missing, so the manager (Ctrl+F11) does not open" "sudo apt-get install fzf"
        return
    fi
    version=$(fzf --version | cut -d' ' -f1)
    if at_least "$version" 0.36; then ok "fzf $version"
    else hint "fzf $version" "With 0.36 or newer the manager starts on the console you came from"; fi
}

check_files() {
    local wrong
    if [ ! -d "$INSTALL_DIR" ]; then bad "pTTY is not installed" "$INSTALL"; return; fi
    if [ ! -f "$INSTALL_DIR/.files" ]; then bad "This is an old version, or its installation stopped" "$INSTALL"; return; fi
    [ ! -e "$INSTALL_DIR/.unfinished" ] || bad "An installation or update has stopped halfway" "$INSTALL"
    wrong=$(cd "$INSTALL_DIR" && LC_ALL=C sha256sum -c <(grep -v "  /" .files) 2> /dev/null | sed -n 's/: FAILED.*//p' | paste -sd' ' -)
    if [ -n "$wrong" ]; then bad "Installed files are missing or changed: $wrong" "$INSTALL"
    else ok "All $(grep -vc "  /" "$INSTALL_DIR/.files") installed files are in place"; fi
}

# In a shell of its own, because a damaged library must not stop the doctor.
check_version() {
    local version said
    said=$(. "$INSTALL_DIR/lib/config.sh" && . "$INSTALL_DIR/lib/ptty-update.sh" && is_on updates || exit 0
        version=$(installed_version)
        if ! ask_for_version; then echo "unknown"
        elif is_newer "$PUBLISHED" "$version"; then echo "$PUBLISHED"
        else echo "current $version"; fi) 2> /dev/null
    case "$said" in
        "")        ;;
        unknown)   hint "GitHub does not say whether a new version is out" "Is this server online?" ;;
        current*)  ok "pTTY v${said#* } is current" ;;
        *)         hint "pTTY v$said is out" "Update with: ptty update" ;;
    esac
}

check_commands() {
    local name file wrong="" dead=""
    for name in $COMMANDS; do
        file="$HOME/bin/$name"
        { [ -x "$file" ] && grep -qs '^exec ~/\.tmux-persistent-console/' "$file"; } || wrong+=" $name"
    done
    for file in "$HOME"/bin/*; do
        if old_link "$file"; then dead+=" ${file##*/}"; fi
    done
    [ -z "$dead" ] || bad "Links in ~/bin point to an old version:$dead" "$INSTALL"
    if [ -n "$wrong" ]; then bad "Commands in ~/bin are missing or not from pTTY:$wrong" "$INSTALL"
    else ok "The commands are in ~/bin"; fi
    [[ ":$PATH:" == *":$HOME/bin:"* ]] || hint "~/bin is not on the PATH of this shell" "Open a new one"
}

check_tmux_conf() {
    local conf="$HOME/.tmux.conf" first=""
    if old_link "$conf" || grep -qs '^[^#]*\.vps/sessions/' "$conf"; then bad "~/.tmux.conf points to an old version" "$INSTALL"; return; fi
    if [ ! -e "$conf" ]; then bad "~/.tmux.conf is missing" "$INSTALL"; return; fi
    IFS= read -r first < "$conf"
    if [ "$first" != "# tmux-persistent-console config" ]; then bad "~/.tmux.conf is not from pTTY" "$INSTALL"
    elif tail -n +2 "$conf" | cmp -s - "$INSTALL_DIR/tmux.conf"; then ok "~/.tmux.conf is from this version"
    else hint "~/.tmux.conf has changes" "An update sets your version aside as ~/.tmux.conf.backup.<date>"; fi
}

lingers() { loginctl show-user "$(id -un)" 2> /dev/null | grep -q '^Linger=yes'; }

tmux_is_in_the_service() { grep -qs 'tmux-console\.service' "/proc/$(tmux display-message -p '#{pid}' 2> /dev/null)/cgroup"; }

check_service() {
    local name=tmux-console.service
    if grep -qs '\.vps/sessions/' "$UNIT" || old_link "$UNIT"; then bad "The service starts an old version" "$INSTALL"; return; fi
    if [ -f "$INSTALL_DIR/.no-systemd" ] && tmux_is_in_the_service && ! lingers; then
        bad "The consoles run in the service of an older version, and programs in them end when you log out" 'sudo loginctl enable-linger $USER'
        return
    fi
    if [ -f "$INSTALL_DIR/.no-systemd" ]; then ok "Installed without the service. After a reboot a console starts when you open it"; return; fi
    if ! command -v systemctl > /dev/null; then
        hint "This system has no systemd" "Run setup-console-sessions after a reboot"
        return
    fi
    if ! cmp -s "$INSTALL_DIR/tmux-console.service" "$UNIT"; then bad "The service file is missing or changed" "$INSTALL"
    elif ! systemctl --user is-enabled --quiet $name 2> /dev/null; then bad "The service is off" "systemctl --user enable --now $name"
    elif ! systemctl --user is-active --quiet $name; then bad "The service does not run" "systemctl --user start $name"
    else ok "The service runs"; fi
    if lingers; then ok "The consoles start after a reboot, before you log in"
    else bad "Lingering is off, so systemd ends your programs when you log out" 'sudo loginctl enable-linger $USER'; fi
}

check_running_tmux() {
    local n count keys missing=""
    count=$(tmux list-sessions -F '#{session_name}' 2> /dev/null | grep -cE '^console-([1-9]|10)$')
    if [ "$count" -eq 0 ]; then bad "No console runs" "~/bin/setup-console-sessions"; return; fi
    ok "Consoles that run: $count of 10. The others are asleep and start when you open them"
    keys=$(tmux list-keys -T root)
    for n in {1..10}; do grep -qE " C-F$n +new-session .*-s console-$n( |$)" <<< "$keys" || missing+=" Ctrl+F$n"; done
    grep -qE ' C-F11 .*/\.tmux-persistent-console/popup\.sh manager' <<< "$keys" || missing+=" Ctrl+F11"
    grep -qE ' C-F12 .*/\.tmux-persistent-console/popup\.sh help' <<< "$keys" || missing+=" Ctrl+F12"
    if [ -n "$missing" ]; then bad "The running tmux does not know these keys:$missing" "tmux source-file ~/.tmux.conf"
    else ok "The running tmux knows the keys"; fi
}

# <program> <name> <settings file> <pattern of a setting that rings the bell>
check_bell() {
    command -v "$1" > /dev/null || return 0
    if grep -qsE "$4" "$HOME/$3"; then ok "$2 rings the bell when it needs you"
    else hint "$2 does not ring the bell, so its tab cannot show that it needs you" "Settings: $BELL_HELP"; fi
}

check_programs
check_files
check_version
check_commands
check_tmux_conf
check_service
! command -v tmux > /dev/null || check_running_tmux
check_bell claude "Claude Code" .claude/settings.json '"terminal_bell"|terminalSequence'
check_bell codex "Codex CLI" .codex/config.toml '^[[:space:]]*notification_method[[:space:]]*=[[:space:]]*"bel"'
check_bell gemini "Gemini CLI" .gemini/settings.json '"notificationMethod"[[:space:]]*:[[:space:]]*"bell"'
[ ! -d "$HOME/.vps/sessions" ] || hint "~/.vps/sessions belongs to an old version" "Delete it when you need nothing from it"

echo
if [ "$broken" -eq 0 ]; then echo "pTTY is fine."; else echo "Problems: $broken. Run the fixes from top to bottom."; exit 1; fi
