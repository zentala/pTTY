#!/bin/bash
# 33. Icons for terminals with a Nerd Font, plain characters for all others

source "$HERE/home.sh"
INNER=ptty-inner   # the cases that install set it to the default socket

ICON=󰢩
config() { cat "$HOME/.config/ptty/config" 2> /dev/null; }
icons() { mkdir -p "$HOME/.config/ptty"; echo "PTTY_ICONS=$1" > "$HOME/.config/ptty/config"; }
has_private_character() { grep -qP '[\x{E000}-\x{F8FF}\x{F0000}-\x{10FFFD}]' <<< "$1"; }

test_off_has_only_plain_characters() {
    icons off
    start_ptty 213x30
    run_in 2 "sleep 1000"
    expect "the bar is complete" bar_has " F2 sleep "
    local width
    for width in 48 80 120 213; do
        [ "$width" = 213 ] || attach "w$width" "${width}x30"
        expect "the bar has Menu and Help at $width columns" eval 'bar_has " ?" && bar_has " ≡ "'
        not has_private_character "$(bar)" || fail "an icon at $width columns: $(bar)"
    done
}

test_on_marks_the_running_tabs_of_a_wide_screen() {
    icons on
    start_ptty 213x30
    local n
    for n in 1 2 3 4; do expect "F$n has the icon" bar_has " $ICON F$n "; done
    not bar_has "$ICON F5" || fail "an asleep tab has an icon"
    attach b 204x30
    expect "a narrower bar has the logo" bar_has "$ICON pTTY"
    not bar_has "$ICON F1" || fail "an icon on a tab at 204 columns"
}

test_ten_busy_tabs_fit_at_205_columns() {
    awake 10
    echo PTTY_ICONS=on >> "$HOME/.config/ptty/config"
    start_ptty 205x30
    cp "$(command -v sleep)" "$HOME/program8"
    local n
    for n in {1..10}; do run_in "$n" "~/program8 1000"; done
    for n in {1..10}; do expect "F$n names its program" bar_has " $ICON F$n program8 "; done
    local host; host="$(id -un)@$(uname -n)"
    [ "${#host}" -gt 20 ] || bar_has " ${host}  " || fail "the host name is cut off: $(bar)"
    bar_has "F11 Menu" && bar_has "F12 Help" || fail "Menu or Help is cut off: $(bar)"
}

test_ptty_set_changes_the_running_bar() {
    start_ptty 213x30
    expect "plain characters at first" bar_has ">_ pTTY"
    run_here "~/.tmux-persistent-console/ptty set icons on"
    expect "the tabs have icons" bar_has " $ICON F2 "
    run_here "clear; ~/.tmux-persistent-console/ptty set icons off"
    expect "plain characters again" bar_has ">_ pTTY"
    [ "$(config)" = "PTTY_ICONS=off" ] || fail "the config is: $(config)"
}

# What a new user sees. The answer needs a terminal, so this one runs in one.
installs_with_answer() { # <answer> <icons>
    open_terminal "a$1" 100x40 "bash -c 'cd $SRC && env -u CI -u CONTAINER bash install.sh --no-systemd; echo installed-\$?; sleep 100'"
    expect "it asks" sees "Do you see a small screen here? [y/N]"
    sees "$ICON" || fail "it shows no icon"
    type_text "$1"; key Enter
    expect "it installs" sees installed-0
    [ "$(bash "$DIR/ptty" set | sed -n 's/^icons *\([a-z]*\) .*/\1/p')" = "$2" ] || fail "'$1' did not switch icons $2"
}

test_the_installer_asks_a_person() {
    INNER=default
    hide_commands fzf   # the package manager of this case does nothing
    installs_with_answer y on
    uninstall
    [ ! -e "$HOME/.config" ] || fail "uninstall left its own setting: $(find "$HOME/.config")"
    installs_with_answer n off
}

test_the_installer_without_a_person() {
    INNER=default
    install "$SRC"
    [ -z "$(config)" ] || fail "it wrote settings nobody chose: $(config)"
    [ "$(inner show-options -gv @ptty_icons)" = off ] || fail "icons are on"
    install "$SRC" --icons on
    [ "$(inner show-options -gv @ptty_icons)" = on ] || fail "--icons on did nothing"
    not install_quietly --icons maybe || fail "it took a wrong value"
}
install_quietly() { (cd "$SRC" && CI=1 bash install.sh "$@") > /dev/null 2>&1; }

test_an_upgrade_from_v0_2_1_keeps_the_icons() {
    [ -n "$OLD" ] || skip "the tag v0.2.1 is missing, get it with: git fetch --tags"
    INNER=default
    install "$OLD"
    attach a 213x30
    install "$SRC" --update
    expect "the icons are still there" bar_has " $ICON F1 "
    "$HOME/bin/ptty" set icons off > /dev/null
    install "$SRC" --update
    expect "the next update keeps the new choice" bar_has ">_ pTTY"
}
