# One Linux release to run the end-to-end tests on. Built by matrix.sh, which
# mounts the source tree at run time, so the image holds only the tools.
ARG BASE=debian:13
FROM ${BASE}

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        fzf less procps python3 tmux zsh \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash tester
USER tester
ENTRYPOINT ["/ptty/tests/e2e/run.sh"]
