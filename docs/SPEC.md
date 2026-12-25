# What pTTY does

## TLDR

pTTY gives a server ten fixed consoles, one key each. Programs in them keep running
when your connection ends. This page says how each part behaves and what is out of
scope. How it is built: [architecture](ARCHITECTURE.md).

## The promise

A program in a console survives everything that happens on your side: a lost ssh
connection, a new network, a laptop that sleeps or restarts, a closed window, an
`exit` typed by habit. It does not survive a restart of the server. Then empty
consoles start again, and the programs, their output and an AI conversation held in
memory are gone.

Installing, upgrading and the systemd service never close or restart a console that
runs. Only you do: with a reset, with `\exit`, or by uninstalling.

## Consoles

There are always ten: `console-1` to `console-10`. Four start by themselves, or as
many as `ptty set awake` says (1 to 10). The others are
asleep, which means only that they have not been started yet.

| State | Means | Tab |
|---|---|---|
| here | the console you look at | cyan block |
| needs you | its program rang the bell and you have not looked yet | amber block |
| running | something other than a shell runs | green text |
| idle | a shell waits for a command | grey text |
| asleep | not started | dark text |

While the manager or the help is open, its own tab is the cyan block and the console
under it has cyan text. Each terminal shows only its own popups.

An asleep console starts when you press its key, click its tab, pick it in the
manager or send text to it with `ptty send`. A console you closed is asleep again.

## Keys

