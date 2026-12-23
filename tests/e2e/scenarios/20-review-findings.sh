#!/bin/bash
# 20. Findings of the independent review: right terminal, no code from names

# Terminal a on console-1 opens the manager, then b becomes the last active one.
manager_on_a_while_b_types() {
    start_ptty 120x30
    attach b 100x28 2
    expect "terminal b shows console-2" on_console 2
    CLIENT=a; key C-F11
    expect "the manager opens on a" sees "Enter open"
    sleep 1.2
    CLIENT=b; type_text "x"; expect "b types" sees "x"
    CLIENT=a
}
b_stays() { CLIENT=b; holds "terminal b is left alone" on_console 2; }

test_manager_key_moves_own_terminal() {
    manager_on_a_while_b_types; key F5
    expect "terminal a goes to console-5" on_console 5; b_stays
}
test_manager_enter_moves_own_terminal() {
    manager_on_a_while_b_types; key Down; key Down; key Enter
    expect "terminal a goes to console-3" on_console 3; b_stays
}
test_manager_detach_detaches_own_terminal() {
    manager_on_a_while_b_types; key C-d
    expect "terminal a is detached" detached; b_stays
}
test_arrow_moves_own_terminal() {
    start_ptty 120x30; attach b 100x28 2; CLIENT=a; sleep 1.2
    CLIENT=b; type_text x; expect "b types" sees x
    CLIENT=a; key C-S-Right; expect "a goes to console-2" on_console 2; b_stays
}
test_names_run_nothing_and_forge_nothing() {
    start_ptty 120x30
    run_in 2 "exec -a 'x|y|a[\$(id>$HOME/PWNED)]' sleep 300"
    run_in 3 "mkdir -p \$'$HOME/n\\n|1|bash|/|x|console-9' && cd \$'$HOME/n\\n|1|bash|/|x|console-9' && printf '\\033]2;t|1|2\\007' && sleep 299"
    inner new-session -d -s 'dev|main'
    expect "console-3 is busy" running 3 sleep
    key C-F11
    expect "the manager opens" sees "Enter open"
    expect "own session keeps its name" sees "dev|main"
    [ ! -e "$HOME/PWNED" ] || fail "a program name was run as a command"
    [ "$(screen | grep -cE '^.{0,10}F9 ')" = 1 ] || fail "a folder name forged a row"
    [ "$(screen | grep -c 'sleep\|x y a')" -ge 2 ] || fail "the two programs are not listed"
}
test_missing_console_1_is_created_not_10() {
    start_ptty 120x30
    key C-F2; expect "on 2" on_console 2
    inner kill-session -t =console-1
    TMUX="$TMUX_TMPDIR/tmux-$(id -u)/$INNER,0,0" bash "$HOME/.tmux-persistent-console/setup.sh"
    console_exists 1 || fail "setup did not create console-1"
}
test_exit_status_and_subshell() {
    start_ptty 120x30
    run_here '(exit 42); echo "sub=$?"'; expect "a subshell exit asks nothing" sees "sub=42"
    run_here 'bash'; run_here '(exit 41); exit'; run_here 'echo "nested=$?"'
    expect "nested exit keeps the last status" sees "nested=41"
}
test_repair_keeps_program_modes() {
    start_ptty 120x30
    run_here "printf '\\033[?1000h\\033[?2004h'; cat -v"
    expect "cat runs" running 1 cat
    expect "mouse on" eval '[ "$(pane_info 1 "#{mouse_standard_flag}")" = 1 ]'
    key C-M-r; expect "it is asked to redraw" sees "^L"
    [ "$(pane_info 1 '#{mouse_standard_flag}')" = 1 ] || fail "mouse mode was switched off"
}
test_repair_keeps_a_paste_from_running() {
    start_ptty 120x30
    key C-M-r
    send_bytes '\033[200~echo pas""ted-1\necho pas""ted-2\n\033[201~'
    expect "the paste is on the prompt" sees 'pas""ted-2'
    holds "no pasted line runs before Enter" not sees 'pasted-1'
}
test_session_name_that_ends_in_a_bar() {
    start_ptty 120x30
    inner new-session -d -s dev; inner new-session -d -s 'dev|'
    key C-F11; expect "the manager lists it" sees 'dev|'
    local i; for i in {1..11}; do key Down; done; key Enter
    expect "Enter opens that session, not dev" eval '[ "$(inner list-clients -F "#{client_session}")" = "dev|" ]'
}
test_repair_resets_a_shell() {
    start_ptty 120x30
    run_here "printf '\\033[?1000h'"
    expect "mouse on" eval '[ "$(pane_info 1 "#{mouse_standard_flag}")" = 1 ]'
    key C-M-r
    expect "a mode left behind is cleared" eval '[ "$(pane_info 1 "#{mouse_standard_flag}")" = 0 ]'
}
