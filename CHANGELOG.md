# Changelog

All notable changes to **pTTY** are documented in this file.
Format loosely follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versioning is [SemVer](https://semver.org/).

## [0.3.1] — 2026-12-25

### Fixed
- Help (F12) on a screen too small for it, such as a phone: Esc and a tap close it, and a
  finger or the wheel scrolls it. It does not need `less` any more.
- `console-help`: Ctrl+C gives the cursor and the mouse back to the shell.
- `ptty wait --for text` reads a console again only after it has printed something. Before,
  one with a long history kept a processor busy while nothing happened.

## [0.3.0] — 2026-12-24

### Added
- `ptty set login on`: `ssh HOST` opens the console you used last. Commands, scp, rsync,
  git and VS Code work as before. When pTTY or tmux breaks you get a normal shell, and
  `ssh -t HOST bash` always works: [if pTTY breaks](docs/remote-access.md#if-ptty-breaks).
- `ptty set icons on|off`: with `off` the status bar has no character that needs a Nerd
  Font. A new install asks; `--icons on|off` answers for scripts. An upgrade keeps the icons.
- `ptty set awake N`: how many consoles start by themselves, 1 to 10. `ptty set` shows all
  settings. They are kept in `~/.config/ptty/config`.
- `ptty update` installs a new version, and `ptty update --check` says whether there is one.
  The help (F12) and `ptty doctor` say it too. The help asks GitHub once a day at most, in
  the background, and sends nothing about you; `ptty set updates off` stops that.
- `ptty` without arguments opens the console you used last, and `ptty 3` opens console 3.
- [Instructions for an agent](docs/install-for-agents.md) that installs pTTY for you.
- Settings for AI programs: Shift+Enter is a key of its own (tmux 3.5 or newer),
  Esc arrives at once, programs learn when you leave their console, and each
  console keeps 50000 lines instead of 10000.
- The `ptty` command: `list`, `read`, `send`, `wait`, `open` and `reset` a
  console from a shell, a script or another machine over plain ssh, without
  staying attached. `ptty read 5 --new` prints only what is new since your last
  read. See [docs/AGENTS.md](docs/AGENTS.md).
- The installer puts `~/bin` on `PATH` for shells that are not interactive too
  (top of `~/.bashrc`, `~/.zshenv`), so `ssh host ptty list` finds the command.
- Mouse support on the status bar: click a tab to open that console, click
  F11 or F12 to open them, right-click a tab for its menu (tmux 3.4 or newer).
- Tabs show state: here, running, needs you (the program rang the bell), idle,
  asleep. Wide screens add the program name. While the manager or the help is open,
  F11 or F12 is the lit tab.
- The manager (F11) shows what runs in each console, for how long, and the task
  an AI CLI puts in its title. The preview is live. F1-F10 (without Ctrl) jump from inside it.
- A closed console starts again when you press its key, click its tab or pick it
  in the manager. Before, the key did nothing.

- `ptty doctor` checks every installed file, the commands, your tmux config, the
  service, the consoles that run, the keys the running tmux knows, the versions of
  tmux and fzf, and whether your AI programs ring the bell. It prints a command that
  fixes each problem. `ptty doctor --markdown` is for an issue on GitHub.
  `ptty-doctor` still works, also when `ptty` itself does not start.
- `console-help` shows the help of `Ctrl+F12` in any shell.

### Changed
- `ptty uninstall --yes` removes pTTY; without `--yes` it only says what it would do.
  `uninstall-console` still works and does the same.
- Uninstalling gives your home directory back as it was: your own tmux config
  returns, and the files, folders and commands of pTTY are gone. It lists what it
  kept: your `~/.config/ptty/config`, tmux, fzf, and files it does not know. You can
  run it again when it was interrupted. It says how many consoles it closed, and when
  consoles may still run on another tmux server. With an argument, such as `--help`, it
  removes nothing.
- Files of pTTY that you changed are no longer lost on an upgrade or uninstall: a copy
  is kept as `<file>.changed-<date>`, and you are told its name. After a version older
  than 0.2.1 you get such copies of files you did not change too.
- `install.sh --update` leaves the service off when you installed with `--no-systemd`.
- An upgrade makes no more backups of the config that pTTY itself wrote. Backups of
  0.2.1 that hold nothing of yours are deleted when you uninstall.
- pTTY does not need gum any more. If nothing else on your server uses it, you can
  remove it.
- `ptty-doctor` ends with 0 when it has only hints. Before, it ended with 2.
- A new server starts consoles 1 to 4. Consoles 5 to 10 are asleep, with a dark
  tab, and start when you press their key, click their tab, pick them in the
  manager or send to them. `ptty set awake 10` starts all ten as before.
- Ctrl+Shift+Left and Ctrl+Shift+Right switch consoles and skip those that are asleep.
  Ctrl+Left and Ctrl+Right go to the program again: a shell jumps over a word.
- The icons on the tabs show from 93 columns up, where all of them fit. With icons on, the
  program names follow from 205 columns up.
- `systemctl --user restart tmux-console` and `stop` are refused. Both used to end
  every program in the consoles.
- Help (F12) is one page in a popup. Any key closes it; on a small screen the
  arrows scroll it and q closes it.
- "Restart" is now "Reset": it stops the program in one console, opens a clean
  shell there and keeps you connected. "Keep it" is the default answer.
- Small screens: the bar keeps all ten tabs from 40 columns up, and the manager
  drops the preview below 90 columns.
- `exit` asks nothing. It leaves the console, which keeps running, and a note on your own
  terminal says how to come back. The same note follows `Ctrl+B D`. To reset a console:
  `Ctrl+B R`, the manager or `ptty reset N`.
- `exit` in a shell started inside a console (`bash`, `nix-shell`), in a split pane and
  in tmux sessions of your own is the normal one.

- `Ctrl+B` then `r` resets a console as `Ctrl+B` `R` does. Before, it worked only with Shift.
- Alt+1 to Alt+6 go to the program. pTTY used them for tmux windows, which it hides.
- fzf is optional: when it cannot be installed, only the manager is missing.
- The installer ends with the one line you type on your computer. What you need only later
  stands under it.
- Installing on a server where tmux runs with sessions of your own leaves that tmux as it
  is and prints the command that switches it over.

### Upgrading
- Consoles that run are kept, all ten of them. After the next server restart only
  1 to 4 start.
- Consoles that already run keep the old limits of the service, so `sudo` works in them only
  after the next restart of the server or of tmux.
- Disconnect and connect once, so that tmux asks your terminal for the new keys.
  Consoles that already run keep their old limit of 10000 lines.
- Shells that are already open keep the old `exit`. Run `exec bash` or `exec zsh`
  in them once. The old one can disconnect you, and when console 1 is closed it
  can stop console 10.

### Fixed
- `sudo` did not work in a console: "The no new privileges flag is set". The service no
  longer sets it.
- Your programs ended when you logged out, if the installer could not switch on lingering
  (a user without sudo). pTTY now runs without its systemd service there.
- The one-line install stopped, or went on from the middle of the script, when it had to
  install a package: on Arch, on RHEL and its relatives without EPEL, with old package
  lists, and for a user without sudo. It works for root without sudo too.
- The install stopped half way where systemd is there but does not answer, as in many
  containers and after `su`.
- `exit` ended the console in zsh when there was no `~/.zshrc`, and in bash when the
  account had no `~/.profile` or `~/.bash_profile`, or one that does not read `~/.bashrc`.
- On a server without a UTF-8 locale a row of the help was broken.
- `ptty f5` and `ptty console-5` were refused, though the help named them.
- `y`, `n` and Esc did nothing in the reset question on machines where the installer
  had put gum.
- An install over one of the first versions, which ran from `~/.vps/sessions`, left
  dead links and a service that started nothing. The installer repairs both.
- The installer made every file in `~/bin` executable, wrote through a `~/.tmux.conf`
  that is a link, and overwrote programs of yours named like a pTTY command. Such a
  program now steps aside and comes back when you uninstall.
- A download that failed half way left a mix of old and new files.
- A closed console 1 made setup, update and `connect-console` use console 10.
- At 80 columns F1-F5 fell off the status bar.
- Resetting a console closed the SSH connection.
- Three Ctrl+D presses closed a console without asking.
- The key for the next console went from console 1 to 10. It now follows the tab order.
- Ctrl+Alt+R typed `clear && reset` into the running program.
- The help screen had its top cut off and could not be closed with q or Esc.
- Starting the consoles again skipped console 1 while console 10 was running.
- Every reload of the config added the same terminal settings once more.
- When the installer cannot download its file list, it names the two causes: no
  network, or a new release that may be on its way.

- An upgrade ended the whole old help session, with every program you had started in
  it. Only the help itself is closed now.
- A full disk or a killed install left empty or half files.
- A read-only `~/.tmux.conf` of pTTY stopped an upgrade half way.
- `ptty-doctor` called a tmux built from source too old.

### Development
- End-to-end tests drive a real tmux with keys and mouse, on tmux 3.2a to 3.5a.
- Work happens on `dev`. A merge to `main` runs all tests and publishes the
  release. See [CONTRIBUTING.md](CONTRIBUTING.md#dev-and-main).

## [0.2.1] — 2026-08-17

### Fixed
- The public install one-liner failed with a 404 for every new user: the
  `v0.2.0` tag was cut before `SHA256SUMS` existed, while `install.sh` on
  main pointed at it. This release ships a tag that contains the manifest.
- Installer run from a git clone used as the install directory
  (`~/.tmux-persistent-console`) now refreshes the flat runtime files from
  `src/` — previously `git pull` silently left the runtime on the old
  version.
- Mission Control (F11) lists sessions in natural order (`console-10`
  after `console-9`, not between `console-1` and `console-2`).
- Rebranded remaining "PERSISTENT CONSOLE" strings in F11/F12/connect
  to pTTY.

### Added
- `scripts/release.sh` — one-command release: bumps every embedded version,
  regenerates `SHA256SUMS` and its pinned hash, stamps the changelog,
  commits, tags, pushes, and verifies the tag serves the manifest. Manual
  edits of `PTTY_VERSION` / `MANIFEST_SHA256` / tags are no longer part of
  the release flow.
- CI guards: main fails if the tag the installer points at does not serve
  `SHA256SUMS` (`pr-validation.yml`); pushed `v*` tags are validated for
  manifest presence and version consistency (`tag-validation.yml`).
- `install.sh --update` — refresh an existing install: skips dependency
  installs, replaces installed files, retires files dropped from the
  release (moved to a `.trash-*` dir, never deleted), reloads the live
  tmux config without touching running sessions.
- Installer explains a manifest 404 (bad ref) and prints the
  `PTTY_REF=main` dev-install workaround instead of a bare curl error.
- Installer reloads the running tmux server's config after every
  install/update, so new key bindings and status bar apply immediately.

## [0.2.0] — 2026-08-15

### Added
- 10 always-created console sessions (`console-1`..`console-10`), replacing
  the old 5-active + 5-on-demand model.
- `Ctrl+F11` Manager Menu (`src/mission-control.sh`) and `Ctrl+F12` Help
  Reference (`src/help-reference.sh`), both opened via `display-popup`.
- Safe-exit protection against accidental `exit` in the wrong tmux session.
- systemd user service + `loginctl` lingering so empty sessions are
  recreated after a server reboot.
- `install.sh --no-systemd` groundwork for installs without a service
  manager.
- `scripts/doctor.sh` diagnostic checks.
- CI hardening: blocking shellcheck, `tmux.conf` parse check, markdown
  link check, Docker-based assertions that all 10 sessions come up.

### Changed
- Renamed the project from tmux-persistent-console to pTTY.
- `src/uninstall.sh` (the shipped `uninstall-console` command) now also
  disables and removes the systemd service and drops `loginctl` lingering
  when no other user units need it — previously only the unused root-level
  `uninstall.sh` did this, so a real uninstall left sessions to be
  recreated on the next boot.

### Removed
- Stale root-level duplicates of `setup.sh`, `uninstall.sh`, and
  `tmux-console.service` that were never used by `install.sh`.
- Dead code: `src/status-bar-legacy.sh`, `src/status-format-v3.tmux`,
  `src/help-console.sh` (superseded by `status-format-v4.tmux` and
  `src/console-help.sh`).

## [0.1.3] — 2026-05-23

### Added
- `install.sh --version` and `--help` flags.
- `install.sh --dry-run` shows the install plan without changing anything.
- `install.sh` warns if a legacy `~/.vps/sessions` layout is still around.
- `scripts/doctor.sh` — one-shot diagnostic that checks service state,
  lingering, session presence, tmux.conf path resolution, and binary deps.
- `.github/workflows/shellcheck.yml` — lint all `*.sh` on every PR.
- `CHANGELOG.md` (this file).

### Fixed
- `install.sh` now installs the systemd user service, enables
  `loginctl --user` lingering, and verifies the service is actually
  active before reporting success. Previously the installer exited
  green even when `enable --now` had failed.
- `install.sh` skips the `cp -r src/* "$INSTALL_DIR"` step when run
  from inside `$INSTALL_DIR` itself, removing the duplicated /
  out-of-sync files at the repo root.
- `install.sh` "Remote installation" branch had a literal `YOUR_USERNAME`
  in the curl URLs — replaced with `zentala`. `curl -f` added so
  download failures abort instead of writing a 404 page to disk.
- `tmux.conf`, `src/*.sh`, and the systemd service no longer reference
  the stale `~/.vps/sessions/src/...` paths. Status bar and
  F11/F12/Ctrl+H/Ctrl+R bindings now work after a clean install.
- `src/setup.sh` creates `console-1..5` (matches README + tmux.conf
  F1-F5 / F6-F10 active/on-demand split). Was drifting toward 7.
- `uninstall.sh` now disables and removes the systemd service,
  drops `loginctl` lingering when no other user units need it, and
  uses the correct GitHub URL in its reinstall hint.

### Documentation
- README no longer warns "v0.1 install is broken" — the one-liner is
  the documented happy path again.
- Added a "Survives reboot, not state" section (explicit non-goal).
- Removed the v0.2 backport notes that the v0.1.3 fixes obsoleted.

## [0.1.0] — earlier

- Initial public release; manual install procedure documented.
