#!/bin/bash
# pTTY - One-line installer
# curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash

# With `curl ... | bash` this script is the standard input. The braces around all of it
# make bash read it to the end first. So no command here can swallow the rest of it, and
# half a download runs nothing.
{
set -e
umask 022
trap 'echo "[pTTY] Install failed at line $LINENO. pTTY may be half installed: fix the error above, then run the installer again." >&2' ERR

PTTY_VERSION="0.2.1"
MIN_TMUX_VERSION="3.2"

# Remote files are pinned to a tagged release by default (integrity-verified
# against SHA256SUMS below). Set PTTY_REF=main for a dev install that tracks
# the branch tip (unverified against the pinned MANIFEST_SHA256 — expect the
# manifest check to fail unless you also override MANIFEST_SHA256).
PTTY_REF="${PTTY_REF:-v$PTTY_VERSION}"

# sha256 of the SHA256SUMS manifest at $PTTY_REF, generated with
# tools/gen-sha256sums.sh. Every remote-downloaded file is verified against
# entries in that manifest before it is made executable.
MANIFEST_SHA256="3beda5d631b1b08446a14625930f2c324eddcedebc286314748eea15519f4dfd"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Parse flags
DRY_RUN=0
NO_SYSTEMD=0
UPDATE_MODE=0
ICONS=""
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run|-n) DRY_RUN=1 ;;
        --no-systemd) NO_SYSTEMD=1 ;;
        --update|-u) UPDATE_MODE=1 ;;
        --icons)
            ICONS="${2:-}"
            [ "$ICONS" = on ] || [ "$ICONS" = off ] || { echo "--icons must be on or off." >&2; exit 2; }
            shift ;;
        --version|-V) echo "pTTY v$PTTY_VERSION"; exit 0 ;;
        --help|-h)
            cat <<EOF
Usage: install.sh [--dry-run] [--update] [--no-systemd] [--icons on|off] [--version] [--help]

  --dry-run     Show what would happen without changing anything
  --update      Refresh an existing install: do not install fzf, replace the
                installed files, delete those of older versions, reload the
                live tmux config (sessions keep running). An install without
                the systemd service stays without it.
  --no-systemd  Skip systemd user service setup and create sessions directly
  --icons on|off  Icons in the status bar. Without this a new install asks, and
                leaves them off when nobody can answer
  --version     Print version and exit
  --help        This help

One-liner install:
  curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash
EOF
            exit 0
            ;;
    esac
    shift
done

# Configuration
INSTALL_DIR="$HOME/.tmux-persistent-console"
BIN_DIR="$HOME/bin"
UNIT="$HOME/.config/systemd/user/tmux-console.service"
[ "$UPDATE_MODE" -eq 0 ] || [ ! -f "$INSTALL_DIR/.no-systemd" ] || NO_SYSTEMD=1

# What goes into $INSTALL_DIR. Keep tools/gen-sha256sums.sh in step.
FILES=(
    setup.sh connect.sh tmux.conf tmux-console.service uninstall.sh safe-exit.sh leave.sh login.sh
    help-reference.sh status-format-v4.tmux mission-control.sh popup.sh
    restart-confirm.sh restart-session.sh ptty doctor.sh
    lib/session-list.sh lib/ptty-common.sh lib/ptty-list.sh lib/ptty-read.sh
    lib/ptty-send.sh lib/ptty-wait.sh lib/ptty-set.sh lib/config.sh
    lib/rc-files.sh lib/changed-files.sh lib/tmux-conf.sh lib/commands.sh
    lib/ptty-update.sh
)
# What earlier versions put there. An upgrade deletes these.
RETIRED=(
    click-session.sh console-help.sh console-help-old-backup.sh help-console.sh
    help-console-old-backup.sh shortcuts-popup.sh status-bar.sh status-bar-legacy.sh
    status-format-v3.tmux theme-config.sh
    tui/tui-core.sh tui/tui-dialogs.sh tui/tui-list.sh tui/tui-menu.sh tui/tui-status.sh
)

