#!/bin/bash
# ptty-list.sh - `ptty list`: one row per console, as a table or as JSON.

json_string() {
    local s="$1" bs='\' char code
    s="${s//"$bs"/"$bs$bs"}"
    s="${s//\"/"$bs\""}"
    s="${s//$'\t'/"${bs}t"}"
    s="${s//$'\n'/"${bs}n"}"
    while [[ "$s" =~ [[:cntrl:]] ]]; do
        char="${BASH_REMATCH[0]}"
        printf -v code '%su%04x' "$bs" "'$char"
        s="${s//"$char"/"$code"}"
    done
    printf '"%s"' "$s"
}

print_json_row() { # <number> <session> <state> <command> <title> <path> <idle seconds>
    printf '{"number":%s,"session":%s,"state":%s,"command":%s,"title":%s,"path":%s,"idle_seconds":%s}' \
        "${1:-null}" "$(json_string "$2")" "$(json_string "$3")" "$(json_string "$4")" \
        "$(json_string "$5")" "$(json_string "$6")" "${7:-null}"
}

# Free text goes last, so a long title cannot push the other columns.
print_table_row() { # same arguments as print_json_row
    printf '%-3s %-12s %-10s %-10s %8s  %s  %s\n' "${1:--}" "$2" "$3" "${4:--}" "${7:--}" "${6:--}" "$5"
}

# Calls <row printer> once per console, with <separator> between the calls.
each_console() { # <row printer> <separator>
    local now host session cmd alerts active path title number idle state first=1
    now=$(date +%s); host=$(hostname 2>/dev/null)
    while IFS='|' read -r session cmd alerts active path title; do
        [ -n "$session" ] || continue
        number=""; idle=""
        state=$(console_state "$cmd" "$alerts")
        [[ "$session" =~ ^console-([0-9]+)$ ]] && number="${BASH_REMATCH[1]}"
        [ "$state" = "asleep" ] && cmd=""
        [ -n "$active" ] && idle=$((now > active ? now - active : 0))
        # The host name is what a terminal shows when no program set a title.
        [ "$title" = "$host" ] && title=""
        # list_raw shortens the home folder for people; a script needs the path.
        [[ "$path" == "~"* ]] && path="$HOME${path#\~}"
        [ "$first" -eq 1 ] || printf '%s' "$2"
        first=0
        "$1" "$number" "$session" "$state" "$cmd" "$title" "$path" "$idle"
    done < <(list_raw)
}

cmd_list() {
    [ $# -eq 0 ] || [ "$*" = "--json" ] || usage_error "list takes only --json."
    require_server
    if [ $# -eq 0 ]; then
        printf '%-3s %-12s %-10s %-10s %8s  %s  %s\n' N SESSION STATE PROGRAM IDLE_SEC PATH TITLE
        each_console print_table_row ""
    else
        printf '['
        each_console print_json_row $',\n '
        printf ']\n'
    fi
}
