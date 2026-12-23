# pTTY: one name per job. The logic lives in the scripts these recipes call.

# list recipes
default:
    @just --list

# all tests this machine can run
check: syntax refs test test-release e2e-if-possible

syntax:
    @for f in install.sh src/ptty $(git ls-files '*.sh'); do bash -n "$f" || exit 1; done
    @echo "syntax: OK"

# files named in tmux.conf exist and are installed; links in the docs work
refs:
    bash tools/check-tmux-references.sh
    bash tools/check-markdown-links.sh ./*.md docs/*.md docs/specs/*.md tools/demo/README.md tests/*.md tests/e2e/*.md

test:
    bash tests/unit/test-session-list.sh
    bash tests/unit/test-safe-exit.sh
    bash tests/unit/test-sha256-verify.sh
    bash tests/unit/test-ptty.sh
    bash tests/unit/test-rc-files.sh

# ptty over a real ssh connection to a fresh install; needs docker
test-ssh:
    bash tests/integration/test-ptty-ssh.sh

# the release scripts, in a temporary repository
test-release:
    bash tests/unit/test-release.sh

# end-to-end tests on this machine's tmux; needs Linux, tmux and fzf
e2e *args:
    tests/e2e/run.sh {{args}}

# end-to-end tests on every supported tmux version; needs docker
e2e-matrix *args:
    tests/e2e/matrix.sh {{args}}

[private]
e2e-if-possible:
    @if [ "$(uname)" = Linux ] && command -v tmux > /dev/null && command -v fzf > /dev/null; \
    then tests/e2e/run.sh; \
    else echo "e2e: NOT RUN, it needs Linux with tmux and fzf (or docker: just e2e-matrix)"; fi

# needs shellcheck
lint:
    shellcheck -S error install.sh src/ptty $(git ls-files '*.sh')

# install this checkout for the current user and reload a running server
deploy:
    ./install.sh

# serve the website and reload it on a change; needs `npm ci` in site/
site-dev:
    cd site && npm run dev

# build the website into site/dist
site-build:
    cd site && npm run build

# build and test the website, then run Lighthouse; needs Chrome
site-check: site-build
    cd site && npm test
    cd site && npm run lighthouse

# record the README animation and screenshots (Linux), see tools/demo/README.md
demo:
    tools/demo/record.sh