echo -e "${BLUE}==================================="
echo -e "  pTTY INSTALLER v$PTTY_VERSION"
echo -e "===================================${NC}"
echo ""

if [ "$DRY_RUN" -eq 1 ]; then
    echo -e "${YELLOW}DRY-RUN MODE — would perform:${NC}"
    echo "  1. Install missing deps:           tmux, fzf (via apt/yum/pacman/brew, with sudo)"
    echo "  2. Create directories:             $INSTALL_DIR, $BIN_DIR"
    echo "  3. Copy scripts:                   src/* → $INSTALL_DIR/, and ask whether your terminal shows icons"
    echo "  4. Install tmux.conf:              $INSTALL_DIR/tmux.conf → ~/.tmux.conf (your own is kept)"
    echo "  5. Add PATH + safe-exit hooks to:  ~/.bashrc, ~/.zshrc, ~/.zshenv"
    echo "  6. Install systemd user service:   ~/.config/systemd/user/tmux-console.service"
    echo "  7. Enable user lingering:          loginctl enable-linger \$USER, with sudo if it must be"
    echo "  8. Enable + start service:         systemctl --user enable --now tmux-console.service"
    echo "  9. Verify that the service is active and its consoles run"
    echo ""
    echo "With --no-systemd, or where a service cannot keep your programs after a logout:"
    echo "skip steps 6-8 and start the consoles directly."
    echo ""
    echo "To actually install, re-run without --dry-run."
    exit 0
fi

# Detect container / CI environments.
CONTAINER_CI=0
SKIP_FZF=0
if [ -f /.dockerenv ] || [ -n "${CI:-}" ] || [ -n "${CONTAINER:-}" ]; then
    CONTAINER_CI=1
    SKIP_FZF=1
    echo -e "${YELLOW}📦 Container/CI environment detected — fzf is not installed for you${NC}"
fi

if [ "$UPDATE_MODE" -eq 1 ]; then
    SKIP_FZF=1
    echo -e "${YELLOW}🔄 Update mode — refreshing installed files, dependencies untouched${NC}"
fi
! command -v fzf &> /dev/null || SKIP_FZF=1

as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

# The package managers must not ask: nobody may be there to answer.
install_package() {
    if [[ "$OSTYPE" == darwin* ]]; then
        brew install "$1"
    elif command -v apt-get > /dev/null; then
        as_root apt-get update || true # one broken source is no reason to stop
        as_root apt-get install -y "$1"
    elif command -v yum > /dev/null; then
        as_root yum install -y "$1"
    elif command -v pacman > /dev/null; then
        as_root pacman -S --noconfirm "$1"
    else
        return 1
    fi
}

if ! command -v tmux &> /dev/null; then
    echo -e "${YELLOW}📦 Installing tmux. sudo may ask for your password.${NC}"
    if ! install_package tmux || ! command -v tmux > /dev/null; then
        echo -e "${RED}❌ tmux could not be installed. Install it with your package manager, then run this again.${NC}"
        exit 1
    fi
    echo -e "${GREEN}✅ Tmux installed successfully${NC}"
fi

tmux_version_ge() { # <what tmux -V prints> <major.minor>
    # A build from source calls itself "tmux master", "next-3.6" or "openbsd-7.8".
    [[ ! "$1" =~ ^tmux\ [a-z] ]] || return 0
    [[ "$1" =~ ([0-9]+)\.([0-9]+) ]] || return 1
    local major="${BASH_REMATCH[1]}" minor="${BASH_REMATCH[2]}"
    [ "$major" -gt "${2%.*}" ] || { [ "$major" -eq "${2%.*}" ] && [ "$minor" -ge "${2#*.}" ]; }
}

