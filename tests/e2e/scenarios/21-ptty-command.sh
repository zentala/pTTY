#!/bin/bash
# 21. The ptty command reads, drives and waits for consoles

test_every_command_on_a_real_server() {
    local suite="$SRC/tests/integration/test-ptty-tmux.sh"
    [ -f "$suite" ] || skip "this tree has no ptty command"
    bash "$suite" || fail "see the checks above"
}

console_3_printed() { "$HOME/bin/ptty" read 3 | grep -qx "$1"; }

test_the_installed_command() {
    [ -f "$SRC/src/ptty" ] || skip "this tree has no ptty command"
    touch "$HOME/.bashrc"
    (cd "$SRC" && CI=1 bash install.sh) > "$WORK/install.log" 2>&1 || { cat "$WORK/install.log"; fail "install.sh failed"; }
    [ "$("$HOME/bin/ptty" list | grep -c ' console-')" = 10 ] || fail "ptty list does not show ten consoles"
    "$HOME/bin/ptty" send 3 'echo from''-outside'
    expect "the text reached console 3" console_3_printed from-outside
}
