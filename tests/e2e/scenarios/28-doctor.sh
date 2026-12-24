#!/bin/bash
# 28. ptty-doctor names what is wrong, and the command it prints repairs it

INNER=default   # the socket install.sh uses, in the private TMUX_TMPDIR of this case
DIR="$HOME/.tmux-persistent-console"
UNIT="$HOME/.config/systemd/user/tmux-console.service"

doctor() { env -u TMUX "$HOME/bin/ptty-doctor" "$@" > "$WORK/doctor.log" 2>&1; }
healthy() { doctor || { cat "$WORK/doctor.log"; fail "ptty-doctor finds a problem ${1:-}"; }; }
says() { grep -qF -- "$1" "$WORK/doctor.log" || { cat "$WORK/doctor.log"; fail "ptty-doctor does not say: $1"; }; }

# finds <text>: a problem with this text. Leaves the printed command in $FIX.
finds() {
    not doctor || { cat "$WORK/doctor.log"; fail "ptty-doctor calls this healthy: $1"; }
    says "✗ $1"
    [ "$(grep -c '✗' "$WORK/doctor.log")" = 1 ] || { cat "$WORK/doctor.log"; fail "it finds more than: $1"; }
    FIX=$(grep -A1 -F -- "✗ $1" "$WORK/doctor.log" | sed -n 's/^ *Fix: //p')
    [ -n "$FIX" ] || fail "it prints no fix for: $1"
}
# finds_and_repairs <text>: runs the printed command. The download becomes this source tree.
finds_and_repairs() {
    finds "$1"
    case "$FIX" in
        curl*--update) install "$SRC" --update ;;
        *)             (cd "$HOME" && env -u TMUX USER=tester bash -c "$FIX") || fail "the fix fails: $FIX" ;;
    esac
    healthy "after its own fix for: $1"
}

test_a_fresh_install_is_healthy() {
    install "$SRC"
    healthy
    says "pTTY is fine."
    says "Consoles that run: 4 of 10"
}

test_files() {
    install "$SRC"
    rm "$DIR/status-format-v4.tmux"; finds_and_repairs "Installed files are missing or changed: status-format-v4.tmux"
    echo "# broken" >> "$DIR/lib/ptty-list.sh"; finds_and_repairs "Installed files are missing or changed: lib/ptty-list.sh"
    rm "$DIR/.files"; finds_and_repairs "This is an old version"
}

test_commands() {
    install "$SRC"
    rm "$HOME/bin/ptty"; finds_and_repairs "Commands in ~/bin are missing or not from pTTY: ptty"
    ln -s "$HOME/.vps/sessions/src/old.sh" "$HOME/bin/old"; finds_and_repairs "Links in ~/bin point to an old version: old"
}

test_tmux_conf() {
    install "$SRC"
    rm "$HOME/.tmux.conf"; finds_and_repairs "~/.tmux.conf is missing"
    echo "# mine" > "$HOME/.tmux.conf"; finds_and_repairs "~/.tmux.conf is not from pTTY"
    ln -sf "$HOME/.vps/sessions/src/tmux.conf" "$HOME/.tmux.conf"; finds_and_repairs "~/.tmux.conf points to an old version"
    echo "# mine" >> "$HOME/.tmux.conf"; healthy "in a changed config"; says "! ~/.tmux.conf has changes"
}

test_running_tmux() {
    install "$SRC"
    inner unbind-key -n C-F3; finds_and_repairs "The running tmux does not know these keys: Ctrl+F3"
    inner unbind-key -n C-F11; finds_and_repairs "The running tmux does not know these keys: Ctrl+F11"
    inner bind-key -n C-F12 display-message old; finds_and_repairs "The running tmux does not know these keys: Ctrl+F12"
    inner kill-server; finds_and_repairs "No console runs"
}

# The tests have no systemd. These stand in for it and remember what is switched on.
fake_systemd() {
    cat > "$WORK/bin/systemctl" <<'EOF'
#!/bin/bash
case "$*" in
    *is-enabled*) [ -e "$STATE/enabled" ] ;;
    *is-active*)  [ -e "$STATE/active" ] ;;
    *enable*)     touch "$STATE/enabled" "$STATE/active" ;;
    *start*)      touch "$STATE/active" ;;