TMUX_VERSION="$(tmux -V 2>/dev/null || true)"
if ! tmux_version_ge "$TMUX_VERSION" "$MIN_TMUX_VERSION"; then
    echo -e "${RED}❌ pTTY requires tmux ${MIN_TMUX_VERSION}+ for popup-based F11/F12 controls.${NC}"
    echo -e "${RED}   Detected: ${TMUX_VERSION:-unknown}${NC}"
    echo -e "${YELLOW}   Upgrade tmux with your OS package manager or install a newer tmux build.${NC}"
    exit 1
fi
echo -e "${GREEN}✅ tmux version OK: $TMUX_VERSION${NC}"

# fzf draws the manager (F11). Everything else works without it, so a system that does
# not have it, or a user without sudo, still gets pTTY.
if [ "$SKIP_FZF" -eq 0 ]; then
    echo -e "${YELLOW}📦 Installing fzf. sudo may ask for your password.${NC}"
    if ! install_package fzf || ! command -v fzf > /dev/null; then
        echo -e "${YELLOW}⚠️  fzf could not be installed. Only the manager, Ctrl+F11, needs it; the rest of pTTY works.${NC}"
        echo -e "${YELLOW}   To add it later: https://github.com/junegunn/fzf#installation${NC}"
    fi
fi

# Every file goes to a private folder first. So a download that fails or does not
# match its hash leaves the installed version as it was.
command -v sha256sum > /dev/null || sha256sum() { shasum -a 256 "$@"; } # macOS
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir "$STAGE/lib"

REPO_ROOT="$(pwd)"
if [ -f "$REPO_ROOT/src/tmux-console.service" ]; then
    echo -e "${YELLOW}📋 Copying files from $REPO_ROOT${NC}"
    fetch() { cp "$REPO_ROOT/$1" "$2"; }
else
    # Remote installation (curl-piped install with no local checkout)
    REPO_URL_BASE="https://raw.githubusercontent.com/zentala/pTTY/$PTTY_REF"
    echo -e "${YELLOW}⬇️  Downloading files from ${REPO_URL_BASE}${NC}"

    # Fetch and pin-verify the manifest itself before trusting any entry in it.
    MANIFEST_FILE="$STAGE/SHA256SUMS"
    if ! curl -fsSL "$REPO_URL_BASE/SHA256SUMS" -o "$MANIFEST_FILE"; then
        echo -e "${RED}❌ Failed to download SHA256SUMS from $REPO_URL_BASE/SHA256SUMS${NC}"
        echo -e "${YELLOW}   Either the network is down, or a new release may be on its way.${NC}"
        echo -e "${YELLOW}   Check your connection and try again in a few minutes.${NC}"
        echo -e "${RED}   If it still fails after that, please report it at:${NC}"
        echo -e "${RED}     https://github.com/zentala/pTTY/issues${NC}"
        echo -e "${YELLOW}   Workaround (dev install, tracks branch tip):${NC}"
        echo -e "${YELLOW}     curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | PTTY_REF=main bash${NC}"
        exit 1
    fi
    ACTUAL_MANIFEST_SHA256="$(sha256sum "$MANIFEST_FILE" | awk '{print $1}')"
    if [ "$ACTUAL_MANIFEST_SHA256" != "$MANIFEST_SHA256" ]; then
        echo -e "${RED}❌ SHA256SUMS manifest sha256 mismatch — refusing to trust remote files${NC}"
        echo -e "${RED}   expected: $MANIFEST_SHA256${NC}"
        echo -e "${RED}   actual:   $ACTUAL_MANIFEST_SHA256${NC}"
        exit 1
    fi

    # Verifies $file's sha256 against the entry for $relpath in $manifest.
    # Aborts the install on any mismatch or missing entry.
    verify_sha256() {
        local file="$1" relpath="$2" manifest="$3"
        local expected actual
        expected="$(awk -v p="$relpath" '$2 == p { print $1 }' "$manifest")"
        if [ -z "$expected" ]; then
            echo -e "${RED}❌ No manifest entry for $relpath${NC}"
            return 1
        fi
        actual="$(sha256sum "$file" | awk '{print $1}')"
        if [ "$actual" != "$expected" ]; then
            echo -e "${RED}❌ sha256 mismatch for $relpath${NC}"
            echo -e "${RED}   expected: $expected${NC}"
            echo -e "${RED}   actual:   $actual${NC}"
            return 1
        fi
        return 0
    }

    fetch() {
        if ! curl -fsSL "$REPO_URL_BASE/$1" -o "$2"; then
            echo -e "${RED}❌ Failed to download $REPO_URL_BASE/$1${NC}"
            return 1
        fi
        verify_sha256 "$2" "$1" "$MANIFEST_FILE"
    }
