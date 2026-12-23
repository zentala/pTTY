#!/bin/bash
# pTTY - One-line installer
# curl -sSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash

set -e
umask 022
trap 'echo "[pTTY] Install failed at line $LINENO — nothing may be partially configured; re-run install.sh after fixing the error above." >&2' ERR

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
for arg in "$@"; do
    case "$arg" in
        --dry-run|-n) DRY_RUN=1 ;;
        --no-systemd) NO_SYSTEMD=1 ;;
        --update|-u) UPDATE_MODE=1 ;;
        --version|-V) echo "pTTY v$PTTY_VERSION"; exit 0 ;;
        --help|-h)
            cat <<EOF
Usage: install.sh [--dry-run] [--update] [--no-systemd] [--version] [--help]

  --dry-run     Show what would happen without changing anything
  --update      Refresh an existing install: do not install fzf, replace the
                installed files, delete those of older versions, reload the
                live tmux config (sessions keep running). An install without
                the systemd service stays without it.
  --no-systemd  Skip systemd user service setup and create sessions directly
  --version     Print version and exit
  --help        This help

One-liner install:
  curl -sSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash
EOF
            exit 0
            ;;
    esac
done

# Configuration
INSTALL_DIR="$HOME/.tmux-persistent-console"
BIN_DIR="$HOME/bin"
UNIT="$HOME/.config/systemd/user/tmux-console.service"
[ "$UPDATE_MODE" -eq 0 ] || [ ! -f "$INSTALL_DIR/.no-systemd" ] || NO_SYSTEMD=1

