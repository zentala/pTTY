# pTTY: one name per job. The logic lives in the scripts these recipes call.

# list recipes
default:
    @just --list

# syntax, references and unit tests; needs only bash
check: syntax refs test

syntax:
    @for f in install.sh $(git ls-files '*.sh'); do bash -n "$f" || exit 1; done
    @echo "syntax: OK"

# files named in tmux.conf exist and are installed; links in the docs work
refs:
    bash tools/check-tmux-references.sh
    bash tools/check-markdown-links.sh README.md CLAUDE.md tools/demo/README.md

test:
    bash tests/unit/test-session-list.sh
    bash tests/unit/test-sha256-verify.sh

# needs shellcheck
lint:
    shellcheck -S error install.sh $(git ls-files '*.sh')

# install this checkout for the current user and reload a running server
deploy:
    ./install.sh

# record the README animation and screenshots (Linux), see tools/demo/README.md
demo:
    tools/demo/record.sh