fi

for f in "${FILES[@]}"; do
    case "$f" in doctor.sh) from="scripts/$f" ;; *) from="src/$f" ;; esac
    fetch "$from" "$STAGE/$f" || exit 1
done
chmod +x "$STAGE"/*.sh "$STAGE/ptty"

KEPT=() # the libraries fill it for the uninstaller
# shellcheck source=src/lib/changed-files.sh
source "$STAGE/lib/changed-files.sh"
# shellcheck source=src/lib/tmux-conf.sh
source "$STAGE/lib/tmux-conf.sh"
# shellcheck source=src/lib/commands.sh
source "$STAGE/lib/commands.sh"
# shellcheck source=src/lib/rc-files.sh
source "$STAGE/lib/rc-files.sh"
# shellcheck source=src/lib/config.sh
source "$STAGE/lib/config.sh"

# Makes a folder and its parents.
make_folder() {
    [ ! -d "$1" ] || return 0
    make_folder "$(dirname "$1")"
    note_new "$1"
    mkdir "$1"
}

# The first versions ran from ~/.vps/sessions. Links and a service that still point
# there start nothing.
repair_old_install() {
    local link
    for link in "$BIN_DIR"/*; do
        if links_to_old_install "$link" && [ ! -e "$link" ]; then
            rm -f "$link"
            echo "   Removed a dead link: ~${link#"$HOME"}"
        fi
    done
    if links_to_old_install "$UNIT" || grep -qs '/\.vps/sessions/' "$UNIT"; then
        systemctl --user disable tmux-console.service 2>/dev/null || true
        rm -f "$UNIT" "$HOME"/.config/systemd/user/*.wants/tmux-console.service
        echo "   Removed the service of an old version"
    fi
}

# Anything else in the folder may be the user's and stays.
delete_retired_files() {
    local f folder
    for folder in "$INSTALL_DIR" "$INSTALL_DIR"/.trash-*; do
        for f in "${RETIRED[@]}"; do rm -f "$folder/$f"; done
    done
    rmdir "$INSTALL_DIR/tui" "$INSTALL_DIR"/.trash-* 2>/dev/null || true
}

# SHA256SUMS of 0.2.1, with the names that the files have in the install folder.
hashes_of_0_2_1() {
    cat << 'EOF'
75053b88ff586b45fe1a439c17f667b383914cc801ff33a96621b9aa9ee8faff  setup.sh
c5613255390e874056af0e808d80ede5d4757f54966dd03aa42911f569f57ff0  connect.sh
151140bcf66bda4daedca4c1d3276e45c11d8f857caba98bdc9a4098b5ad8321  tmux.conf
3f5463e2e83fb8f7e2d869772aa212d5732432d61b65e1f3e50a477f23fceafd  tmux-console.service
e89d413c2816630637e624244b1304b20b524d347bbf28ce886e269520c30cc4  uninstall.sh
a9b40cfcd0badbc1573594670e5cbf96eaedb85c386fd6b77f49beddb10540eb  safe-exit.sh
f4eaa764f0982021550d510405877110bc280e0e47df4695146496c1d2d80f51  console-help.sh
2300e7a6d34f9b171ae2ea73dd6d200a5eb4da0e5ac94de61a23f714ed887f45  help-reference.sh
12682b96c74208f55a8328c49ef6db6d88349108baac10e53818e5dcfe6e4b84  status-format-v4.tmux
80911f68ac6aef6de11e820c73953010aa1cca2de71e6666d8e51eecd2b245d3  theme-config.sh
6e2b4d534ac6e8d87b6348414a0f0900494c7b3a4d4aa7e6fa5cb72a24dc2a9f  mission-control.sh
a9cd40be824f75e5f0dc4f951b6d21f30e5f29df02af6af0ce255592f6c2743d  shortcuts-popup.sh
dadd81876ff6da72189178abbbd91d774ebba31bb820cfe5ef624ee97063be62  click-session.sh
fefce2aa5194ceac7eaf62215064ba50e76186060dc6ab679d283187242806b6  restart-confirm.sh
9df571d2fd8b0d742aee696c6ebfce081102623f80c3d1b299f6e0343f210cad  restart-session.sh
fde116b5bb1626249555386d6dd40df1f3b3818e4e717cf42d87747c843b3b67  tui/tui-core.sh
cc83521ae37db05b72977eef39619e216fa33cb7e61834890811a717c302b254  tui/tui-menu.sh
37cc2b7e9d8f87bbba4cd14b93c846bb8b65bc625912b36c32c3348db3da417c  tui/tui-dialogs.sh
d8b9d10441e84d813219716c53f64107aceb6effb0e93562864a8270459ac306  tui/tui-list.sh
62ef32464bd63469f989120391c85859ecdf80bb900bdc9409b1e96abf88d9c7  tui/tui-status.sh
436017a78d9d8ff02d3d75c4d3e3e93acd8ed0548e0a949338c3de77594ebf41  lib/session-list.sh
0f2f54d5a3197d87b9277d02aa1a5896d489b437a3dfe33b777880e31ed305d7  doctor.sh
EOF
}

# Sets ICONS, or leaves it empty when there is nothing to change. A terminal cannot
# tell which font it has, so only a person knows.
choose_icons() {
    local bar="$INSTALL_DIR/status-format-v4.tmux" answer
    [ -z "$ICONS" ] && [ -z "$(config_value icons)" ] || return 0
    if [ -f "$bar" ]; then
        # Older versions always had icons, and nobody loses them.
        grep -q @ptty_icons "$bar" || ICONS=on
    elif [ -z "${CI:-}" ] && { : < /dev/tty; } 2> /dev/null; then
        printf '\n   󰢩\n\nDo you see a small screen here? (If not, pTTY uses plain characters.) [y/N] ' > /dev/tty
        read -r -t 60 answer < /dev/tty || echo > /dev/tty
        case "$answer" in [yY]*) ICONS=on ;; *) ICONS=off ;; esac
        echo "   Icons are $ICONS. You can change this later: ptty set icons on|off"
    fi
}

choose_icons
echo -e "${YELLOW}📁 Installing to $INSTALL_DIR${NC}"
mkdir -p "$INSTALL_DIR/lib"
# Until the end. While it is there, `ptty update` runs this installer again.
touch "$INSTALL_DIR/.unfinished"
# The choices come before the files. After a stop the next run cannot see any more that
# an old version was here, and `ptty update` passes no options.
if [ "${ICONS:-$(setting icons)}" != "$(setting icons)" ]; then
    make_folder "${CONFIG%/*}"
    note_new "$CONFIG"
    write_setting icons "$ICONS" || echo "   ⚠ Could not write $CONFIG"
fi
[ "$CONTAINER_CI" -eq 0 ] || NO_SYSTEMD=1
if [ "$NO_SYSTEMD" -eq 1 ]; then touch "$INSTALL_DIR/.no-systemd"; else rm -f "$INSTALL_DIR/.no-systemd"; fi
make_folder "$BIN_DIR"
if [ -f "$INSTALL_DIR/setup.sh" ] && [ ! -f "$INSTALL_DIR/.files" ]; then
    # 0.2.1 and older made these folders and kept no notes.
    printf '%s\n' "$BIN_DIR" "$(dirname "$UNIT")" >> "$INSTALL_DIR/.made"
    SHIPPED="pTTY 0.2.1"
    # Files that only older versions had get no hash, so a copy is kept of each.
    { hashes_of_0_2_1 && hashes_of_0_2_1 | sed -n "s|  tmux-console.service$|  $UNIT|p"
      printf -- '-  %s\n' "${RETIRED[@]}"; } > "$STAGE/.old"
    put_file "$STAGE/.old" "$INSTALL_DIR/.files"
fi
repair_old_install
keep_changed_files

echo -e "${YELLOW}⚙️  Installing tmux configuration...${NC}"
set_tmux_conf_aside
# The service file is outside the folder and --no-systemd leaves an old one alone, so
# its line has the full path and those of older versions stay in the list.
{ (cd "$STAGE" && sha256sum "${FILES[@]}")
  echo "$(sha256sum < "$STAGE/tmux-console.service" | cut -d' ' -f1)  $UNIT"
  grep -F "  $UNIT" "$INSTALL_DIR/.files" 2>/dev/null || true; } | sort -u > "$STAGE/.new"
# While files are replaced the list holds both versions.
cat "$INSTALL_DIR/.files" "$STAGE/.new" 2>/dev/null > "$STAGE/.both" || true
put_file "$STAGE/.both" "$INSTALL_DIR/.files"
for f in "${FILES[@]}"; do put_file "$STAGE/$f" "$INSTALL_DIR/$f"; done
delete_retired_files
{ echo "$TMUX_CONF_MARK" && cat "$INSTALL_DIR/tmux.conf"; } > "$STAGE/.tmux.conf"
put_file "$STAGE/.tmux.conf" "$TMUX_CONF"
put_file "$STAGE/.new" "$INSTALL_DIR/.files"

echo -e "${YELLOW}🔗 Creating the commands in $BIN_DIR...${NC}"
install_commands

echo -e "${YELLOW}🛤️  Ensuring $BIN_DIR is on PATH...${NC}"
if [ -f "$HOME/.bashrc" ] || [[ "${SHELL:-}" == */bash ]]; then
    note_new "$HOME/.bashrc"
    add_to_rc_file "$HOME/.bashrc" top "$PTTY_PATH_BLOCK"
