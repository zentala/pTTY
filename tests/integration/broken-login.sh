#!/bin/bash
# broken-login.sh - breaks pTTY in every way we know while `ptty set login on` is active,
# and checks that the person still reaches the server. Sourced by test-ptty-ssh.sh.
#
# Every case runs for all users in $BROKEN_FOR at once. HOMES (on the server) holds a
# copy of their home directories, and repair puts it back.

BROKEN_FOR=(testuser zshuser)
RESCUE='rm .tmux-persistent-console/login.sh' # docs/remote-access.md names it

for_each_home() { # <shell code>: runs in each home directory, as that user
    local user
    for user in "${BROKEN_FOR[@]}"; do on_server "su $user -c 'cd ~$user && $1'"; done
}
save_homes() { on_server "mkdir /homes && for user in ${BROKEN_FOR[*]}; do cp -a /home/\$user /homes/; done"; }
repair() {
    on_server "for user in ${BROKEN_FOR[*]}; do chmod -R u+w /home/\$user; rsync -a --delete /homes/\$user/ /home/\$user/; done
        [ ! -e /usr/bin/tmux.real ] || mv /usr/bin/tmux.real /usr/bin/tmux"
}
restart_tmux() { for_each_home 'tmux kill-server; true'; }

shell_or_not() { grep -q 'tmux=\[\]' "$1" && echo shell || cat "$1"; }
# With a small damage pTTY may still open a console, which is as good.
place() { grep -q 'tmux=\[/' "$1" && echo console || shell_or_not "$1"; }

# reaches <case> [seconds before typing]: ssh, and the three ways that must always work.
reaches() {
    local user ways place
    for user in "${BROKEN_FOR[@]}"; do
        person "$user" "${2:-2}" "$ASK" > "$WORK/$user.login" &
        always_works "$user" &
    done
    wait
    for user in "${BROKEN_FOR[@]}"; do
        place=$(place "$WORK/$user.login")
        if [ "$place" = console ]; then check "$user, $1: ssh opens a console" console "$place"
        else check "$user, $1: ssh opens a shell" shell "$place"; fi
        ways="$(shell_or_not "$WORK/$user.bash") $(cat "$WORK/$user.command")"
        check "$user, $1: ssh -t HOST bash, ssh HOST COMMAND" "shell hi" "$ways"
    done
}
always_works() { # <user>
    person "$1" 2 "$ASK" bash > "$WORK/$1.bash"
    as "$1" echo hi > "$WORK/$1.command" 2> /dev/null
}

# switches_off <case> [command]: after it ssh opens a shell and pTTY says nothing.
switches_off() {
    local user
    for user in "${BROKEN_FOR[@]}"; do
        as "$user" "${2:-ptty set login off}" > "$WORK/$user.off" 2>&1
        check "$user, $1: ${2:-ptty set login off}" 0 $?
        person "$user" 2 "$ASK" > "$WORK/$user.login" &
    done
    wait
    for user in "${BROKEN_FOR[@]}"; do
        check "$user, $1: login is off now" "shell 0" \
            "$(shell_or_not "$WORK/$user.login") $(grep -cE "pTTY could not|No console is open|Opening your console" "$WORK/$user.login")"
    done
}

