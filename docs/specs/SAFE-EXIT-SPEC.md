# Leaving a console

## TLDR

`exit` in a console asks nothing. Your terminal leaves, everything in the console keeps
running, and a short note says how to come back.

## `exit`

`exit` and `logout` do what `Ctrl+B D` does: the terminal that typed it leaves. Other
people who look at the same console stay. On your own terminal you read:

```text
Console 3 keeps running on this server.
Come back: ptty 3
```

When the ssh connection ends with it (`ssh -t HOST ptty`, `ptty set login on`), that
command would run on the wrong computer, so the last line is:

```text
Come back: the same ssh command
```

No line is wider than 42 columns. The note does not mention the
[reset](../SPEC.md#reset): who leaves wants to come back, and the help (`Ctrl+F12`) has it.

The same note follows `Ctrl+B D` and `Ctrl+D` in the manager.

When no terminal looks at the console, an agent has sent `exit`. The shell stays, and the
console says so in one line, with the command for a reset.

In a script that you load with `source`, `exit` leaves too, and the script stops there.

Why no question: leaving loses nothing, and connecting again undoes it. Only a reset
cannot be undone, and a reset asks.

## `Ctrl+D`

The shell does not end. It answers with its own hint to use `exit`. zsh gives up after
ten in a row and closes the console; that limit is built into zsh.

## Where `exit` is the normal one

It ends the shell and keeps its exit status:

- outside tmux, and in tmux sessions other than console 1 to 10
- in a shell you started inside a console, such as `bash` or `nix-shell`, and in a
  subshell
- in a second window or a split pane of a console
- in scripts, and in shells other than bash and zsh

## What closes a console

`\exit`, `builtin exit`, `kill`, `tmux kill-session`, a crash, and a restart of the
server. Press its key and it starts again, empty.

## How it works

`~/.bashrc` and `~/.zshrc` load `safe-exit.sh` (for a bash login that never reads
`~/.bashrc`, the installer adds it to the login file), which makes `exit` an alias for a
function and sets `IGNOREEOF` (bash) or `IGNORE_EOF` (zsh). The function runs
`tmux detach-client -E`, which puts `leave.sh` in the place of the tmux client, so the
note appears on your terminal. A shell that was open before the installation does not
have it: run `exec bash` or `exec zsh` there once.