fi
if [ -f "$HOME/.zshrc" ] || [[ "${SHELL:-}" == */zsh ]]; then
    note_new "$HOME/.zshenv"
    add_to_rc_file "$HOME/.zshenv" top "$PTTY_PATH_BLOCK"
    note_new "$HOME/.zshrc"
    add_to_rc_file "$HOME/.zshrc" bottom "$PTTY_RC_BLOCK"
fi
[ ! -f "$HOME/.bashrc" ] || add_to_rc_file "$HOME/.bashrc" bottom "$PTTY_RC_BLOCK"

# Uninstalled and installed again: the setting is still there, the lines are not.
! is_on login || add_login_block || true

# The shell that started this installer does not get the new PATH.
PTTY_COMMAND=ptty
[[ ":$PATH:" == *":$BIN_DIR:"* ]] || PTTY_COMMAND="~/bin/ptty"
export PATH="$BIN_DIR:$PATH"

enable_lingering() {
    local user; user="$(id -un)"
    ! loginctl show-user "$user" 2>/dev/null | grep -q "Linger=yes" || return 0
    echo -e "${YELLOW}   Switching on lingering, so that systemd leaves your programs alone when you log out."
    echo -e "   sudo may ask for your password.${NC}"
    loginctl enable-linger "$user" 2>/dev/null || as_root loginctl enable-linger "$user" 2>/dev/null || return 1
    touch "$INSTALL_DIR/.linger" # for the uninstaller
}