The [README](../README.md#usage) lists the keys. Rules behind them:

- `Ctrl+F1` to `Ctrl+F10` are consoles. `Ctrl+F11` and `Ctrl+F12` are tools, never
  consoles.
- Every F-key has a second way in, for terminals that keep the F-keys: `Ctrl+B` with
  a digit for the consoles, `Ctrl+B H` for the help, a click for all of them.
- `Ctrl+Shift+←` and `Ctrl+Shift+→` follow the order of the tabs and skip asleep consoles.
- pTTY takes no key without a modifier, and leaves `Ctrl+R`, `Ctrl+H`, `Ctrl+←` and `Ctrl+→`
  to the program.

## Status bar

- All ten tabs are visible from 40 columns up. Below 70 columns they are digits only.
  From 160 columns up, or 205 with icons, they also name the running program.
- A tab never moves: each console has its place, asleep or not.
- A click opens a tab. A right-click opens its menu: open, reset, all consoles.
- The right side shows user and host from 110 columns up, or 120 with icons, then Menu and
  Help. A user and host that do not fit are cut. Menu and Help are whole, only at 70
  to 72 columns Menu loses its first characters.
- With `icons on` the logo, Menu and Help are icons, and from 93 columns up every tab has
  one, asleep or not. That is the width where all of them fit. Icons go before program
  names: at 205 columns both fit, with ten busy tabs and a user and host of 20 characters.
  With `icons off`, and always below 70 columns, no character on the bar, in the manager or
  in the help needs a special font: a phone has none, and the setting is one for the server.

## Manager (`Ctrl+F11`)

- One row per console: key, state or program, time since its last output, and the
  title the program has set, or else the folder. Your other tmux sessions follow
  below.
- A live preview of the selected console, on terminals of 90 columns or more.
- Type to search. `Enter` opens, `F1` to `F10` jump, `Ctrl+R` resets the selected
  console, `Ctrl+D` detaches, `Esc` closes.
- It needs fzf. Without it the manager says how to install it.

## Help (`Ctrl+F12`)

One page. Any key closes it. When the screen is too small for it, the arrows, Page Up,
Page Down and the wheel scroll, and any other key closes it. `console-help` shows the same page in any shell.

## Reset

A reset stops the program in one console, clears its history and starts a new shell.
You stay connected, and no other console changes. It asks first: `y` resets; `Enter`,
`Esc` and `n` keep the console.

## Connecting

`ptty` without arguments opens the console that was on a screen last, or console 1. In a
console it prints its help. `ptty 3` opens console 3.

With `ptty set login on`, a login over ssh does the same, in bash and zsh. Leaving the
console with `exit` or `Ctrl+B D` ends the connection. These get no console:

- a command (`ssh HOST CMD`, also with `-t`), scp, sftp, rsync, git
- a terminal that ssh did not open: VS Code, screen, tmux, mosh, a login at the machine
- a terminal of the type `dumb`, which is a program such as Emacs

In every other case the user gets a normal shell: a file of pTTY is missing or damaged, tmux is missing, fails or does not answer for 5 seconds, or the console
closes. A line says that no console is open, unless the damaged file is one that the line
itself needs. `ssh -t HOST bash`, `ssh HOST COMMAND` and `ssh HOST ptty set login off` work in all
of them. The exceptions are in [if pTTY breaks](remote-access.md#if-ptty-breaks).

## Settings

`ptty set` shows them, `ptty set NAME VALUE` changes one at once. They are lines in
`~/.config/ptty/config`, which is read as text and never run.

| Setting | Line | Without it |
|---|---|---|
| `login` | `PTTY_LOGIN=on` | off |
| `icons` | `PTTY_ICONS=on` | off |
| `awake` | `PTTY_AWAKE=6` | 4 |
| `updates` | `PTTY_UPDATES=off` | on |

`ptty set login on` also adds three lines to the start file of the login shell. A line
written by hand counts for login after the next install or update.

## Updates

- `ptty update` installs the published version when it is newer, and prints the old and the
  new one. No program ends. When yours is current or newer it changes nothing.
- `ptty update --check` prints one line. It ends with 0 when it has an answer, whether or
  not there is a new version, and with 1 when it has none. It takes 5 seconds at most.
- Opening the help starts the same check in the background when the last one is more than
  a day old. The help does not wait for it. When the last answer was a newer version, the
  last line of the help says `New version: ptty update`.
- `ptty doctor` checks too. No answer is a hint, not a problem.
- The check reads `install.sh` from the `main` branch on GitHub and sends nothing about the
  user. With `updates off` only `ptty update` and `ptty update --check` ask.

## Leaving

`exit`, `Ctrl+B D` and `Ctrl+D` in the manager leave at once and ask nothing. The console
keeps running, and a note on your own terminal says how to come back:
[leaving a console](specs/SAFE-EXIT-SPEC.md).

## From a script or another machine

`ptty` lists, reads, types into and waits for consoles:
[pTTY for agents and scripts](AGENTS.md).

## Install and uninstall

- Your own `~/.tmux.conf` is set aside and comes back when you uninstall. When you had
  several, the one that pTTY replaced last comes back and the others stay as backups.
  A command of yours in `~/bin` that has the name of one of ours comes back too.
- Files of pTTY that you changed are copied to `<file>.changed-<date>` before an
  upgrade replaces or uninstall deletes them. When no copy can be made, uninstall
  removes nothing.
- Setup switches on lingering, with sudo if it must. Without it systemd would end every
  program in the consoles when you log out, so then, or where systemd does not answer,
  pTTY runs without the service and a console starts when you open it. Uninstall switches
  lingering off again unless something else needs it.
- `--update` keeps an install without the service as it is. A plain install tries to set
  the service up.
- fzf is optional. When it cannot be installed, everything but the manager works.
- A tmux that runs already with sessions of yours is not changed. The installer prints the
  command that switches it over.
- `ptty uninstall --yes` ends the consoles, removes what the installer made and lists what
  it kept. Without `--yes` it removes nothing and says what it would do. It does not remove
  tmux, fzf or your settings in `~/.config/ptty/config`. When it was stopped, finish with
  `~/bin/uninstall-console`.
- A new install shows an icon and asks whether you see it. When nobody can answer, icons
  stay off. An upgrade from a version that always had icons keeps them. `--icons on|off`
  decides without a question.
- `ptty doctor` checks the install and prints a command for each problem. `ptty-doctor` is
  the same, for when `ptty` itself does not start.

## Out of scope

- More than ten consoles, split panes managed by pTTY, or layouts. tmux has them.
- Bringing programs back after a restart of the server.
- A plugin for each AI program. The terminal bell is the one signal.
- A daemon of its own, a web page, or anything to install on your laptop.

## Names

Write `pTTY` in text and `ptty` in commands and files. A numbered terminal is a
"console", and one without a session is "asleep".
