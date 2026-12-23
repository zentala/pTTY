# shellcheck shell=sh
# login.sh - for `ptty set login on`: `ssh HOST` opens the console you used last.
# Read by a login shell at the end of its start file; .profile is for sh too, so this is
# plain sh. Never use exec here: when tmux fails, the user must get this shell.

_ptty_login() {
    local start
    # sshd names a login shell "-bash". `ssh -t HOST bash` is not one, and scp, rsync,
    # git and `ssh HOST CMD` are not interactive.
    case "$-" in *i*) ;; *) return ;; esac
    case "${ZSH_ARGZERO:-$0}" in -*) ;; *) return ;; esac
    # The terminal that sshd opened, not one inside VS Code, screen or tmux. A program
    # that drives the shell, such as Emacs, says dumb.
    [ -n "${SSH_TTY:-}" ] && [ "$(tty)" = "$SSH_TTY" ] && [ -z "${TMUX:-}" ] || return
    [ "${TERM:-dumb}" != dumb ] || return
    bash -c '. ~/.tmux-persistent-console/lib/config.sh && is_on login' || return

    start=$(date +%s)
    # 124: tmux does not answer.
    timeout 5 tmux list-sessions > /dev/null 2>&1
    if [ $? -ne 124 ]; then
        PTTY_FROM_LOGIN=1 bash ~/.tmux-persistent-console/ptty
        # 10: the user left, see leave.sh. A console that ends at once has a broken
        # shell. Then this one is needed.
        case $? in
            10) \exit 0 ;;
            0) [ $(($(date +%s) - start)) -lt 2 ] || \exit 0 ;;
        esac
    fi
    echo "pTTY could not keep a console open, so this is a normal shell."
    echo "To always get one: ptty set login off"
}
_ptty_login || :
unset -f _ptty_login
