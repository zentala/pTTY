# pTTY: persistent SSH terminals that stay when the connection drops

Linux gives you `Ctrl+Alt+F1`, `F2`, `F3`: one key, one console. pTTY gives you the same over ssh. Press `Ctrl+F1` to `Ctrl+F10` to switch. Close the laptop, lose WiFi, change networks: the programs keep running on the server, and you come back to the same screen.

It is tmux, set up for you, in plain Bash. You install it on the server; your laptop needs only ssh. A build, Claude Code or Codex keeps working while you are away. See it at [ptty.labs.zentala.agency](https://ptty.labs.zentala.agency).

<!-- NOTE(intent): recorded from the real program by tools/demo; re-record with `just demo` after a visible change -->
![pTTY in five steps. Connect with ssh: console 1 opens. Switch: Ctrl+F2 opens console 2, amber because it waits for you. See all: Ctrl+F11 lists the ten consoles. Lose Wi-Fi: the connection is gone. Come back: the agent in console 1 kept working.](docs/images/demo.webp)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Built on tmux](https://img.shields.io/badge/Built%20on-tmux-green.svg)](https://github.com/tmux/tmux)

## Quick Start

### Installation

On the server:

```bash
curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash
```

Already using tmux on this server? Your `~/.tmux.conf` is set aside, and `ptty uninstall --yes` puts it back. pTTY needs its own status bar and takes `Ctrl+B` `0` to `9` for the consoles. A tmux that already runs with sessions of yours stays as it is until you switch it over; the installer prints the command.

To read the script first, clone the repo and run `bash install.sh --dry-run`, then `bash install.sh`. The installer adds tmux and fzf when they are missing, and switches on lingering (`loginctl enable-linger`), so that systemd leaves your programs alone when you log out; both may use sudo. Without sudo pTTY works too, if tmux is there: then no console starts by itself after a reboot. `ptty doctor` checks the result and prints a fix for each problem. `ptty uninstall --yes` removes pTTY, but not tmux and fzf, and puts your own tmux config back. In an older pTTY that command is `uninstall-console`.

Or let an agent do it. Paste this into it:

```text
Install pTTY on this server: read https://raw.githubusercontent.com/zentala/pTTY/main/docs/install-for-agents.md
```

### Connect

From your computer:

```bash
ssh -t you@your-server.example.com ptty
```

This opens the console you used last. Leave with `exit`, or `Ctrl+B` then `D` in a running program. When the connection drops, run the same command again.

**Make a plain `ssh` enough.** Run this once on the server, in a new shell:

```bash
ptty set login on
```

Now `ssh you@your-server.example.com` opens a console, from any laptop or phone. `ssh HOST COMMAND`, scp, rsync, git and VS Code work as before. If pTTY or tmux fails, you get a normal shell. For a normal shell at any time: `ssh -t HOST bash`. More: [if pTTY breaks](docs/remote-access.md#if-ptty-breaks).

**Or give the consoles a name of their own.** In `~/.ssh/config` on your computer:

```sshconfig
Host ptty.server
    HostName your-server.example.com
    User you
    RequestTTY yes
    RemoteCommand ptty
    ServerAliveInterval 30
```

Now `ssh ptty.server` opens a console, and the full host name still opens a shell. Windows Terminal, iTerm2 and phones: [remote access guide](docs/remote-access.md).

### Upgrade

```bash
ptty update
```

Running programs are not touched. The help (`Ctrl+F12`) and `ptty doctor` say when a new version is out; `ptty update --check` asks at once. An older pTTY does not know this command. Then use:

```bash
curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash -s -- --update
```

To learn the newest version, pTTY downloads one public file from GitHub: when you open the help, at most once a day, and when you run `ptty doctor`. It sends nothing about you or your server; GitHub sees the IP address, as with every download. `ptty set updates off` stops it.

## Usage

| Key | What it does |
|---|---|
| `Ctrl+F1` to `Ctrl+F10` | open console 1 to 10 |
| `Ctrl+F11` | manager: what runs in every console, with a live preview |
| `Ctrl+F12` | help on one page |
| `Ctrl+Shift+←` `Ctrl+Shift+→` | previous, next console that is awake |
| `Ctrl+B` then `1` to `0` | open a console when the terminal takes the F-keys |
| `Ctrl+B` then `D`, or `exit` | leave; everything keeps running |
| `Ctrl+B` then `R` | reset this console: end its program, start a new shell. Press `Ctrl+B`, let go, then press `R` |
| `Ctrl+Alt+R` | repair a garbled screen |
| `Shift` and drag | select text to copy it. In iTerm2 hold `Option`, in macOS Terminal `Fn` |

**Consoles 5 to 10 are asleep at first, with a dark tab. Press the key of one, and it starts.** A click on its tab, the manager and `ptty send` start it too. To have all ten running from the start, run `ptty set awake 10`.

The mouse works too. Click a tab to open it, right-click it for a menu, use the wheel to scroll back. Clicking tabs needs tmux 3.4 or newer.

`ptty set` shows the settings and their values. They are kept in `~/.config/ptty/config`.

| Setting | What it does |
|---|---|
| `ptty set login on` | `ssh HOST` opens your last console |
| `ptty set icons on` | the status bar has icons; your terminal needs a [Nerd Font](https://www.nerdfonts.com) |
| `ptty set awake 10` | this many consoles start by themselves, 1 to 10 |
| `ptty set updates off` | pTTY does not look for new versions by itself |

## Features

**You see which console needs you.** Each tab shows its state: here, running, needs you, idle or asleep. On a wide screen it also shows the program, from 160 columns up, or 205 with icons.

**The manager shows all consoles at once.** Program, running time, the task an AI agent puts in its title, and a live preview.

![The manager lists ten consoles with their programs and shows a live preview of the selected one](docs/images/manager.png)

**`exit` closes nothing.** Type it, and you are back in your own terminal. The console keeps running, and a note says how to come back. To really end the shell, type `\exit`. Details: [leaving a console](docs/specs/SAFE-EXIT-SPEC.md).

**It fits a phone.** All ten tabs stay visible from 40 columns up, and the manager drops its preview.

![The same status bar on a phone-sized terminal](docs/images/phone.png)

## What survives

| Event | Your programs |
|---|---|
| ssh drops, VPN or WiFi changes | keep running |
| laptop sleeps or restarts | keep running |
| you close the terminal window | keep running |
| **the server restarts** | **gone**; consoles 1 to 4 start again, empty |
| the tmux server is killed or runs out of memory | gone |

After a server restart, pTTY brings back empty consoles through a systemd user service. It cannot bring back an AI conversation held in memory. Many AI CLIs can resume a saved one themselves, for example `claude --resume`.

## AI agents

Claude Code, Codex or any other CLI runs in a console as in a normal terminal, and keeps working while you are away.

**The amber "needs you" tab** comes from the terminal bell. pTTY has no plugin for each agent: a program that rings the bell gets the tab. You turn the bell on once, in the agent:

| Agent | Setting |
|---|---|
| Claude Code | `"preferredNotifChannel": "terminal_bell"` in `~/.claude/settings.json` ([docs](https://code.claude.com/docs/en/terminal-config)). It rings a minute after an answer; with [this hook](docs/AGENTS.md#make-the-ai-cli-ring-the-bell) it rings at once |
| Codex | under `[tui]` in `~/.codex/config.toml`: `notifications = true`, `notification_method = "bel"`, `notification_condition = "always"` ([docs](https://learn.chatgpt.com/docs/config-file/config-reference)) |
| Gemini CLI | under `general` in `~/.gemini/settings.json`: `"enableNotifications": true`, `"notificationMethod": "bell"` ([docs](https://github.com/google-gemini/gemini-cli/blob/main/docs/cli/notifications.md)) |
| Anything else | end the command with a bell: `npm test; printf '\a'` |

**Shift+Enter** starts a new line in Claude Code instead of sending the text, if the server has tmux 3.5 or newer and your terminal can report the key. Otherwise use `Ctrl+J`.

**An agent on another machine can use the consoles too.** The `ptty` command reads, types and waits over plain ssh. It connects, does one thing and disconnects:

```bash
ssh you@your-server.example.com ptty list             # what every console is doing
ssh you@your-server.example.com ptty read 5 --new     # what console 5 printed since you last looked
ssh you@your-server.example.com ptty send 5 npm test  # type into console 5 and press Enter
ssh you@your-server.example.com ptty wait 5           # until the command ends or the program rings the bell
```

Use the full host name here. The `ptty.server` name above takes no command.

Recipes: [pTTY for agents and scripts](docs/AGENTS.md). To teach your agent the command, give it this [skill](skills/ptty/SKILL.md). More about AI programs in a console: [AI CLI workflow](docs/ai-cli-workflow.md).

## pTTY or something else?

- **[Herdr TUI](https://herdr.dev/tui)** is a terminal app built for running many agents: as many terminals as you want, panes side by side, and a state for each agent it knows. Choose it if you manage a fleet. Choose pTTY if you want ten fixed consoles, one key each, and nothing on the server but tmux and a small setup you can read.
- **Plain tmux** does all of this if you write the config. pTTY is that config, tested.
- **[tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect)** saves the layout and starts programs again after a restart. pTTY keeps the running program, but not through a server restart.
- **[mosh](https://mosh.org)** keeps the connection alive while you move between networks. It works well together with pTTY.
- **[zellij](https://zellij.dev)** is a different multiplexer. pTTY needs tmux.

## Questions

**The F-keys do nothing.** Your terminal or desktop takes them. Use `Ctrl+B` then a digit, or free the keys: [function key issues](docs/troubleshooting.md#️-function-key-issues).

**Icons show as boxes.** Your terminal has no Nerd Font. Run `ptty set icons off`, or see [icon issues](docs/troubleshooting.md#-icons--status-bar-display-issues).

**Does it work only in bash?** No. The scripts need bash on the server, but your consoles run your own shell. Three things work only in bash and zsh: `exit` that keeps the console, `ptty set login`, and finding `ptty` over ssh. With another shell, connect with `ssh -t HOST bin/ptty`.

**A console is gone.** Press its key. An asleep console starts again.

**Will it touch my own tmux sessions?** It starts, resets and closes only `console-1` to `console-10`. But status bar and keys belong to the whole tmux server, so in your own sessions you see the bar of pTTY too, and `Ctrl+B` with a digit opens a console, not a window. After an uninstall a tmux that still runs keeps them until you restart it.

Everything else: [troubleshooting](docs/troubleshooting.md).

## Contributing

Bug reports and pull requests are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md). `just check` runs the local checks. How it works inside: [specification](docs/SPEC.md), [architecture](docs/ARCHITECTURE.md), [test guide](tests/README.md).

I built pTTY because I kept losing ssh sessions to unstable WiFi, a sleeping laptop and moving between places. If it saves one of yours, a star helps other people find it.

[MIT license](LICENSE)
