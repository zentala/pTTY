# How pTTY works

## TLDR

pTTY is a tmux config and a few Bash scripts. Each console is a tmux session. There is
no daemon: tmux keeps the programs, and systemd starts empty consoles after a reboot.
What it does for the user is in the [specification](SPEC.md).

```
your terminal ── ssh ── tmux client ┐
                                    ├─ tmux server ── console-1 … console-10
ssh HOST ptty read 5 ── tmux command ┘
systemd user service ── setup.sh ── starts missing consoles after a reboot
```

## Files

Everything is installed in `~/.tmux-persistent-console`. The commands in `~/bin` are
two-line scripts that start a file there.

| File | Job |
|---|---|
| `src/tmux.conf` | keys, mouse, terminal settings; becomes `~/.tmux.conf` |
| `src/status-format-v4.tmux` | the status bar |
| `src/popup.sh` | opens the manager, the help or the reset question in a popup |
| `src/mission-control.sh` | the manager |
| `src/help-reference.sh` | the help, and the version number |
| `src/restart-confirm.sh`, `src/restart-session.sh` | ask, then reset a console |
| `src/safe-exit.sh` | loaded by `.bashrc` and `.zshrc`, and by the login file of an account whose bash does not read `.bashrc`; `exit` leaves instead of ending the shell, `Ctrl+D` is ignored |
| `src/leave.sh` | the note on your own terminal after you left |
| `src/login.sh` | read by a login shell after `ptty set login on`; opens the last console |
| `src/lib/config.sh` | reads and writes `~/.config/ptty/config` |
| `src/setup.sh` | starts the consoles that should be awake |
| `src/connect.sh` | `connect-console`, a menu for a plain shell |
| `src/ptty`, `src/lib/ptty-*.sh` | the `ptty` command |
| `src/lib/ptty-update.sh` | `ptty update`, and the check for a new version in the help and `ptty doctor` |
| `src/lib/session-list.sh` | what each console is doing, for the manager and `ptty` |
| `src/tmux-console.service` | the systemd user service |
| `src/uninstall.sh`, `src/lib/{changed-files,tmux-conf,commands,rc-files}.sh` | what install and uninstall share: copies of what the user changed, the user's config, `~/bin`, shell start files |
| `scripts/doctor.sh` | `ptty doctor`, and `ptty-doctor` for when `ptty` does not start |

## Decisions that are easy to break

**The status bar runs no script.** It is one tmux format. A script in the bar would
run every two seconds for every client, and the bar would flicker.

**The settings reach the bar as an option.** `tmux.conf` reads the config once and sets
`@ptty_icons`; `ptty set icons` sets it on the running server.

**`login.sh` never uses `exec`.** It runs `ptty` and ends the shell only when `leave.sh` says
with exit code 10 that the person has left. Everything else ends in this shell, or a broken
tmux would lock people out of their server. A new way to fail gets a case in
`tests/integration/broken-login.sh`.

**A key creates or attaches.** Every console key is `new-session -A`. So a key works
for an asleep console too, and nothing has to know which consoles exist.

**Names are matched exactly.** tmux takes `console-1` for `console-10` when
`console-1` is missing. Use `-t "=console-1"`.

**Popups name their client.** tmux otherwise picks the client that was active last,
which can be another terminal.

**A reset respawns the shell in its window.** Closing the session would disconnect
everyone who looks at it.

**Text from programs is not trusted.** A program chooses its title, and a folder can
have any name. `list_raw` in `session-list.sh` keeps them from forging a row, and no
script passes them to a shell.

**The service cannot be stopped by hand.** `systemctl --user restart` would end every
program in the consoles, so the unit refuses it. `setup-console-sessions` starts what
is missing.

## Install, upgrade, uninstall

`install.sh` comes from the `main` branch and downloads the files of one release tag.
It checks the hash of `SHA256SUMS` first and then each file against it. All files are
complete and checked before the first installed file changes.

`ptty update` downloads `install.sh` as a whole, reads the version in it and runs it with
`--update` when it is newer. The help keeps the last answer in
`~/.local/state/ptty/.newest`; the date of that file is the date of the check.

`install.sh` keeps notes in the install folder for the uninstaller and `ptty doctor`:

| Note | Holds |
|---|---|
| `.files` | the installed files with their hashes, and the service file with its full path |
| `.made` | the folders and shell start files it had to make |
| `.own-conf` | the name of the user's tmux config that it set aside; empty when there was none |
| `.linger` | it switched lingering on |
| `.no-systemd` | runs without the service: you chose it, or lingering could not be switched on |
| `.unfinished` | the installer has not reached its end; `ptty update` then runs it again |

`FILES` in `install.sh` lists what is installed and `RETIRED` what older versions left
behind; an upgrade deletes those. A new file goes into `FILES` and into
`tools/gen-sha256sums.sh`.

A file whose hash is not in `.files` was changed by the user and is copied before it is
replaced or deleted. 0.2.1 kept no such list, so `install.sh` holds its hashes. Files are
written with `put_file`: a temporary file next to the target, then a rename. Only the
shell start files are written in place, with a copy beside them until that is done.

`ptty uninstall --yes` starts `uninstall.sh` before it loads a library. The uninstaller deletes
`ptty`, itself and its libraries last, so it can go on after a stop
halfway. `~/bin/uninstall-console` goes last of all and works after every stop.

How a release is made:
[CONTRIBUTING.md](../CONTRIBUTING.md#dev-and-main).

## Tests

[tests/README.md](../tests/README.md) lists the kinds of tests. The
[end-to-end tests](../tests/e2e/README.md) press keys and read the screen on every
supported tmux version.