# The service starts empty consoles after a boot. Without lingering it must not be used:
# systemd ends all that a service of the user has started, some seconds after the last
# logout. Consoles that this shell starts keep running.
NO_SERVICE="" ENDS_AT_LOGOUT=0
if [ "$NO_SYSTEMD" -eq 1 ]; then
    NO_SERVICE="pTTY runs without a systemd service."
elif ! command -v systemctl &> /dev/null; then
    NO_SERVICE="This system has no systemd, so pTTY runs without a service."
elif ! systemctl --user show-environment &> /dev/null; then
    if [ -e "$UNIT" ]; then
        NO_SERVICE="systemd does not answer in this shell. The service stays as it is."
    else
        NO_SERVICE="systemd does not answer in this shell, so there is no service. To add it, log in as $(id -un) and run the installer again."
        touch "$INSTALL_DIR/.no-systemd"
    fi
elif ! enable_lingering; then
    NO_SERVICE="Lingering is off, and a service would end your programs when you log out. So there is no service. To add it: sudo loginctl enable-linger $(id -un), then run the installer again."
    touch "$INSTALL_DIR/.no-systemd"
    # An older version started the service anyway, and what runs in it cannot move out.
    ! grep -qs 'tmux-console\.service' "/proc/$(tmux display-message -p '#{pid}' 2> /dev/null)/cgroup" || ENDS_AT_LOGOUT=1
    systemctl --user disable tmux-console.service 2>/dev/null || true
