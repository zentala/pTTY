#!/bin/bash
# config.sh - the settings in ~/.config/ptty/config: login, icons, awake and updates.
# A line there is PTTY_ICONS=on. The file is read as text and never run.

CONFIG="$HOME/.config/ptty/config"

setting_key() { echo "PTTY_$(tr '[:lower:]' '[:upper:]' <<< "$1")"; }

# What the user wrote for a setting, without quotes and comment.
config_value() { # <setting>
    # \xEF\xBB\xBF: the mark some Windows editors put at the start of a file.
    LC_ALL=C sed -n $'1s/^\xEF\xBB\xBF//; s/^[[:space:]]*\\(export[[:space:]]\\{1,\\}\\)\\{0,1\\}'"$(setting_key "$1")"'[[:space:]]*=//p' \
        "$CONFIG" 2>/dev/null | tail -n 1 |
        LC_ALL=C sed -e 's/[[:space:]]*#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e "s/^\([\"']\)\(.*\)\1\$/\2/"
}

setting_accepts() { # <setting> <value>
    case "$1=$2" in
        login=on|login=off|icons=on|icons=off|updates=on|updates=off|awake=[1-9]|awake=10) ;;
        *) return 1 ;;
    esac
}

# The value in use: what the user wrote when it makes sense, or else the default.
setting() { # <setting>
    local value
    value=$(config_value "$1")
    if setting_accepts "$1" "$value"; then echo "$value"
    else case "$1" in awake) echo 4 ;; updates) echo on ;; *) echo off ;; esac; fi
}

is_on() { [ "$(setting "$1")" = on ]; }

# Changes one line and keeps the others. Needs rc-files.sh.
write_setting() { # <setting> <value>
    local key text
    key=$(setting_key "$1")
    mkdir -p "${CONFIG%/*}" && read_rc_file "$CONFIG" || return
    text=$(LC_ALL=C awk -v key="$key" -v new="$key=$2" '
        $0 ~ "^(\357\273\277)?[ \t]*(export[ \t]+)?" key "[ \t]*=" { if (!done) print new; done = 1; next }
        { print }
        END { if (!done) print new }' < <(printf '%s' "$RC_TEXT"))
    write_rc_file "$CONFIG" "$text"$'\n'
}
