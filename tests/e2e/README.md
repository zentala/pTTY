# End-to-end tests

## TLDR

These tests press keys, click and read the screen, the way a user does. Run
`just e2e` on Linux with tmux and fzf, or `just e2e-matrix` with Docker for all
four supported tmux versions. They never touch your own tmux sessions.

```bash
just e2e                         # everything, about two minutes
just e2e 09                      # one scenario
just e2e reload                  # cases with "reload" in the name
just e2e --src ../old-checkout   # another version of pTTY
just e2e-matrix debian:12 -- 09  # one tmux version, one scenario
```

| Image | tmux | Skipped there, and why |
|---|---|---|
| `ubuntu:22.04` | 3.2a | clicks on tabs (tmux 3.4 is the first to report them), the manager starting on the current row (fzf 0.36 is the first that can), what tmux 3.3 and 3.5 added for programs |
| `debian:12` | 3.3a | clicks on tabs, keys in the long form (tmux 3.5) |
| `ubuntu:24.04` | 3.4 | keys in the long form |
| `debian:13` | 3.5a | nothing |

## How it works

Two tmux servers run on private sockets with a temporary HOME. The inner one is
pTTY. The outer one plays the terminal: its only pane runs `tmux attach` to the
inner server. Bytes sent to that pane are keys and clicks, and a capture of it is
the screen a user sees, with the status bar and popups.

- `scenarios/NN-name.sh`: line 2 is the title, every `test_*` function is a case.
- `lib/harness.sh`: the helpers. `start_ptty`, `key C-F11`, `click_text " F3 "`,
  `expect "what should happen" on_console 3`.
- `lib/release.sh`: a stand-in for GitHub. No test uses the network.
- `lib/run-case.sh`: gives each case its own process and servers.
- `lib/old-release.sh`: unpacks v0.2.1, which the upgrade case installs first. It
  needs that tag in your clone: `git fetch --tags`. Without git, name a directory
  that holds v0.2.1: `OLD=/tmp/v0.2.1 just e2e-matrix`.
- `run.sh` runs the cases in parallel, `matrix.sh` runs `run.sh` in containers.

`expect` waits until something is true, up to 10 seconds; do not add `sleep`. A
case that cannot run here calls `skip` with the reason. A bug that waits for a fix
elsewhere calls `known_bug`, which shows up as skipped.

## Do they catch bugs?

A regression test counts only when it failed on the broken version. This is the
result on v0.2.1 (tmux 3.5a, fzf 0.60), which had the bugs marked ★.

```bash
mkdir /tmp/v0.2.1 && git archive v0.2.1 | tar -xf - -C /tmp/v0.2.1
just e2e --src /tmp/v0.2.1
```

| # | Scenario | v0.2.1 | What fails there |
|---|---|---|---|
| 1 ★ | Status bar at every width | 3 of 5 fail | F1 is not on the bar at 80 columns |
| 2 | Console keys | 1 of 3 fails | Alt with a digit does not reach the program |
| 3 ★ | Ctrl+Shift+arrows | 5 of 5 fail | the keys do nothing; Ctrl+arrow does not reach the program |
| 4 ★ | Asleep consoles | 6 of 6 fail | no console is asleep, and key, click and manager start none |
| 5 ★ | Manager | 5 of 6 fail | Enter and F5 do not open the console |
| 6 | Live preview | 2 of 2 fail | new in this version |
| 7 ★ | Help | 7 of 7 fail | the first line is cut off, q and Esc do not close it |
| 8 ★ | Mouse | 6 of 7 fail | a click on a tab does nothing |
| 9 ★ | Reset | 4 of 5 fail | the terminal is disconnected; with the gum it installed, `y`, `n` and Esc do nothing |
| 10 ★ | `exit` leaves | 9 of 9 fail | it asks a question, or ends the shell; nothing says how to come back |
| 11 | Bell | 1 of 1 fails | new in this version |
| 12 ★ | Repair screen | 1 of 2 fails | `clear` is typed into the program |
| 13 ★ | Reload | 1 of 2 fails | every reload adds the same settings |
| 14 | Missing fzf | 1 of 1 fails | new in this version |
| 15 | Two terminals | 4 of 4 fail | new in this version |
| 16 | Lost connection | passes | |
| 17 ★ | Install | 9 of 11 fail | ten consoles start instead of four; installing over itself disconnects a terminal that shows the help; every file in `~/bin` becomes executable |
| 18 | Remote install | 5 of 7 fail | a failed download does not name its causes, and a refused one leaves an empty folder |
| 19 | Boot service | 4 of 5 fail | without lingering it uses the service, which ends the programs at logout; it stops where systemd does not answer; all ten start, and console 1 is skipped while console 10 runs |
| 20 ★ | Findings of the code review | 9 of 11 fail | console 1 is not created while console 10 runs, `exit` in a subshell asks; four stop because the old manager looks different |
| 21 | The `ptty` command | skipped | new in this version |
| 22 ★ | Reset of another console | 3 of 5 fail | no tab menu, and the manager cannot reset a chosen row; `ptty reset` is new and skipped |
| 23 ★ | Upgrade | 12 of 13 fail | every upgrade copies the config of pTTY once more and writes through a linked `~/.tmux.conf`; three look for the keys and files of this version |
| 24 ★ | `connect-console`, `console-help`, `ptty N` | 4 of 6 fail | a closed console 1 opens console 10; the help is an old one |
| 25 | `PTTY_AWAKE` | 5 of 5 fail | new in this version |
| 26 | Settings for AI programs | 4 of 10 fail | Shift+Enter arrives as Enter, a long output is cut. On tmux 3.2a Esc comes late and programs do not learn that you left |
| 27 | Demo recorder | skipped | not part of the product. The first recorder ended the default tmux server |
| 28 | `ptty-doctor` | 10 of 10 fail | new in this version |
| 29 ★ | Install over the first versions | 2 of 2 fail | the installer writes into the old folder, or stops |
| 30 ★ | Uninstall | 18 of 18 fail | the user's tmux config does not come back, files stay behind |
| 31 ★ | Uninstall, what it must not touch | 11 of 16 fail | nothing is said, nothing of the user is noted or comes back |
| 32 | Full disk, killed install | 3 of 3 fail | the uninstaller cannot give the home back, and nothing checks for a copy |
| 33 | Icons | 10 of 10 fail | every version of the bar needs a Nerd Font |
| 34 | `ptty` and `ptty set` | 3 of 3 fail | new in this version |
| 35 | `ptty update` and its notice | 8 of 8 fail | new in this version |

The wheel case, the cases of 18 and 22, those of 23 and 24 that are not about the
config or the help, and the clipboard, terminal and shell cases of 26 were also seen
failing on copies of this version with one line broken.
