# The server that test-ptty-ssh.sh connects to.
FROM ubuntu:24.04

# =============================================================================
# WARNING: this image bakes in fixed test passwords, PermitRootLogin yes, and
# passwordless sudo (NOPASSWD:ALL). That is acceptable ONLY for isolated
# local/CI testing, never elsewhere. Do not publish this image and never
# expose port 22.
# =============================================================================

# Set environment
ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=UTC

# Install dependencies. No curl, so ptty-doctor does not ask GitHub for a version.
RUN apt-get update && apt-get install -y \
    tmux \
    fzf \
    openssh-server \
    wget \
    git \
    vim \
    sudo \
    htop \
    tree \
    locales \
    && rm -rf /var/lib/apt/lists/*

# Generate locale
RUN locale-gen en_US.UTF-8
ENV LANG en_US.UTF-8
ENV LANGUAGE en_US:en
ENV LC_ALL en_US.UTF-8

# Configure SSH
RUN mkdir /var/run/sshd
RUN echo 'root:testpassword' | chpasswd
RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config
RUN sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config

# Create test users
RUN useradd -m -s /bin/bash testuser && \
    echo 'testuser:testpassword' | chpasswd && \
    usermod -aG sudo testuser && \
    echo 'testuser ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

RUN useradd -m -s /bin/bash devuser && \
    echo 'devuser:devpassword' | chpasswd && \
    usermod -aG sudo devuser && \
    echo 'devuser ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

# Copy and install pTTY through the local installer path.
COPY install.sh /tmp/ptty/install.sh
COPY src/ /tmp/ptty/src/
COPY scripts/ /tmp/ptty/scripts/
COPY tests/ /tmp/ptty/tests/

RUN su - testuser -c 'cd /tmp/ptty && CI=1 bash install.sh && CI=1 bash scripts/doctor.sh' && \
    su - devuser -c 'cd /tmp/ptty && CI=1 bash install.sh && CI=1 bash scripts/doctor.sh' && \
    ln -sf /home/testuser/bin/connect-console /usr/local/bin/connect-console && \
    ln -sf /home/testuser/bin/ptty-doctor /usr/local/bin/ptty-doctor

# Create test script
RUN cat > /usr/local/bin/test-console.sh << 'EOF'
#!/bin/bash
echo "=== pTTY Docker Test ==="
echo ""
echo "Available users:"
echo "  - testuser (password: testpassword)"
echo "  - devuser (password: devpassword)"
echo "  - root (password: testpassword)"
echo ""
echo "Testing tmux sessions..."
su - testuser -c "tmux ls"
echo ""
echo "Quick commands:"
echo "  su - testuser    # Switch to test user"
echo "  connect-console  # Interactive console menu"
echo "  tmux ls         # List all sessions"
echo ""
echo "=== Ready for testing! ==="
EOF

RUN chmod +x /usr/local/bin/test-console.sh

# Create MOTD
RUN cat > /etc/motd << 'EOF'
===============================================
🖥️  pTTY - DOCKER TEST SERVER
===============================================

This is a test environment for pTTY.

Quick Start:
  - tmux ls                  # List sessions
  - connect-console         # Interactive menu
  - tmux attach -t console-1 # Direct connection

Users available:
  - testuser / testpassword (has tmux-console)
  - devuser / devpassword   (has tmux-console)
  - root / testpassword     (admin access)

Test switching between users:
  - su - devuser
  - su - testuser

===============================================
EOF

# Create entrypoint script to initialize tmux sessions on startup
RUN cat > /docker-entrypoint.sh << 'EOF'
#!/bin/bash
set -e

echo "🚀 Initializing tmux sessions for users..."

# Create sessions for testuser
su - testuser -c '
  if ! tmux has-session -t console-1 2>/dev/null; then
    bash ~/.tmux-persistent-console/setup.sh
    echo "✅ Created sessions for testuser"
  fi
'

# Create sessions for devuser
su - devuser -c '
  if ! tmux has-session -t console-1 2>/dev/null; then
    bash ~/.tmux-persistent-console/setup.sh
    echo "✅ Created sessions for devuser"
  fi
'

echo "🎉 All tmux sessions ready!"

# Start SSH daemon
exec "$@"
EOF

RUN chmod +x /docker-entrypoint.sh

# SSH port
EXPOSE 22

# Use entrypoint to initialize sessions, then start sshd
ENTRYPOINT ["/docker-entrypoint.sh"]
CMD ["/usr/sbin/sshd", "-D"]
