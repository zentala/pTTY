#!/bin/bash
# Unit tests for src/lib/rc-files.sh: what pTTY writes into .bashrc and friends.

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../src/lib/rc-files.sh
source "$ROOT_DIR/src/lib/rc-files.sh"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FILE="$WORK/bashrc"

FAILURES=0
CHECKS=0

assert_eq() {
    CHECKS=$((CHECKS + 1))
    [ "$2" = "$3" ] && return
    printf 'FAIL: %s\n--- expected\n%s\n--- got\n%s\n' "$1" "$2" "$3"
    FAILURES=$((FAILURES + 1))
}

add_both() {
    add_to_rc_file "$FILE" top "$PTTY_PATH_BLOCK" && add_to_rc_file "$FILE" bottom "$PTTY_RC_BLOCK"
}
content() { cat "$FILE" && echo end; }

# adds_and_removes <description> <content>: the file comes back as it was.
adds_and_removes() {
    printf '%b' "$2" > "$FILE"
    local before once
    before=$(content)
    add_both
    once=$(content)
    assert_eq "$1: PATH comes first" "# >>> pTTY path >>>" "$(head -n 1 "$FILE")"
    assert_eq "$1: a block starts its own line" 1 "$(grep -cx '# >>> pTTY >>>' "$FILE")"
    add_both
    assert_eq "$1: a second time changes nothing" "$once" "$(content)"
    clean_rc_file "$FILE" > /dev/null
    assert_eq "$1: comes back unchanged" "$before" "$(content)"
    assert_eq "$1: no copy stays behind" 1 "$(find "$WORK" -type f | wc -l | tr -d ' ')"
}

adds_and_removes "ordinary" 'alias ll="ls -l"\nexport A=1\n'
adds_and_removes "blank lines only" '\n\n'
adds_and_removes "blank lines at the end" 'export A=1\n\n\n'
# sed of Git Bash on Windows drops \r by itself.
[[ "$OSTYPE" == @(msys|cygwin) ]] || adds_and_removes "Windows line ends" 'export A=1\r\nexport B=2\r\n'

printf 'export A=1' > "$FILE"
add_both; clean_rc_file "$FILE" > /dev/null
assert_eq "no line break at the end: one is added" $'export A=1\nend' "$(content)"

printf 'export A=1\n# tmux-persistent-console\nexport PATH=x\nalias y=z\nexport B=2\n' > "$FILE"
add_both; clean_rc_file "$FILE" > /dev/null
assert_eq "lines from before the markers go away" $'export A=1\nexport B=2\nend' "$(content)"

rm -f "$FILE"
add_to_rc_file "$FILE" top "$PTTY_PATH_BLOCK"
assert_eq "a missing file is created" "$PTTY_PATH_BLOCK" "$(cat "$FILE")"
clean_rc_file "$FILE" made > /dev/null
assert_eq "and removed again" no "$([ -e "$FILE" ] && echo yes || echo no)"

# The file that `ptty set login on` changes.
login_file_of() { basename "$(HOME="$WORK/home" SHELL="$1" bash -c '. "$1"; login_file' - "$ROOT_DIR/src/lib/rc-files.sh")"; }
mkdir "$WORK/home"
assert_eq "bash without a start file: .profile" .profile "$(login_file_of /bin/bash)"
touch "$WORK/home/.profile" "$WORK/home/.bash_login"
assert_eq "bash reads the first that exists" .bash_login "$(login_file_of /usr/bin/bash)"
assert_eq "zsh" .zprofile "$(login_file_of /bin/zsh)"
rm -r "$WORK/home"

mkdir "$WORK/dotfiles"
printf 'export A=1\n' > "$WORK/dotfiles/bashrc"
if ln -s "$WORK/dotfiles/bashrc" "$FILE" 2>/dev/null && [ -L "$FILE" ]; then
    add_both
    assert_eq "a link: the target gets the lines" 1 "$(grep -cx '# >>> pTTY >>>' "$WORK/dotfiles/bashrc")"
    clean_rc_file "$FILE" > /dev/null
    assert_eq "a link: the target is clean again" "export A=1" "$(cat "$WORK/dotfiles/bashrc")"
    assert_eq "a link stays a link" yes "$([ -L "$FILE" ] && echo yes)"
fi
rm -f "$FILE"

# A full disk: the copy cannot be made, so the file must not be touched.
printf 'export A=1\n' > "$FILE"
cp() { return 1; }
assert_eq "a full disk: says which lines to add" 1 "$(add_to_rc_file "$FILE" top "$PTTY_PATH_BLOCK" | grep -c '^case ')"
assert_eq "a full disk: the file is intact" "export A=1" "$(cat "$FILE")"
unset -f cp
cat() { return 1; }
add_to_rc_file "$FILE" top "$PTTY_PATH_BLOCK" > /dev/null
unset -f cat
assert_eq "an unreadable file is intact" "export A=1" "$(cat "$FILE")"
printf 'export A=1\nexport B=2\n' > "$FILE.before-ptty"
assert_eq "a copy from an interrupted run: says so" 1 "$(add_to_rc_file "$FILE" top "$PTTY_PATH_BLOCK" | grep -c 'interrupted run')"
assert_eq "a copy from an interrupted run is kept" 2 "$(wc -l < "$FILE.before-ptty" | tr -d ' ')"
assert_eq "and the file is intact" "export A=1" "$(cat "$FILE")"
rm "$FILE.before-ptty"

add_both
grep -v '^# <<< pTTY <<<$' "$FILE" > "$FILE.new"; echo 'export MINE=1' >> "$FILE.new"; mv "$FILE.new" "$FILE"
before=$(content)
assert_eq "a lost end mark: says so" 1 "$(clean_rc_file "$FILE" | grep -c 'Could not change')"
assert_eq "a lost end mark: deletes nothing" "$before" "$(content)"
printf 'export A=1\n' > "$FILE"
if [ "$(id -u)" -ne 0 ]; then
    chmod a-w "$FILE"
    add_both > /dev/null
    assert_eq "a read-only file does not stop the installer" 0 $?
    assert_eq "a read-only file is intact" "export A=1" "$(cat "$FILE")"
fi

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed"
