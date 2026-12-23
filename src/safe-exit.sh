#!/bin/bash
# ~/.tmux-persistent-console/safe-exit.sh - Safe exit wrapper for tmux sessions
# Prevents accidental session termination

# True in the shell that owns the tmux pane. A shell started inside it (bash,
# nix-shell, a container) can end without closing the console, so it is not guarded.
_ptty_owns_pane() {
    local depth="${BASH_SUBSHELL:-0}"
    [ -z "$ZSH_VERSION" ] || depth="$ZSH_SUBSHELL"
    [ -n "$TMUX" ] && [ "$depth" -eq 0 ] && [ "$$" = "$(tmux display-message -p -t "$TMUX_PANE" '#{pane_pid}' 2>/dev/null)" ]
}

safe_exit() {
    local last_status=$?
    # ANSI color codes
    local GRAY_BG='\033[48;5;240m'   # Gray background
    local WHITE_TEXT='\033[97m'       # White text
    local BLACK_TEXT='\033[30m'       # Black text for brackets
    local RESET='\033[0m'             # Reset colors
    local BOLD='\033[1m'              # Bold text

    # Key button style with visible brackets
    local BRACKET="${GRAY_BG}${BLACK_TEXT}${BOLD}"
    local KEY_TEXT="${GRAY_BG}${WHITE_TEXT}${BOLD}"
    local KEY_END="${RESET}"

    # Cleanup function - always executed on exit
    _safe_exit_cleanup() {
        trap - INT EXIT TERM
    }

    if _ptty_owns_pane; then
        # Ensure cleanup always runs
        trap '_safe_exit_cleanup' EXIT INT TERM

        # Get current session name for restart
        local session_name=$(tmux display-message -p '#S')

        while true; do
            echo ""
            echo "This console is persistent. Leaving does not have to stop it."
            echo ""
            echo "What do you want to do?"
            echo -e "  ${BRACKET}[${KEY_TEXT} ENTER ${BRACKET}]${KEY_END}      Detach. Everything keeps running (recommended)"
            echo -e "  ${BRACKET}[${KEY_TEXT} SHIFT ${BRACKET}]${KEY_END} + ${BRACKET}[${KEY_TEXT} Y ${BRACKET}]${KEY_END}  Reset this console to a clean shell"
            echo -e "  ${BRACKET}[${KEY_TEXT} ESC ${BRACKET}]${KEY_END}        Stay here"
            echo ""
            printf "Your choice: "

            # Read single character (works in both bash and zsh)
            # Ctrl+C handling via main trap (EXIT INT TERM)
            if [ -n "$ZSH_VERSION" ]; then
                # In zsh, read -k 1 reads one character including newline
                read -k 1 choice 2>/dev/null || {
                    # Ctrl+C pressed during read
                    echo ""
                    echo "[OK] Staying in session. You can continue working."
                    return 0
                }
                # If it's a newline, convert to empty string
                if [[ "$choice" == $'\n' ]]; then
                    choice=""
                fi
            else
                # In bash, read -n 1 works as expected
                read -n 1 choice 2>/dev/null || {
                    # Ctrl+C pressed during read
                    echo ""
                    echo "[OK] Staying in session. You can continue working."
                    return 0
                }
            fi

            # Show what was pressed (visual feedback)
            case "$choice" in
                Y)
                    echo "SHIFT+Y"
                    ;;
                y)
                    echo "y"
                    ;;
                $'\e')
                    echo "ESC"
                    ;;
                "")
                    echo "ENTER"
                    ;;
                *)
                    echo "'$choice'"
                    ;;
            esac
            echo ""

            case "$choice" in
                Y)
                    # Respawns the shell in place: this shell ends here, the
                    # session and everyone attached to it stay.
                    ~/.tmux-persistent-console/restart-session.sh "$session_name"
                    return 0
                    ;;
                $'\e')
                    echo "[OK] Staying in session. You can continue working."
                    return 0
                    ;;
                "")
                    echo "✓ Detached from persistent tmux session '$session_name'"
                    sleep 0.8
                    if ! tmux detach-client 2>/dev/null; then
                        echo "[ERROR] Failed to detach from tmux session"
                        echo "You may need to close the terminal manually"
                        sleep 2
                        return 1
                    fi
                    return 0
                    ;;
                y)
                    echo -e "[!] You pressed ${BRACKET}[${KEY_TEXT} y ${BRACKET}]${KEY_END} (lowercase). You need ${BRACKET}[${KEY_TEXT} SHIFT ${BRACKET}]${KEY_END} + ${BRACKET}[${KEY_TEXT} Y ${BRACKET}]${KEY_END} to restart session."
                    sleep 2
                    # Loop continues, showing menu again
                    ;;
                *)
                    echo -e "[!] Invalid choice. Please press ${BRACKET}[${KEY_TEXT} ENTER ${BRACKET}]${KEY_END}, ${BRACKET}[${KEY_TEXT} SHIFT ${BRACKET}]${KEY_END} + ${BRACKET}[${KEY_TEXT} Y ${BRACKET}]${KEY_END}, or ${BRACKET}[${KEY_TEXT} ESC ${BRACKET}]${KEY_END}"
                    sleep 1
                    # Loop continues, showing menu again
                    ;;
            esac
        done
    else
        # Nothing to protect: exit normally, keeping the status code.
        builtin exit "${1:-$last_status}"
    fi
}

# logout too: a login shell names it in its Ctrl+D warning.
alias exit='safe_exit' logout='safe_exit'

# Ctrl+D (EOF) ends the shell without running safe_exit. Make the shell answer
# with its own "Use "exit" to leave the shell" hint instead. zsh still exits
# after ten in a row, a limit it does not let us change.
if [ -n "$PS1" ] && _ptty_owns_pane; then
    if [ -n "$ZSH_VERSION" ]; then
        setopt IGNORE_EOF
    elif [ -n "$BASH_VERSION" ]; then
        IGNOREEOF=1000
    fi
fi