fi

if [ -n "$NO_SERVICE" ]; then
    echo -e "${YELLOW}📦 $NO_SERVICE${NC}"
    echo "   After a reboot of the server a console starts when you open it."
    if ! bash "$INSTALL_DIR/setup.sh"; then
        echo -e "${RED}❌ The consoles did not start${NC}"
        echo -e "${RED}   Check setup.sh:  bash -x $INSTALL_DIR/setup.sh${NC}"
        exit 1
    fi
    echo -e "${GREEN}✅ The consoles run${NC}"
else
    echo -e "${YELLOW}🔧 Installing systemd autostart service...${NC}"

    make_folder "$(dirname "$UNIT")"
    put_file "$INSTALL_DIR/tmux-console.service" "$UNIT"
    systemctl --user daemon-reload

    # Enable + start the service
    if ! systemctl --user enable --now tmux-console.service 2>&1; then
        echo -e "${RED}❌ systemctl enable --now failed${NC}"
        systemctl --user status tmux-console.service --no-pager || true
        exit 1
    fi

    # Verify the service actually came up — don't trust enable's return code alone
    sleep 1
    if ! systemctl --user is-active --quiet tmux-console.service; then
        echo -e "${RED}❌ tmux-console.service is not active after start${NC}"
        echo -e "${RED}   Run:  systemctl --user status tmux-console.service${NC}"
        echo -e "${RED}   And:  journalctl --user -u tmux-console.service -n 30${NC}"
        exit 1
    fi

    # On an upgrade the service is active already and starts nothing. setup.sh
    # starts what is missing and fails when it cannot.
    if ! bash "$INSTALL_DIR/setup.sh"; then
        echo -e "${RED}❌ Service active, but the consoles did not start${NC}"
        echo -e "${RED}   Check setup.sh:  bash -x $INSTALL_DIR/setup.sh${NC}"
        exit 1
    fi

    echo -e "${GREEN}✅ Service active, consoles verified${NC}"
fi

# In 0.2.1 the help was a session of its own. Nothing opens it now, so its pane goes.
# A window that the user opened there stays. When nothing is left, whoever looks at it
# moves to console 1. (=help: means that session only.)
close_old_help() {
    local old='~/\.(tmux-persistent-console|vps/sessions/src)/help-reference\.sh' all pane client
    all=$(tmux list-panes -s -t '=help:' -F '#{pane_id} #{pane_start_command}' 2>/dev/null) || return 0
    all=$(tr -d '"\\' <<< "$all") # tmux 3.3 and newer put quotes or a \ around it
    if ! grep -qvE "^%[0-9]+ $old\$" <<< "$all"; then
        tmux list-clients -t '=help:' -F '#{client_name}' | while read -r client; do
            tmux switch-client -c "$client" -t =console-1 || true
        done
    fi
    grep -E "^%[0-9]+ $old\$" <<< "$all" | while read -r pane _; do tmux kill-pane -t "$pane" || true; done
}

