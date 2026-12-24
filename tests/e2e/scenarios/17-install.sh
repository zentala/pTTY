#!/bin/bash
# 17. Install, install again

consoles() { tmux list-sessions -F '#{session_name}' 2>/dev/null | grep -c '^console-'; }
rc_blocks() { grep -c '>>> pTTY >>>' "$HOME/.bashrc"; }

user_home() { printf 'alias ll="ls -l"\nexport EDITOR=vi\n' > "$HOME/.bashrc"; }
own_lines_intact() { grep -qxF 'alias ll="ls -l"' "$HOME/.bashrc" && grep -qxF 'export EDITOR=vi' "$HOME/.bashrc"; }

test_into_an_empty_home() {
    user_home
    install "$SRC"
    [ "$(consoles)" = 4 ] || fail "$(consoles) consoles instead of 4"
    own_lines_intact || fail "the user's lines in .bashrc changed"
    [ "$(rc_blocks)" = 1 ] || fail "no pTTY block in .bashrc"
    grep -q 'C-F11' <<< "$(tmux list-keys)" || fail "Ctrl+F11 is not bound"
}

test_again_over_itself() {
    user_home
    install "$SRC"
    local pid; pid=$(tmux display-message -p -t =console-3: '#{pane_pid}')
    install "$SRC"
    [ "$(consoles)" = 4 ] || fail "$(consoles) consoles instead of 4"
    [ "$(tmux display-message -p -t =console-3: '#{pane_pid}')" = "$pid" ] || fail "console-3 was restarted"
    [ "$(rc_blocks)" = 1 ] || fail "the pTTY block is in .bashrc twice"
}

# In 0.2.1 help was a session of its own, and a terminal may still show it.
test_upgrade_moves_a_terminal_off_the_old_help() {
    user_home
    install "$SRC"
    tmux new-session -d -s help '~/.tmux-persistent-console/help-reference.sh'
    outer -f /dev/null new-session -d -s a 'tmux -L default attach -t =help'
    expect "a terminal shows the old help" eval '[ "$(tmux list-clients -F "#{client_session}")" = help ]'
    install "$SRC"
    [ "$(tmux list-clients -F '#{client_session}')" = console-1 ] || fail "the terminal was disconnected"
    not tmux has-session -t =help 2>/dev/null || fail "the old help is still there"
}

test_upgrade_keeps_a_session_with_a_similar_name() {
    user_home
    install "$SRC"
    tmux new-session -d -s helpdesk '~/.tmux-persistent-console/help-reference.sh'
    install "$SRC"
    tmux has-session -t =helpdesk || fail "the installer stopped the user's session"
}

