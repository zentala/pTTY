#!/bin/bash
# ptty wait against a real tmux server. A false "idle" is the worst mistake here:
# an agent would act while its command still runs.

# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# --- wait ------------------------------------------------------------------

ptty send 2 'sleep 2; echo done-sleeping'
assert_eq "wait: idle" idle "$(ptty wait 2 --timeout 20)"
has "idle came after the command ended" done-sleeping "$(ptty read 2)"
printf 'sleep 2\necho script-ended\n' > "$WORK/job.sh"
ptty send 2 "bash $WORK/job.sh"
ptty wait 2 > /dev/null
has "a running bash script is not an idle shell" script-ended "$(ptty read 2)"

# Each command works for two seconds inside something tmux calls "bash".
echo 'sleep 2; touch ended' > "$HOME/job.sh"
busy=(
    '(cd / && sleep 2); touch ended'
    '{ echo a; sleep 2; } | cat; touch ended'
    'for i in 1 2; do sleep 1; done | cat; touch ended'
    'out=$(sleep 2); touch ended'
    'sleep 2 & sleep 2 & wait; touch ended'
    'bash < job.sh'
    'read -t 2 -p "name? " x; touch ended'
    'end=$((SECONDS + 2)); while [ $SECONDS -le $end ]; do :; done; touch ended'
    '(cd / && ~/raw.sh; true); touch ended'
    'for i in 1; do ~/raw.sh; done | cat; touch ended'
    'read -t 2 -n 1 -p "Delete all? [y/N] " x; touch ended'
    '(echo task | ~/keys.sh; true); touch ended'
    '(~/keys.sh < /dev/null; true); touch ended'
    'for i in 1 2; do echo $i; done | ~/keys.sh; touch ended'
    '(echo task | ~/keys.sh 10; true); touch ended'
    '(echo a | more; true); touch ended'
)
# An AI CLI or a pager sets the terminal to single keys itself.
printf '#!/bin/sh\nstty raw -echo; sleep 2; stty sane\n' > "$HOME/raw.sh"
# The same with its input from a pipe: it opens the terminal again for the keys.
# Claude Code has it as number 10.
printf '#!/bin/bash\neval "exec ${1:-7}< /dev/tty"\nstty raw -echo < /dev/tty; sleep 2; stty sane < /dev/tty\n' > "$HOME/keys.sh"
# more reads its keys from standard error. The real one wants a longer text.
mkdir -p "$HOME/bin"
cp "$(command -v bash)" "$HOME/bin/more"
printf 'stty raw -echo <&2; sleep 2; stty sane <&2\n' > "$HOME/more.sh"
echo 'more() { ~/bin/more ~/more.sh; }' >> "$HOME/.bash_profile"
chmod +x "$HOME/raw.sh" "$HOME/keys.sh"
busy_until_done() { # <shell> <command>...
    local shell="$1" command
    shift
    for command in "$@"; do
        rm -f "$HOME/ended"
        ptty send 10 "$command"
        ptty wait 10 --for idle --timeout 20 > /dev/null
        assert_eq "$shell: idle comes after: $command" yes "$([ -e "$HOME/ended" ] && echo yes)"
    done
}
busy_until_done bash "${busy[@]}"
if command -v zsh > /dev/null; then
    echo '{ sleep 600; true } &!' > "$HOME/.zshrc" # stays, and must not count
    ptty send 10 zsh; ptty wait 10 --for idle > /dev/null
    busy_until_done zsh "${busy[@]:0:6}" "${busy[@]:8:2}" "${busy[@]:11:4}"
fi

# The shell reads a slow start file first, and says something while it does.
cp "$HOME/.bash_profile" "$WORK/profile"
echo 'echo welcome; sleep 1.5' >> "$HOME/.bash_profile"
ptty reset 6 --yes
ptty send 6 'sleep 1; touch slow-start-1'; ptty wait 6 --for idle > /dev/null
assert_eq "a slow start file after a reset" yes "$([ -e "$HOME/slow-start-1" ] && echo yes)"
tmux kill-session -t =console-6
printf 'touch pasted-early\ntouch pasted-late' | ptty send 6 - --no-enter
sleep 2 # until the start file has ended
assert_eq "a paste into a console that just woke up runs nothing" no "$([ -e "$HOME/pasted-early" ] && echo yes || echo no)"
cp "$WORK/profile" "$HOME/.bash_profile"