# A live tmux server keeps serving the old key bindings and status bar until
# the config is re-sourced — reload it so the update is visible immediately.
# Safe for running sessions: source-file only re-applies configuration.
# (`tmux ls`, not `tmux info` — info exits 1 without an attached client.)
knows_ptty() { tmux list-keys -T root | grep -q ' C-F1 .*console-1'; }
has_other_sessions() { tmux list-sessions -F '#{session_name}' | grep -qvE '^console-([1-9]|10)$'; }
if ! tmux ls >/dev/null 2>&1; then
    :
elif ! knows_ptty && has_other_sessions; then
    # Only a restart of tmux, which ends all programs in it, would take this back.
    echo ""
    echo -e "${YELLOW}⚠️  Your tmux runs already, with sessions of your own. It has not been changed yet.${NC}"
    echo "   pTTY needs its own status bar and keys there. Ctrl+B 0-9 then opens consoles, not"
    echo "   windows, and only a restart of tmux brings your settings back. To switch it over:"
    echo -e "   ${YELLOW}tmux source-file ~/.tmux.conf${NC}"
else
    tmux set-option -gqu @force_truecolor  # 0.2.1 set it, and nothing read it
    close_old_help
    if tmux source-file "$HOME/.tmux.conf" 2>/dev/null; then
        echo -e "${GREEN}🔁 Reloaded config in the running tmux server (sessions untouched)${NC}"
    else
        echo -e "${YELLOW}⚠️  Could not reload the running tmux server — apply manually:${NC}"
        echo -e "${YELLOW}     tmux source-file ~/.tmux.conf${NC}"
    fi
fi

rm -f "$INSTALL_DIR/.unfinished"

echo ""
if [ "$ENDS_AT_LOGOUT" -eq 1 ]; then
    echo -e "${YELLOW}⚠️  Programs that run in the consoles now end when you log out, this one time."
    echo -e "   To keep them, run this first: sudo loginctl enable-linger $(id -un)${NC}"
    echo ""
fi
if [ "$UPDATE_MODE" -eq 1 ]; then
    echo -e "${GREEN}✅ Update complete — pTTY v$PTTY_VERSION${NC}"
else
    echo -e "${GREEN}✅ Installation complete!${NC}"
fi
echo ""
echo -e "${BLUE}🔥 Function Keys (from within tmux):${NC}"
echo -e "   ${YELLOW}Ctrl+F1-F10${NC} Jump to console 1-10"
echo -e "               A dark tab is an asleep console: press its key and it starts"
echo -e "   ${YELLOW}Ctrl+F11${NC}    Open manager menu"
echo -e "   ${YELLOW}Ctrl+F12${NC}    Show keyboard help"
echo ""
echo -e "${BLUE}🔧 Commands:${NC}"
echo -e "   ${YELLOW}ptty help${NC}            Read, send and wait from a shell or over ssh"
echo -e "   ${YELLOW}ptty doctor${NC}          Check the installation"
echo -e "   ${YELLOW}ptty update${NC}          Install a new version"
echo -e "   ${YELLOW}ptty uninstall --yes${NC} Remove pTTY"
echo ""
if [ -d "$HOME/.vps/sessions" ]; then
    echo -e "${YELLOW}~/.vps/sessions belongs to an old version and is not used any more.${NC}"
    echo -e "${YELLOW}Look inside, and delete it when you need nothing from it.${NC}"
    echo ""
fi
echo -e "${BLUE}🌐 Connect from your computer:${NC}"
echo -e "   ${YELLOW}ssh -t ${USER:-$(id -un)}@$(uname -n) ptty${NC}"
echo "   To make a plain ssh enough, run this here on the server:"
echo -e "   ${YELLOW}$PTTY_COMMAND set login on${NC}"
echo ""
if [ "$PTTY_COMMAND" != ptty ]; then
    echo "This shell does not know the command ptty yet. Open a new one, or write ~/bin/ptty."
    echo ""
fi
exit 0
}