broken_files() {
    local file how
    for file in login.sh ptty lib/config.sh lib/session-list.sh lib/ptty-common.sh safe-exit.sh; do
        for how in missing empty cut; do
            for_each_home "cd .tmux-persistent-console && cp $file /tmp/whole && rm $file && case $how in
                empty) touch $file ;; cut) head -c \$((\$(wc -c < /tmp/whole) / 2)) /tmp/whole > $file ;; esac; rm /tmp/whole"
            reaches "$file is $how"
            [ "$how" = missing ] || [ "$file" != login.sh ] || [ "$how" = empty ] ||
                check "a desktop login that reads .profile, $file is $how" alive \
                    "$(on_server "su testuser -c 'cd; sh -c \". ~/.profile; echo alive\"' 2> /dev/null")"
            case "$file" in ptty|lib/*) switches_off "$file is $how" "$RESCUE" ;; esac
            repair
        done
    done
}

broken_settings() {
    for_each_home 'chmod 000 .config/ptty/config'
    reaches "the config cannot be read"
    repair
    for_each_home 'head -c 3000 /dev/urandom > .config/ptty/config'
    reaches "the config is rubbish"
    switches_off "the config is rubbish"
    repair
}

# The homes move to a small disk of their own, which is then filled to the last byte.
full_and_read_only_home() {
    for_each_home 'chmod -R a-w ~'
    switches_off_not_possible "the home is read-only"
    repair
    on_server "for user in ${BROKEN_FOR[*]}; do cp -a /home/\$user /full/ && sed -i \"s|:/home/\$user:|:/full/\$user:|\" /etc/passwd; done
        cat /dev/zero > /full/rest 2> /dev/null; ! echo x > /full/one-more 2> /dev/null" || echo "the disk is not full"
    opens_a_console "the disk is full"
    switches_off "the disk is full"
    on_server 'sed -i "s|:/full/|:/home/|" /etc/passwd; rm -rf /full/*'
}
switches_off_not_possible() {
    local user
    opens_a_console "$1"
    for user in "${BROKEN_FOR[@]}"; do
        check "$user, $1: set login off names the way in" 1 "$(as "$user" ptty set login off 2>&1 | grep -c 'ssh -t HOST bash')"
    done
}

# opens_a_console <case>: pTTY itself still works, and so do the other ways.
opens_a_console() {
    local user
    for user in "${BROKEN_FOR[@]}"; do
        person "$user" 4 $'\002d' > /dev/null &
        always_works "$user" &
    done
    sleep 3
    for user in "${BROKEN_FOR[@]}"; do check "$user, $1: ssh opens a console" console "$(looks_at "$user" | sed 's/-.*//')"; done
    wait
    for user in "${BROKEN_FOR[@]}"; do
        check "$user, $1: ssh -t HOST bash, ssh HOST COMMAND" "shell hi" "$(shell_or_not "$WORK/$user.bash") $(cat "$WORK/$user.command")"
    done
}

broken_tmux() {
    for_each_home 'printf "this is no command\nif-shell {\n" >> .tmux.conf'; restart_tmux
    opens_a_console "a syntax error in .tmux.conf"
    repair
    for_each_home 'echo "set -g default-command false" >> .tmux.conf'; restart_tmux
    reaches "the shell of a console ends at once"
    for_each_home 'echo "set -g default-command \"sleep 3\"" >> .tmux.conf'; restart_tmux
    reaches "the shell of a console ends after 3 seconds" 6
    repair; restart_tmux
    TERMINAL=xterm-nobody-knows reaches "tmux does not know the terminal"
    hanging_tmux
}

# The server stops between the check in login.sh and the attach. Ctrl+C does not help then.
hanging_tmux() {
    local user
    for_each_home 'bash .tmux-persistent-console/setup.sh > /dev/null'
    on_server 'mv /usr/bin/tmux /usr/bin/tmux.real'
    printf '#!/bin/sh\n[ "$1" != attach-session ] || pkill -STOP -u "$(id -u)" -f "^tmux.* new-session"\nexec tmux.real "$@"\n' | in_place_of_tmux
    for user in "${BROKEN_FOR[@]}"; do person "$user" 3 "" > "$WORK/$user.login" & done
    wait
    for user in "${BROKEN_FOR[@]}"; do
        check "$user, tmux hangs on attach: the screen names the way in" 1 "$(grep -c 'ssh -t HOST bash' "$WORK/$user.login")"
    done
    reaches "tmux has stopped" 7
    switches_off "tmux has stopped"
    on_server 'pkill -CONT tmux'
    repair
}

# The installer is killed while it replaces the files, so old and new ones are mixed.
stopped_update() {
    for_each_home 'cd .tmux-persistent-console && for f in *.sh lib/*.sh ptty; do echo "# older" >> $f; done'
    printf '#!/bin/bash\ncase "$*" in /tmp/tmp.*/ptty\\ *) head -c 100 "$1" > "${!#}"; kill -9 $PPID ;; esac\nexec /bin/cp "$@"\n' |
        on_server 'mkdir -p /stub && cat > /stub/cp && chmod +x /stub/cp'
    for_each_home 'cd /tmp/ptty && PATH=/stub:$PATH CI=1 bash install.sh --update > /dev/null 2>&1; true'
    check "the update has stopped half way" "new old" "$(on_server 'cd ~testuser/.tmux-persistent-console
        for f in login.sh ptty; do grep -q "^# older" $f && echo old || echo new; done' | paste -sd' ')"
    opens_a_console "an update stopped in the middle"
    switches_off "an update stopped in the middle"
    repair
}

broken_login_checks() {
    for user in "${BROKEN_FOR[@]}"; do as "$user" ptty set login on > /dev/null; done
    save_homes
    broken_files
    broken_settings
    full_and_read_only_home
    stopped_update
    broken_tmux
}
