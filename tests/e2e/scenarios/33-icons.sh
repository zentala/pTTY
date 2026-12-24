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

# A phone has no Nerd Font, and `icons on` is one setting for the whole server.
no_icon() { # <where>
    not has_private_character "$(screen)" || fail "an icon $1: $(screen)"
}
test_no_icon_under_70_columns() {
    icons on
    start_ptty 70x30
    expect "at 70 columns the logo is an icon" bar_has "$ICON pTTY"
    local width
    for width in 40 48 69; do
        attach "w$width" "${width}x40"
        expect "the bar has Menu and Help at $width columns" eval 'bar_has " ≡ " && bar_has " ?"'
        no_icon "at $width columns"
        key C-F11
        expect "the manager opens" manager_lists 10
        no_icon "in the manager at $width columns"
        key Esc
        expect "the manager closes" not manager_lists 10
        key C-F12
        expect "the help opens" sees "SWITCH"
        no_icon "in the help at $width columns"
        type_text q
        expect "the help closes" not sees "SWITCH"
        key Prefix; type_text R
        expect "the reset asks" sees "Keep it"
        no_icon "in the reset question at $width columns"
        key Esc
        expect "the question closes" not sees "Keep it"
    done
}

complete() { bar_has " F1 " && bar_has "F10 " && bar_has "F11 Menu" && bar_has "F12 Help"; }

# Ten busy tabs, F10 among them, so nothing is left to hide behind.
test_every_width_shows_what_fits() {
    awake 10
    start_ptty 80x30
    cp "$(command -v sleep)" "$HOME/program8"
    local n icons width icon name
    for n in {1..10}; do run_in "$n" "~/program8 1000"; done
    for icons in on off; do
        inner set-option -g @ptty_icons "$icons"
        for width in 80 92 93 110 120 160 204 205; do
            attach "$icons$width" "${width}x30"
            icon="" name=""
            [ "$icons" = off ] || [ "$width" -lt 93 ] || icon="$ICON "
            [ "$width" -lt 160 ] || [ "$icons$width" = on160 ] || [ "$icons$width" = on204 ] || name="program8 "
            [ "$icons$width" != off160 ] || name="program "
            expect "all of the bar is there, icons $icons, $width columns" complete
            for n in {1..10}; do expect "tab $n, icons $icons, $width columns" bar_has " ${icon}F$n $name"; done
            [ -n "$icon" ] || not bar_has "$ICON F" || fail "an icon on a tab, icons $icons, $width columns: $(bar)"
            [ -n "$name" ] || not bar_has program || fail "a name on a tab, icons $icons, $width columns: $(bar)"
            echo "$icons $width $(bar)" # for whoever reads the log
        done
    done
}

test_an_asleep_tab_has_a_dark_icon() {
    icons on
    start_ptty 120x30
    expect "F10 sleeps and has an icon" bar_has " $ICON F10 "
    expect "in the dark colour" tab_asleep "$ICON F10"
    not tab_asleep "$ICON F2" || fail "an awake tab is dark"
}

test_a_long_host_name_never_cuts_menu_and_help() {
    icons on
    start_ptty 120x30
    inner set-environment -g USER a-user-with-a-very-long-name-of-fifty-characters-xx
    USER=a-user-with-a-very-long-name-of-fifty-characters-xx attach b 120x30
    expect "all of the bar is there" complete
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