echo 'sleep 600 &' >> "$HOME/.bash_profile"
ptty reset 6 --yes
assert_eq "a job that the start file left behind does not count" idle "$(ptty wait 6 --for idle --timeout 5)"
cp "$WORK/profile" "$HOME/.bash_profile"
for job in 'exec 3>&1; sleep 600 &' 'exec 3<&0; (sleep 600; true) &' 'exec 3>&1 > >(tee -a ~/log) 2>&1'; do
    echo "$job" >> "$HOME/.bash_profile"
    ptty reset 6 --yes
    assert_eq "a job with an inherited file does not count: $job" idle "$(ptty wait 6 --for idle --timeout 5)"
    cp "$WORK/profile" "$HOME/.bash_profile"
done
echo 'set +o emacs' >> "$HOME/.bash_profile"
ptty reset 6 --yes
assert_eq "a prompt that ptty does not know is named" yes "$(grep -q 'no prompt' "$ERR" && echo yes)"
cp "$WORK/profile" "$HOME/.bash_profile"

ptty send 7 'sleep 30'
(sleep 1; tmux kill-session -t =console-7) &
assert_eq "a console that is killed while waiting" 3 "$(code ptty wait 7 --timeout 10)"

ptty send 2 'bash'
assert_eq "a shell inside the shell is idle" idle "$(ptty wait 2 --timeout 10)"

ptty send 3 "printf '\\a'; sleep 30"
sleep 1
assert_eq "list shows the bell" 1 "$(ptty list --json | grep -c '"session":"console-3","state":"needs-you"')"
assert_eq "wait: a bell before the call but after the send" bell "$(ptty wait 3 --timeout 10)"
tmux send-keys -t =console-3: C-c
ptty send 3 "sleep 2; printf '\\a'; sleep 30"
assert_eq "send answers the old bell" 1 "$(ptty list --json | grep -c '"session":"console-3","state":"running"')"
assert_eq "wait: bell" bell "$(ptty wait 3 --for bell --timeout 10)"

# With someone attached tmux does not mark the bell; ptty must still see it.
if command -v script > /dev/null; then
    ptty send 4 'true'
    script -qec 'TERM=xterm tmux -u attach -t =console-4' /dev/null < <(sleep 25) > /dev/null 2>&1 &
    sleep 1
    assert_eq "a client is attached" 1 "$(tmux display-message -p -t =console-4: '#{session_attached}')"
    ptty send 4 "printf '\\a'; sleep 30"
    sleep 1
    assert_eq "wait: bell in an attached console" bell "$(ptty wait 4 --timeout 10)"
    assert_eq "the same bell is not reported twice" 124 "$(code ptty wait 4 --for bell --timeout 1)"
fi

ptty send 8 'for i in 1 2 3; do echo tick; sleep 1; done; sleep 30'
started=$SECONDS
assert_eq "wait: quiet" quiet "$(ptty wait 8 --for quiet --seconds 2 --timeout 20)"
assert_eq "quiet waited for the output to stop" yes "$([ $((SECONDS - started)) -ge 4 ] && echo yes)"
ptty send 9 'echo READY-0; sleep 2; echo READY-$((40 + 2)); sleep 30'
assert_eq "wait: text" text "$(ptty wait 9 --for text --match '^READY-[0-9]{2}$' --timeout 10)"
assert_eq "wait: text printed before the call does not count" 124 \
    "$(code ptty wait 9 --for text --match '^READY-42$' --timeout 1)"
# A look copies the whole history. Console 9 prints nothing now.
mkdir -p "$WORK/count"
printf '#!/bin/bash\n[ "$1" != capture-pane ] || echo look >> "%s/looks"\nexec "%s" "$@"\n' \
    "$WORK" "$(command -v tmux)" > "$WORK/count/tmux"
chmod +x "$WORK/count/tmux"
(PATH="$WORK/count:$PATH"; code ptty wait 9 --for text --match never --timeout 3 > /dev/null)
assert_eq "wait: text does not read a silent console again and again" 2 "$(wc -l < "$WORK/looks" | tr -d ' ')"
assert_eq "wait: timeout" 124 "$(code ptty wait 9 --timeout 1)"
assert_eq "timeout says what to do" yes "$(grep -q 'ptty read 9' "$ERR" && echo yes)"

finish
