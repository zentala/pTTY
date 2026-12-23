#!/bin/bash
# 21. The ptty command reads, drives and waits for consoles

suite() {
    [ -f "$SRC/tests/integration/$1" ] || skip "this tree has no ptty command"
    bash "$SRC/tests/integration/$1" || fail "see the checks above"
}
test_read_send_list_and_reset() { suite test-ptty-tmux.sh; }
test_wait() { suite test-ptty-wait.sh; }

console_3_printed() { "$HOME/bin/ptty" read 3 | grep -qx "$1"; }

test_the_installed_command() {
    [ -f "$SRC/src/ptty" ] || skip "this tree has no ptty command"
    touch "$HOME/.bashrc"
    (cd "$SRC" && CI=1 bash install.sh) > "$WORK/install.log" 2>&1 || { cat "$WORK/install.log"; fail "install.sh failed"; }
    [ "$("$HOME/bin/ptty" list | grep -c ' console-')" = 10 ] || fail "ptty list does not show ten consoles"
    "$HOME/bin/ptty" send 3 'echo from''-outside'
    expect "the text reached console 3" console_3_printed from-outside
}