# The user opened a window there with Ctrl+B C and started a program.
test_upgrade_keeps_programs_in_the_old_help() {
    install "$SRC"
    tmux new-session -d -s help '~/.tmux-persistent-console/help-reference.sh'
    outer -f /dev/null new-session -d -s a 'tmux -L default attach -t =help'
    expect "a terminal shows the old help" eval '[ "$(tmux list-clients -F "#{client_session}")" = help ]'
    tmux new-window -t =help: 'sleep 1000'
    tmux split-window -d -t =help:1 'sleep 1001'
    install "$SRC"
    [ "$(tmux list-panes -s -t =help: -F '#{pane_start_command}' | tr -d '"' | sort | paste -sd' ')" = "sleep 1000 sleep 1001" ] ||
        fail "left in the session: $(tmux list-panes -s -t =help: -F '#{pane_start_command}')"
    [ "$(tmux list-clients -F '#{client_session}')" = help ] || fail "the terminal was moved or disconnected"
}
test_upgrade_keeps_a_session_named_help() {
    install "$SRC"
    tmux new-session -d -s help 'sleep 1000 # vim help-reference.sh'
    install "$SRC"
    tmux has-session -t =help || fail "the installer stopped the user's session"
}

test_the_modes_of_other_commands_stay() {
    mkdir "$HOME/bin"
    echo "notes" > "$HOME/bin/notes.txt"; chmod 600 "$HOME/bin/notes.txt"
    install "$SRC"
    [ "$(stat -c %a "$HOME/bin/notes.txt")" = 600 ] || fail "it changed the mode of the user's file"
}

# A project of the user can have a src folder too. (No network here: it must get as
# far as the download.)
test_in_a_folder_with_other_sources() {
    mkdir -p "$HOME/project/src"; echo "int main;" > "$HOME/project/src/main.c"
    not eval '(cd "$HOME/project" && CI=1 bash < "$SRC/install.sh") > "$WORK/install.log" 2>&1' || fail "it installed"
    grep -q "Failed to download" "$WORK/install.log" || { cat "$WORK/install.log"; fail "it did not try to download"; }
    [ ! -e "$HOME/.tmux-persistent-console" ] || fail "it left files behind"
}

installer_says() { grep -qF -- "$1" "$WORK/install.log" || { cat "$WORK/install.log"; fail "it does not say: $1"; }; }

# Someone who uses tmux already has windows open. A reload would hide them behind the bar
# of pTTY, and only a restart of tmux would bring them back.
test_a_running_tmux_of_the_user_stays_as_it_is() {
    tmux -f /dev/null new-session -d -s work
    tmux set-option -g status-left mine
    install "$SRC"
    [ "$(tmux show-options -gv status-left)" = mine ] || fail "the status bar of the user is gone"
    grep -q 'select-window -t :=1' <<< "$(tmux list-keys -T prefix 1)" || fail "Ctrl+B 1 is changed: $(tmux list-keys -T prefix 1)"
    installer_says "tmux source-file ~/.tmux.conf"
    [ "$(consoles)" = 4 ] || fail "$(consoles) consoles instead of 4"
    tmux source-file "$HOME/.tmux.conf"
    install "$SRC"
    not grep -q "It has not been changed" "$WORK/install.log" || fail "it asks again after the user has switched"
    installer_says "Reloaded config"
}

test_exit_keeps_the_console_in_zsh_without_a_zshrc() {
    command -v zsh > /dev/null || skip "zsh is not installed"
    INNER=default
    SHELL=$(command -v zsh)
    install "$SRC"
    SHELL=/bin/bash # for the terminal
    grep -q safe-exit.sh "$HOME/.zshrc" || fail "no pTTY block in .zshrc"
    attach a 120x30 1
    local pid; pid=$(tmux display-message -p -t =console-1: '#{pane_pid}')
    expect "zsh runs in it" running 1 zsh
    run_here exit
    expect "exit leaves the console" not attached
    [ "$(tmux display-message -p -t =console-1: '#{pane_pid}')" = "$pid" ] || fail "exit ended the console"
}

# Consoles start login shells, and those do not read .bashrc by themselves.
exit_keeps_the_console_in_bash() {
    local pid; pid=$(tmux display-message -p -t =console-1: '#{pane_pid}')
    attach a 120x30 1
    run_here exit
    expect "exit leaves the console" not attached
    [ "$(tmux display-message -p -t =console-1: '#{pane_pid}')" = "$pid" ] || fail "exit ended the console"
}

test_exit_keeps_the_console_in_bash_without_a_login_file() {
    INNER=default
    rm -f "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile"
    install "$SRC"
    exit_keeps_the_console_in_bash
}

test_exit_keeps_the_console_when_the_login_file_skips_bashrc() {
    INNER=default
    echo 'export EDITOR=vi' > "$HOME/.bash_profile"
    install "$SRC"
    exit_keeps_the_console_in_bash
    bash "$HOME/.tmux-persistent-console/ptty" set login on > /dev/null || fail "login on"
    bash "$HOME/.tmux-persistent-console/ptty" set login off > /dev/null || fail "login off"
    grep -q '^# >>> pTTY shell >>>$' "$HOME/.bash_profile" || fail "login off took the line that keeps exit safe"
    sh -c '. "$HOME/.bash_profile"' || fail "sh cannot read it"
}

test_a_login_file_that_reads_bashrc_stays_as_it_is() {
    echo '. ~/.bashrc' > "$HOME/.bash_profile"
    install "$SRC"
    [ "$(cat "$HOME/.bash_profile")" = '. ~/.bashrc' ] || fail "it changed: $(cat "$HOME/.bash_profile")"
}

# The shell that ran the installer has the old PATH.
test_the_closing_lines_name_a_command_that_works() {
    install "$SRC"
    installer_says "~/bin/ptty set login on"
    export PATH="$HOME/bin:$PATH"
    install "$SRC"
    not grep -qF "~/bin/ptty" "$WORK/install.log" || fail "ptty is on PATH, and it names the long way"
}
