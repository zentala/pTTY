# pTTY: one name per job. The logic lives in the scripts these recipes call.

# list recipes
default:
    @just --list

# syntax, references and tests; needs bash, and tmux for the integration tests
check: syntax refs test

syntax:
    @for f in install.sh src/ptty $(git ls-files '*.sh'); do bash -n "$f" || exit 1; done
    @echo "syntax: OK"

# files named in tmux.conf exist and are installed; links in the docs work
refs:
    bash tools/check-tmux-references.sh
    bash tools/check-markdown-links.sh README.md CLAUDE.md docs/agents.md docs/specs/CLI-ARCH.md

test:
    bash tests/unit/test-session-list.sh
    bash tests/unit/test-sha256-verify.sh
    bash tests/unit/test-ptty.sh
    bash tests/integration/test-ptty-tmux.sh

# ptty over a real ssh connection to a fresh install; needs docker
test-ssh:
    bash tests/integration/test-ptty-ssh.sh

# needs shellcheck
lint:
    shellcheck -S error install.sh src/ptty $(git ls-files '*.sh')

# install this checkout for the current user and reload a running server
deploy:
    ./install.sh