esac
EOF
    cat > "$WORK/bin/loginctl" <<'EOF'
#!/bin/bash
case "$1" in
    show-user)     [ ! -e "$STATE/linger" ] || echo "Linger=yes" ;;
    enable-linger) touch "$STATE/linger" ;;
esac
EOF
    printf '#!/bin/bash\nexec "$@"\n' > "$WORK/bin/sudo"
    chmod +x "$WORK/bin"/{systemctl,loginctl,sudo}
    export STATE="$WORK/systemd"
    mkdir -p "$STATE" "${UNIT%/*}"; touch "$STATE"/{enabled,active,linger}
    rm "$DIR/.no-systemd"
    cp "$DIR/tmux-console.service" "$UNIT"
}

test_service() {
    install "$SRC"; fake_systemd
    healthy "with the service"; says "The service runs"
    rm "$STATE"/{enabled,active}; finds_and_repairs "The service is off"
    rm "$STATE/active"; finds_and_repairs "The service does not run"
    rm "$STATE/linger"; finds_and_repairs "Lingering is off, so systemd ends your programs when you log out"
    rm "$UNIT"; finds "The service file is missing or changed"
    echo 'ExecStart=/bin/bash %h/.vps/sessions/src/setup.sh' > "$UNIT"; finds "The service starts an old version"
}

test_programs() {
    install "$SRC"
    printf '#!/bin/bash\n[ "$1" = -V ] && echo "tmux 3.1c" && exit\nexec %s "$@"\n' "$(command -v tmux)" > "$WORK/bin/tmux"
    chmod +x "$WORK/bin/tmux"
    finds "tmux 3.1c is too old, pTTY needs 3.2"
    sed -i 's/tmux 3.1c/tmux master/' "$WORK/bin/tmux"
    install "$SRC" --update; healthy "in a tmux built from source"
    rm "$WORK/bin/tmux"; hash -r
    hide_commands fzf; finds "fzf is missing"
    hide_commands tmux; not doctor || fail "it is healthy without tmux"; says "✗ tmux is missing"
}

# Hints: they name a setting and do not count as a problem.
test_bell_hints() {
    install "$SRC"
    local name
    for name in claude codex gemini; do cp "$WORK/bin/sudo" "$WORK/bin/$name"; done
    mkdir "$HOME"/.{claude,codex,gemini,vps} "$HOME/.vps/sessions"
    echo '{ "secret": "xyzzy" }' > "$HOME/.claude/settings.json"
    healthy "in missing bell settings"
    says "! Claude Code does not ring"; says "! Codex CLI does not ring"; says "! Gemini CLI does not ring"
    says "! ~/.vps/sessions belongs to an old version"
    not grep -q xyzzy "$WORK/doctor.log" || fail "it prints what is in a settings file"
    echo '{ "preferredNotifChannel": "terminal_bell" }' > "$HOME/.claude/settings.json"
    printf '[tui]\nnotification_method = "bel"\n' > "$HOME/.codex/config.toml"
    echo '{ "general": { "notificationMethod": "bell" } }' > "$HOME/.gemini/settings.json"
    healthy; not grep -q "does not ring" "$WORK/doctor.log" || { cat "$WORK/doctor.log"; fail "a hint stays"; }
}

test_ptty_doctor_is_the_same() {
    install "$SRC"
    env -u TMUX "$HOME/bin/ptty" doctor --markdown > "$WORK/doctor.log" 2>&1 || fail "ptty doctor finds a problem"
    says "- ✓"
    says "pTTY is fine."
}

test_the_report_for_an_issue() {
    install "$SRC"; rm "$HOME/bin/ptty"
    not doctor --markdown || fail "it ends with 0"
    says "- ✗ Commands in ~/bin"; says '  Fix: `curl'
    not grep -qF -e "$HOME" -e $'\e' -e "console-1" "$WORK/doctor.log" || { cat "$WORK/doctor.log"; fail "it holds the home folder, colours or names"; }
}