# What goes into $INSTALL_DIR. Keep tools/gen-sha256sums.sh in step.
FILES=(
    setup.sh connect.sh tmux.conf tmux-console.service uninstall.sh safe-exit.sh
    help-reference.sh status-format-v4.tmux mission-control.sh popup.sh
    restart-confirm.sh restart-session.sh ptty doctor.sh
    lib/session-list.sh lib/ptty-common.sh lib/ptty-list.sh lib/ptty-read.sh
    lib/ptty-send.sh lib/ptty-wait.sh lib/rc-files.sh lib/changed-files.sh lib/tmux-conf.sh lib/commands.sh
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
    echo "  0. Request sudo up front if package installs are needed"
    echo "  1. Install missing deps:           tmux, fzf (via apt/yum/pacman/brew)"
    echo "  2. Create directories:             $INSTALL_DIR, $BIN_DIR"
    echo "  3. Copy scripts:                   src/* → $INSTALL_DIR/"
    echo "  4. Install tmux.conf:              $INSTALL_DIR/tmux.conf → ~/.tmux.conf (your own is kept)"
    echo "  5. Add PATH + safe-exit hooks to:  ~/.bashrc, ~/.zshrc, ~/.zshenv"
    echo "  6. Install systemd user service:   ~/.config/systemd/user/tmux-console.service"
    echo "  7. Enable user lingering:          loginctl enable-linger \$USER, with sudo if it must be"
    echo "  8. Enable + start service:         systemctl --user enable --now tmux-console.service"
    echo "  9. Verify that the service is active and its consoles run"
    echo ""
    echo "With --no-systemd: skip steps 6-8 and create sessions directly."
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

# Request sudo up front (once) if a later step is going to need it, instead of
# prompting mid-install.
if [[ "$OSTYPE" != "darwin"* ]] && { ! command -v tmux &> /dev/null || [ "$SKIP_FZF" -eq 0 ]; }; then
    echo -e "${YELLOW}🔑 This install needs sudo to install missing packages (tmux/fzf) via your package manager.${NC}"
    if [ -t 0 ]; then
        sudo -v || { echo -e "${RED}❌ sudo access is required but was not granted.${NC}"; exit 1; }
    else
        echo -e "${YELLOW}⚠️  No TTY detected (e.g. curl | bash) — sudo may prompt and fail non-interactively.${NC}"
        echo -e "${YELLOW}   If a package install below fails, clone the repo and run ./install.sh directly:${NC}"
        echo -e "${YELLOW}     git clone https://github.com/zentala/pTTY.git && cd pTTY && ./install.sh${NC}"
    fi
fi

# Check if tmux is installed
if ! command -v tmux &> /dev/null; then
    echo -e "${YELLOW}📦 Installing tmux...${NC}"
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if command -v apt-get &> /dev/null; then
            sudo apt-get update && sudo apt-get install -y tmux || {
                echo -e "${RED}❌ apt-get install tmux failed. Fix apt (network/sources) and re-run, or: sudo apt-get install -y tmux${NC}"
                exit 1
            }
        elif command -v yum &> /dev/null; then
            sudo yum install -y tmux || {
                echo -e "${RED}❌ yum install tmux failed. Fix yum repos and re-run, or: sudo yum install -y tmux${NC}"
                exit 1
            }
        elif command -v pacman &> /dev/null; then
            sudo pacman -S tmux || {
                echo -e "${RED}❌ pacman install tmux failed. Fix pacman and re-run, or: sudo pacman -S tmux${NC}"
                exit 1
            }
        else
            echo -e "${RED}❌ Cannot install tmux automatically. Please install tmux manually.${NC}"
            exit 1
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        if command -v brew &> /dev/null; then
            brew install tmux || {
                echo -e "${RED}❌ brew install tmux failed. Fix Homebrew and re-run, or: brew install tmux${NC}"
                exit 1
            }
        else
            echo -e "${RED}❌ Please install tmux using Homebrew: brew install tmux${NC}"
            exit 1
        fi
    fi
    echo -e "${GREEN}✅ Tmux installed successfully${NC}"
fi

tmux_version_ge() {
    local actual="$1"
    local required="$2"
    local actual_major actual_minor required_major required_minor

    # A build from source calls itself "tmux master", "next-3.6" or "openbsd-7.8".
    [[ ! "$actual" =~ ^tmux\ [a-z] ]] || return 0
    actual="${actual#tmux }"
    actual="${actual%%[!0-9.]*}"
    required="${required%%[!0-9.]*}"

    actual_major="${actual%%.*}"
    actual_minor="${actual#*.}"
    actual_minor="${actual_minor%%.*}"
    required_major="${required%%.*}"
    required_minor="${required#*.}"
    required_minor="${required_minor%%.*}"

    actual_minor="${actual_minor:-0}"
    required_minor="${required_minor:-0}"
    actual_major="${actual_major:-0}"
    required_major="${required_major:-0}"

    if [ "$actual_major" -gt "$required_major" ]; then
        return 0
    fi
    if [ "$actual_major" -eq "$required_major" ] && [ "$actual_minor" -ge "$required_minor" ]; then
        return 0
    fi
    return 1
}

TMUX_VERSION="$(tmux -V 2>/dev/null || true)"
if ! tmux_version_ge "$TMUX_VERSION" "$MIN_TMUX_VERSION"; then
    echo -e "${RED}❌ pTTY requires tmux ${MIN_TMUX_VERSION}+ for popup-based F11/F12 controls.${NC}"
    echo -e "${RED}   Detected: ${TMUX_VERSION:-unknown}${NC}"
    echo -e "${YELLOW}   Upgrade tmux with your OS package manager or install a newer tmux build.${NC}"
    exit 1
fi
echo -e "${GREEN}✅ tmux version OK: $TMUX_VERSION${NC}"

# fzf draws the manager (F11).
if [ "$SKIP_FZF" -eq 0 ]; then
    echo -e "${YELLOW}📦 Installing fzf...${NC}"
    if command -v apt-get &> /dev/null; then
        sudo apt-get install -y fzf
    elif command -v yum &> /dev/null; then
        sudo yum install -y fzf
    elif command -v pacman &> /dev/null; then
        sudo pacman -S fzf
    elif command -v brew &> /dev/null; then
        brew install fzf
    else
        echo -e "${YELLOW}  ⚠️  unpinned: cloning fzf's default branch tip, not a tagged release${NC}"
        git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf && ~/.fzf/install --bin
        echo -e "${YELLOW}  Put ~/.fzf/bin on your PATH, or the manager (F11) does not find it.${NC}"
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
        echo -e "${YELLOW}     curl -sSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | PTTY_REF=main bash${NC}"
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

# Notes for the uninstaller what was not there before.
note_new() { [ -e "$1" ] || echo "$1" >> "$INSTALL_DIR/.made"; }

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

echo -e "${YELLOW}📁 Installing to $INSTALL_DIR${NC}"
mkdir -p "$INSTALL_DIR/lib"
make_folder "$BIN_DIR"
if [ -f "$INSTALL_DIR/setup.sh" ] && [ ! -f "$INSTALL_DIR/.files" ]; then
    # 0.2.1 and older made these folders and kept no notes. Nobody can tell what the
    # user has changed in its files.
    printf '%s\n' "$BIN_DIR" "$(dirname "$UNIT")" >> "$INSTALL_DIR/.made"
    (cd "$INSTALL_DIR" && for f in "${FILES[@]}" "${RETIRED[@]}"; do [ ! -f "$f" ] || sha256sum "$f"; done) > "$STAGE/.old"
    cp "$STAGE/.old" "$INSTALL_DIR/.files"
fi
repair_old_install
keep_changed_files

echo -e "${YELLOW}⚙️  Installing tmux configuration...${NC}"
set_tmux_conf_aside
# While files are replaced the list holds both versions.
(cd "$STAGE" && sha256sum "${FILES[@]}") > "$STAGE/.new"
cat "$STAGE/.new" >> "$INSTALL_DIR/.files"
for f in "${FILES[@]}"; do
    rm -f "$INSTALL_DIR/$f" # a script that runs right now keeps its old text
    cp "$STAGE/$f" "$INSTALL_DIR/$f"
done
delete_retired_files
cp "$STAGE/.new" "$INSTALL_DIR/.files"
{ echo "$TMUX_CONF_MARK" && cat "$INSTALL_DIR/tmux.conf"; } > "$STAGE/.tmux.conf"
rm -f "$TMUX_CONF" # it may be read-only
cp "$STAGE/.tmux.conf" "$TMUX_CONF"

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
fi
for f in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [ ! -f "$f" ] || add_to_rc_file "$f" bottom "$PTTY_RC_BLOCK"
done

# Add to current session
export PATH="$BIN_DIR:$PATH"

rm -f "$INSTALL_DIR/.no-systemd"
if [ "$NO_SYSTEMD" -eq 1 ]; then
    touch "$INSTALL_DIR/.no-systemd"
fi

# Install systemd user service so empty sessions are recreated after boot.
if [ "$CONTAINER_CI" -eq 1 ] || [ "$NO_SYSTEMD" -eq 1 ]; then
    if [ "$CONTAINER_CI" -eq 1 ]; then
        touch "$INSTALL_DIR/.no-systemd"
    fi
    echo -e "${YELLOW}📦 Skipping systemd user service setup${NC}"
    echo -e "${YELLOW}   Creating console sessions directly for verification.${NC}"
    bash "$INSTALL_DIR/setup.sh"

    if ! tmux ls 2>/dev/null | grep -q "^console-1:"; then
        echo -e "${RED}❌ setup.sh completed but no console-* sessions found${NC}"
        echo -e "${RED}   Check setup.sh:  bash -x $INSTALL_DIR/setup.sh${NC}"
        exit 1
    fi

    echo -e "${GREEN}✅ Container/CI sessions verified${NC}"
elif ! command -v systemctl &> /dev/null; then
    echo -e "${YELLOW}⚠️  systemctl not found — skipping autostart setup${NC}"
    echo -e "${YELLOW}   You will need to start sessions manually with: bash $INSTALL_DIR/setup.sh${NC}"
else
    echo -e "${YELLOW}🔧 Installing systemd autostart service...${NC}"

    make_folder "$(dirname "$UNIT")"
    rm -f "$UNIT" # a link would be written through
    cp "$INSTALL_DIR/tmux-console.service" "$UNIT"
    systemctl --user daemon-reload

    # Enable lingering so user services run without an active login after boot.
    if ! loginctl show-user "$USER" 2>/dev/null | grep -q "Linger=yes"; then
        echo -e "${YELLOW}   Enabling user lingering...${NC}"
        if loginctl enable-linger "$USER" 2>/dev/null; then
            touch "$INSTALL_DIR/.linger" # for the uninstaller
            echo -e "${GREEN}   ✓ Lingering enabled${NC}"
        elif sudo loginctl enable-linger "$USER" 2>/dev/null; then
            touch "$INSTALL_DIR/.linger"
            echo -e "${GREEN}   ✓ Lingering enabled (via sudo)${NC}"
        else
            echo -e "${YELLOW}   ⚠ Could not enable lingering — empty sessions will not auto-create after boot until you run:${NC}"
            echo -e "${YELLOW}     sudo loginctl enable-linger $USER${NC}"
        fi
    fi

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
if tmux ls >/dev/null 2>&1; then
    tmux set-option -gqu @force_truecolor  # 0.2.1 set it, and nothing read it
    close_old_help
    if tmux source-file "$HOME/.tmux.conf" 2>/dev/null; then
        echo -e "${GREEN}🔁 Reloaded config in the running tmux server (sessions untouched)${NC}"
    else
        echo -e "${YELLOW}⚠️  Could not reload the running tmux server — apply manually:${NC}"
        echo -e "${YELLOW}     tmux source-file ~/.tmux.conf${NC}"
    fi
fi

echo ""
if [ "$UPDATE_MODE" -eq 1 ]; then
    echo -e "${GREEN}✅ Update complete — pTTY v$PTTY_VERSION${NC}"
else
    echo -e "${GREEN}✅ Installation complete!${NC}"
fi
echo ""
echo -e "${BLUE}🚀 Quick Start:${NC}"
echo -e "   ${YELLOW}connect-console${NC}           # Interactive session menu"
echo -e "   ${YELLOW}tmux new-session -A -s console-1${NC}  # Direct to console-1"
echo -e "   ${YELLOW}ptty help${NC}                # Read, send and wait from a shell or over ssh"
echo -e "   ${YELLOW}ptty-doctor${NC}              # Health check for bug reports"
echo ""
echo -e "${BLUE}🔥 Function Keys (from within tmux):${NC}"
echo -e "   ${YELLOW}Ctrl+F1-F10${NC} Jump to console 1-10"
echo -e "               A dark tab is an asleep console: press its key and it starts"
echo -e "   ${YELLOW}Ctrl+F11${NC}    Open manager menu"
echo -e "   ${YELLOW}Ctrl+F12${NC}    Show keyboard help"
echo ""
echo -e "${BLUE}🌐 Remote SSH Access:${NC}"
echo -e "   ${YELLOW}ssh user@server -t \"tmux new-session -A -s console-1\"${NC}"
echo ""
echo -e "${BLUE}🗑️  Uninstall:${NC}"
echo -e "   ${YELLOW}uninstall-console${NC}"
echo ""
if [ -d "$HOME/.vps/sessions" ]; then
    echo -e "${YELLOW}~/.vps/sessions belongs to an old version and is not used any more.${NC}"
    echo -e "${YELLOW}Look inside, and delete it when you need nothing from it.${NC}"
    echo ""
fi
echo -e "${GREEN}🎉 Your sessions are protected from SSH/client disconnects. Enjoy coding with AI CLI tools!${NC}"
echo ""
