# CLAUDE.md - AI Assistant Guidelines

This file gives Claude Code and other AI agents the current operating context
for this repository.

## Current Release State

- Product: pTTY, an opinionated tmux preset for persistent AI coding terminals.
- Prepare a release only when the maintainer asks for one.

## Product Contract

pTTY protects long-running terminal processes from client-side disruption:

- SSH disconnects
- WiFi/VPN/network changes
- laptop sleep
- client reboot
- accidental `exit` in the wrong tmux session

pTTY does not preserve in-memory AI context across a server reboot. The systemd
user service can recreate empty sessions after boot, but the old tmux server,
scrollback, running processes, and AI conversation state are gone.

## F-Key Model

- `Ctrl+F1`-`Ctrl+F10`: switch to `console-1` through `console-10`.
- `Ctrl+Shift+Left`/`Right`: previous, next console that is awake. `Ctrl+Left`/`Right`
  belong to the program.
- `Ctrl+F11`: open the Manager Menu from `src/mission-control.sh`.
- `Ctrl+F12`: open the Help Reference from `src/help-reference.sh`.
- Never describe `Ctrl+F1`-`Ctrl+F12` as console switching. F11 and F12 are tools.
- There are always 10 consoles. Setup starts 1-4, or as many as `ptty set awake`
  says. A console that does not exist is asleep: its tab
  is dark, and its key, a click, the manager or `ptty send` starts it. "Asleep"
  means only "no session yet"; do not add a separate suspended state.
- Setup, upgrades and the service never close or restart a running console.

## Settings and login

- `ptty set` changes `~/.config/ptty/config`: `login`, `icons`, `awake`,
  `updates`. Only `src/lib/config.sh` reads or writes that file.
- `ptty set login on` runs `src/login.sh` in login shells over ssh. It must never lock
  anyone out: on any failure the user gets a normal shell. `just test-ssh` proves it.
- The status bar must work without a Nerd Font: a new icon gets a plain twin.

## Source of Truth

- What it does, scope and names: [docs/SPEC.md](docs/SPEC.md)
- How it works: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- The `ptty` command: [docs/agents.md](docs/agents.md)
- What the user reads first: [README.md](README.md)

A change of behavior changes these files in the same commit. When they disagree with
the code, find out which one is wrong before you change either.

## Installer Facts

- Public install URL:
  `https://raw.githubusercontent.com/zentala/pTTY/main/install.sh`
- Default install directory remains `~/.tmux-persistent-console` for this
  release. Do not rename it to `~/.ptty` unless the rename task is explicitly in
  scope.
- `src/tmux.conf` references installed files under `~/.tmux-persistent-console`.
  A new file goes into `FILES` in `install.sh` and into `tools/gen-sha256sums.sh`.
  A file that is no longer installed moves to `RETIRED`, so that upgrades delete it.
- The uninstaller deletes only what the installer has noted or can recognise as its
  own. Everything else in the home directory belongs to the user.

## Branches and Releases

Work on `dev`. A merge to `main` publishes. The full flow is in
[CONTRIBUTING.md](CONTRIBUTING.md#dev-and-main).

- **`scripts/release.sh <version>` on `dev` is the only way to prepare a
  release.** Never edit `PTTY_VERSION`, `MANIFEST_SHA256`, `SHA256SUMS`, the
  `VERSION` constant in `src/help-reference.sh`, or tags by hand. A hand-made tag without `SHA256SUMS` broke every new install of
  v0.2.0.
- The script makes one commit. It pushes and tags nothing. The `Release` workflow
  tags and publishes after the merge to `main` (`scripts/publish-release.sh`).
- Write changes under `## [Unreleased]` in `CHANGELOG.md` as you go. The script
  turns that section into the release notes.
- GitHub runs no tests on `dev`: run `just check` yourself. On a pull request to
  `main` the `gate` job needs every test, and refuses changed installed files
  without a new version (`scripts/check-release.sh`).
- `tools/gen-sha256sums.sh --check` is red on `dev` between releases. That is
  expected; do not regenerate the hashes.

Why: the public one-liner serves `install.sh` from **main**, but the script
downloads the other files from tag `v$PTTY_VERSION`. So the version on main is a
promise that the tag exists and holds those files.

## Development Rules

- Read existing scripts before editing; keep shell changes small and portable.
- Prefer tmux native formats in status bar code. Do not add periodic external
  scripts to the status bar.
- Keep user-facing docs honest about server reboot behavior.
- Keep repo docs in English.
- Use Conventional Commits if committing.

## Local Validation

Run before marking work complete:

```bash
just check          # everything this machine can run
just e2e reset      # only the end-to-end cases with "reset" in the name
just e2e-matrix     # tmux 3.2a, 3.3a, 3.4 and 3.5a; needs docker
just test-ssh       # ptty and login over a real sshd; needs docker
```

The end-to-end tests need Linux; `just check` says when it left them out. They
use a private tmux socket and HOME and never touch running sessions. Add a case
for every bug a user can see: [tests/e2e/README.md](tests/e2e/README.md).
