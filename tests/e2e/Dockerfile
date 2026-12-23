# One Linux release to run the end-to-end tests on. Built by matrix.sh, which
# mounts the source tree at run time, so the image holds only the tools.
ARG BASE=debian:13
FROM ${BASE}

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates curl fzf less procps python3 tmux zsh \
    && rm -rf /var/lib/apt/lists/*

# gum is not packaged. Same version and checksum as install.sh, passed by matrix.sh.
ARG GUM_VERSION
ARG GUM_SHA256
RUN curl -fsSL -o /tmp/gum.tar.gz \
        "https://github.com/charmbracelet/gum/releases/download/v${GUM_VERSION}/gum_${GUM_VERSION}_Linux_x86_64.tar.gz" \
    && echo "${GUM_SHA256}  /tmp/gum.tar.gz" | sha256sum -c - \
    && mkdir /tmp/gum \
    && tar -xzf /tmp/gum.tar.gz -C /tmp/gum \
    && find /tmp/gum -name gum -type f -exec install -m 755 {} /usr/local/bin/gum \; \
    && gum --version \
    && rm -rf /tmp/gum /tmp/gum.tar.gz

RUN useradd -m -s /bin/bash tester
USER tester
ENTRYPOINT ["/ptty/tests/e2e/run.sh"]
