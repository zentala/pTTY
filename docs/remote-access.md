# Connect from your computer or phone

## TLDR

`ssh -t HOST ptty` opens the console you used last. After `ptty set login on` on the
server, `ssh HOST` is enough. pTTY needs nothing on your side but ssh.

`HOST` is what you give to ssh, for example `you@your-server.example.com`.

## Three ways in

### 1. One command

```bash
ssh -t HOST ptty           # the console you used last, or console 1
ssh -t HOST ptty 3         # console 3
```

Leave with `exit`, or `Ctrl+B` then `D` in a running program. Everything keeps running.

### 2. Plain ssh

Run this once on the server:

```bash
ptty set login on
```

Now `ssh HOST` opens the console you used last, from every device. `exit` ends
the connection, and the console keeps running.

- `ssh HOST COMMAND`, scp, sftp, rsync, git and VS Code work as before.
- For a normal shell: `ssh -t HOST bash`.
- `ssh -tt HOST < script.sh` would type the script into your console. Write
  `ssh HOST bash < script.sh`.
- If pTTY or tmux fails, you get a normal shell: [if pTTY breaks](#if-ptty-breaks).
- It works in bash and zsh. With another shell use way 1 or 3, and write `bin/ptty` for
  `ptty`.
- To switch it off: `ptty set login off`.

### 3. A name of its own

In `~/.ssh/config` on your computer:

```sshconfig
Host ptty.server
    HostName your-server.example.com
    User you
    RequestTTY yes
    RemoteCommand ptty
    ServerAliveInterval 30
```

`ssh ptty.server` opens a console. The full host name still opens a shell, and commands
such as `ssh HOST ptty list` need the full name.

For a second server add a second block. For one fixed console write
`RemoteCommand ptty 3`.

## Terminal profiles

A profile makes it one click. Its command is `ssh -t HOST ptty`.

| Terminal | Where |
|---|---|
| Windows Terminal | `commandline` of a profile. [Full setup](windows-terminal.md) |
| iTerm2 | Settings, Profiles, General, Command |
| macOS Terminal | save the command in a file `pTTY.command` on the desktop, then `chmod +x` it |

## Phone or tablet

Switch on [plain ssh](#2-plain-ssh), and any ssh app works without a setting. Apps such as
Termius, Blink and JuiceSSH can also run a command after the login: `ptty`.

A phone has no F-keys. Tap a tab to open it, which needs tmux 3.4 or newer, or press
`Ctrl+B` then `1` to `0`.

## If pTTY breaks

You can still log in. With `ptty set login on`, everything but your own leaving ends in a
normal shell on the server: a pTTY file is missing or damaged, tmux is missing, fails or
does not answer, or the console closes. Usually a line
says that no console is open. When the login file itself is missing or damaged, you see only
the shell, or an error of bash above it.

These two do not start pTTY and always work:

```bash
ssh -t HOST bash          # a normal shell
ssh HOST COMMAND          # one command
```

One case needs the first of them: tmux answers and then hangs while it opens the console.
The screen stays empty below the line `Opening your console`, which names the command.

To switch the login off:

```bash
ssh HOST ptty set login off
```

It works on a full disk too. If `ptty` itself is broken, this needs no file of pTTY:

```bash
ssh HOST rm .tmux-persistent-console/login.sh
```

The next install or update brings that file back. On a read-only disk nothing can be
switched off, so use `ssh -t HOST bash`.

An update that stops in the middle leaves whole files, some old and some new. Run
`ptty update` again: it knows that the last one did not finish. If `ptty` does not start,
use the long command in [Upgrade](../README.md#upgrade).
Then `ptty-doctor` says whether something is still wrong.

We test this over a real ssh connection, in bash and in zsh, by breaking pTTY in each of
these ways: `just test-ssh`. pTTY cannot help when ssh itself, your shell or its start
files are broken. It changes nothing in the ssh server.

## A connection that drops

ssh notices a dead connection only when you ask it to. In `~/.ssh/config`:

```sshconfig
Host *
    ServerAliveInterval 30
    ServerAliveCountMax 3
```

To connect again by itself, with [autossh](https://www.harding.motd.ca/autossh/):

```bash
autossh -M 0 -t HOST ptty
```

## Something does not work

- `ptty: command not found`: see [pTTY for agents](agents.md#ptty-command-not-found-over-ssh).
- F-keys, icons, colours: see [troubleshooting](troubleshooting.md).
