#!/bin/bash
# 26. Keys, focus and clipboard for AI programs

SHIFT_ENTER='\033[27;2;13~'   # what a terminal sends once tmux asked for such keys

# raw_program <bytes it prints first>: shows in console-1 every byte it receives.
raw_program() {
    run_here "printf 'ready$1\\n'; stty raw -echo; cat -v"
    expect "the program runs" running 1 cat
}

test_shift_enter_reaches_a_program_that_wants_it() {
    start_ptty
    raw_program '\033[>4;2m'   # Claude Code asks this way
    send_bytes "$SHIFT_ENTER"
    expect "it is not a plain Enter" sees '^[[13;2u'
}

asked_for_long_keys() { grep -qE $'\033\\[>4;[12]m' "$WORK/to-terminal"; }

# Older tmux drops such a key when a program does not want it, so it must not ask.
test_tmux_asks_the_terminal_from_3_5_on() {
    start_ptty
    open_terminal b 120x30 "script -qfc 'tmux -u -L $INNER attach -t =console-2' $WORK/to-terminal"
    expect "the second terminal shows console-2" bar_has " F10 "
    if tmux_at_least 3.5; then
        expect "it is asked for Shift+Enter as a key of its own" asked_for_long_keys
    else
        holds "it is not asked for keys that would get lost" not asked_for_long_keys
    fi
}

test_shift_enter_in_a_shell_is_enter() {
    tmux_at_least 3.5 || skip "tmux does not ask the terminal for Shift+Enter here"
    start_ptty
    type_text 'echo ran-$((40 + 2))'; send_bytes "$SHIFT_ENTER"
    expect "the command ran" sees ran-42
}

# In this mode a terminal sends the prefix and Ctrl+Alt+R in the long form too.
test_ptty_keys_work_in_extended_key_mode() {
    tmux_at_least 3.5 || skip "tmux does not ask the terminal for the long form here"
    start_ptty
    send_bytes '\033[27;5;98~3'
    expect "Ctrl+B 3 opens console-3" on_console 3
    send_bytes '\033[27;5;98~\033[27;2;82~'
    expect "Ctrl+B R asks" sees "Reset console F3"
    key Esc
}

# Alt+1 is a key of its own. Esc, a pause and 1 are two.
test_esc_is_passed_on_at_once() {
    start_ptty
    raw_program ''
    send_bytes '\033'; sleep 0.2; type_text 1
    expect "the program gets both" sees '^[1'
}

test_a_program_learns_that_you_left() {
    start_ptty
    raw_program '\033[?1004h'
    key C-F2; expect "console-2 is open" on_console 2
    expect "it gets the focus-out code" pane_has 1 '^[[O'
}

terminal_clipboard() { outer list-buffers -F '#{buffer_sample}' 2>/dev/null; }

test_a_program_cannot_touch_the_clipboard() {
    start_ptty
    outer set -s set-clipboard on   # this terminal would obey
    inner set-buffer copied-elsewhere
    run_here "printf '\\033]52;c;aG9zdGlsZQ==\\007'"
    raw_program '\033]52;c;?\007'
    holds "the clipboard is as it was" eval '[ -z "$(terminal_clipboard)" ]'
    [ "$(inner list-buffers -F '#{buffer_sample}')" = copied-elsewhere ] || fail "a program changed the tmux buffer"
    not sees "$(printf copied-elsewhere | base64)" || fail "a program read what was copied in another console"
}

test_a_program_cannot_reach_the_terminal_past_tmux() {
    tmux_at_least 3.3 || skip "tmux 3.2 cannot refuse it"
    start_ptty
    outer set -s set-clipboard on
    run_here "printf '\\033Ptmux;\\033\\033]52;c;aG9zdGlsZQ==\\007\\033\\\\'; echo done-\$((40 + 2))"
    expect "the program ran" sees done-42
    holds "the clipboard is as it was" eval '[ -z "$(terminal_clipboard)" ]'
}

test_a_selection_reaches_the_terminal() {
    start_ptty
    outer set -s set-clipboard on
    run_here 'echo pick-$((40 + 2))'; expect "the text is there" sees pick-42
    inner copy-mode -t =console-1:
    inner send-keys -t =console-1: -X search-backward pick-42
    inner send-keys -t =console-1: -X select-line
    inner send-keys -t =console-1: -X copy-selection-and-cancel
    expect "the terminal gets it" eval '[[ "$(terminal_clipboard)" == *pick-42* ]]'
}

test_long_output_stays_readable() {
    start_ptty
    run_here 'seq 1 $((30 * 1000))'
    expect "all of it is there" sees 30000
    expect "the first line is still there" eval '[ "$(pane 1 | grep -cx 7)" = 1 ]'
}
