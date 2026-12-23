# Safe exit

## TLDR

Typing `exit` in a console would end its shell and close the console. pTTY asks first.
This guards against a habit, not against intent: `\exit` still leaves at once.

## `exit`

`exit` and `logout` in a console show a question:

| Key | What happens |
|---|---|
| `Enter` | you leave, everything keeps running |
| `Shift+Y` | the console is [reset](../SPEC.md#reset) to a clean shell; its program and history are gone, you stay connected |
| `Esc` or `Ctrl+C` | you stay |
| any other key | it asks again |

## `Ctrl+D`

The shell does not end. It answers with its own hint to use `exit`. zsh gives up after
ten in a row and closes the console; that limit is built into zsh.

## Where it does not ask

- Outside tmux.
- In a shell you started inside a console, such as `bash` or `nix-shell`, and in a
  subshell. It ends as usual and keeps its exit status.
- In scripts.

## What it does not stop

`\exit`, `builtin exit`, `kill`, `tmux kill-session`, a crash, and a restart of the
server. When a console was closed, press its key and it starts again, empty.

## How it works

`~/.bashrc` and `~/.zshrc` load `safe-exit.sh`, which makes `exit` an alias for a
function and sets `IGNOREEOF` (bash) or `IGNORE_EOF` (zsh). It acts only in the shell
that owns the tmux pane. A shell that was open before the installation does not have
it: run `exec bash` or `exec zsh` there once.
