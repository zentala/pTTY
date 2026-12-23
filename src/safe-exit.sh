#!/bin/bash
# safe-exit.sh - loaded by .bashrc and .zshrc. In a console `exit` leaves: this
# terminal goes, the console and its shell stay.

_ptty_pane() { tmux display-message -p -t "$TMUX_PANE" "$1" 2>/dev/null; }

# True in the shell that a console started with. A shell inside it (bash, nix-shell,
# a container) can end without closing the console.
_ptty_owns_console() {
    local depth="${BASH_SUBSHELL:-0}"
    [ -z "${ZSH_VERSION:-}" ] || depth="$ZSH_SUBSHELL"
    [ -n "${TMUX:-}" ] && [ "$depth" -eq 0 ] &&
        [ "$(_ptty_pane '#{m/r:^console-([1-9]|10)$,#{session_name}} #{pane_pid}')" = "1 $$" ]
}

safe_exit() {
    local last_status=$? number
    # In a second window or a split pane of a console, exit closes only that.
    if ! _ptty_owns_console || [ "$(_ptty_pane '#{session_windows} #{window_panes}')" != "1 1" ]; then
        builtin exit "${1:-$last_status}"
    fi
    number=$(_ptty_pane '#{s/console-//:session_name}')
    # An agent has sent it. Without this check tmux detaches somebody elsewhere.
    if [ "$(_ptty_pane '#{session_attached}')" = 0 ]; then
        echo "Nobody is attached, so exit does nothing. Clean shell: ptty reset $number --yes"
    else
        # Without -t: the terminal that typed last.
        tmux detach-client -E "exec bash ~/.tmux-persistent-console/leave.sh $number"
    fi
    # The shell stays, but a sourced script must not go on after its `exit`.
    kill -INT $$
}

# logout too: a login shell names it in its Ctrl+D warning.
alias exit='safe_exit' logout='safe_exit'

# Ctrl+D (EOF) ends the shell without running safe_exit. Make the shell answer
# with its own "Use "exit" to leave the shell" hint instead. zsh still exits
# after ten in a row, a limit it does not let us change.
if [ -n "${PS1:-}" ] && _ptty_owns_console; then
    if [ -n "${ZSH_VERSION:-}" ]; then
        setopt IGNORE_EOF
    elif [ -n "${BASH_VERSION:-}" ]; then
        IGNOREEOF=1000
    fi
fi
