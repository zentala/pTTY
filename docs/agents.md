# pTTY for agents and scripts

`ptty` lets a program on another machine see and drive the consoles of a server
over plain ssh. Nothing stays attached: every call connects, does one thing and
ends. The programs keep running on the server.

```bash
ssh HOST ptty list          # what every console is doing
ssh HOST ptty read 5 --new  # what console 5 printed since you last looked
```

An agent on the server itself uses the same commands without `ssh HOST`.
`ptty help` lists all of them. An agent can install the short version of this
page as a skill: [skills/ptty/SKILL.md](../skills/ptty/SKILL.md). To install pTTY
itself, it reads [pTTY: installation for agents](install-for-agents.md).

## Recipes

### Start work in a console

```bash
ssh HOST ptty list --json                       # pick a console that is idle or asleep
ssh HOST ptty wait 5 --for idle --timeout 2     # make sure that it is idle; skip this if asleep
ssh HOST ptty send 5 "'cd ~/app && claude'"     # start an AI CLI there
ssh HOST ptty wait 5 --for quiet                # until it stopped printing
ssh HOST ptty send 5 - < task.md                # paste the task as one block
```

ssh hands the command line to a shell on the server, which takes one level of
quotes away. Text with `;`, `&`, `$`, quotes or line breaks therefore needs a
second pair of quotes, as above, or stdin with `-`, which needs none.

`send` types into whatever runs in the console. Look at the state first: text
sent to a `running` program goes to that program, not to a shell. `list` knows
only the name of the program and calls a running shell script `idle` too. `wait`
looks closer, so ask it before you type into a console you did not start.
Then read its last lines: if a person has typed something after the prompt and
not pressed Enter, your text is added to it.

One sender per console: two that send at the same moment mix their text.

### Check on a console

```bash
ssh HOST ptty read 5 --new              # only the new lines
ssh HOST ptty read 5 --new --as nightly # a second reader with its own place
ssh HOST ptty read 5 --lines 200        # the last 200 lines, whatever you read before
```

The first `--new` read of a console prints only its last 50 lines. To get all of
the output of a command, read once before you send it. After `ptty reset` the
count starts over.

`--new` compares the text of the console with the text of your last read. So:

- A program that redraws its screen, such as a progress bar, shows up as changed
  lines. A full-screen program keeps no history: you see its screen, not what
  scrolled out of it. When it ends, lines you know come back once more.
- If the screen was cleared and then shows exactly the same lines again, they do
  not count as new.
- tmux keeps a limited history, `history-limit` lines. If more arrived since your last read, the
  oldest are gone, and lines that repeat may be printed again or left out.

### Wait until it is done or needs you

```bash
ssh HOST ptty wait 5                                 # the shell is back, or the bell rang
ssh HOST ptty wait 5 --for text --match "'Listening on'"
ssh HOST ptty wait 5 --for quiet --seconds 20
```

`wait` prints what happened: `idle`, `bell`, `quiet` or `text`. A shell command
ends in `idle`. An AI CLI keeps running when it has finished its turn, so it has
to ring the [bell](#make-the-ai-cli-ring-the-bell).

- `idle`: the shell of the console waits for a command. This is reliable in bash,
  zsh and fish. Other shells, such as dash, count as idle too while they run a
  loop or `read`. A question that hides the key you press (`read -s -n 1`), or
  `read -e`, looks like a prompt. So do `read` in fish and `vared` in zsh. A shell
  without line editing, one started with options such as `-o vi`, or a fish that
  starts a background job in `config.fish` is never idle: `wait` times out.
- `bell`: a bell counts from your last `send` on. Sending text answers it.
- `text`: only output newer than the call counts. For a program that may answer
  before the call, use `read --new`.
- Exit code 124 means that the timeout (default 600 seconds, `--timeout S`)
  passed. Call it again, or look with `ptty read`.

### A full round

```bash
ssh HOST ptty read 5 --new > /dev/null   # from here on, everything is new
ssh HOST ptty send 5 - < task.md
ssh HOST ptty wait 5 --timeout 3600 && ssh HOST ptty read 5 --new
```

## States and exit codes

| State | Means |
|---|---|
| `needs-you` | The program rang the bell and nobody has looked yet |
| `running` | A program runs |
| `idle` | A shell waits for a command |
| `asleep` | The console does not run yet, like 5-10 on a new server; `ptty send` and `ptty open` start it |

| Exit code | Means |
|---|---|
| 0 | Done |
| 1 | Failure: tmux does not run, or attaching failed |
| 2 | Wrong usage |
| 3 | The console is asleep (`read`, `wait`) |
| 124 | `wait` timed out |

Data goes to stdout. Errors go to stderr and name the command that helps.

`ptty list --json` prints an array. Every item has the keys `number` (`null` for
a session that is not a console), `session`, `state`, `command`, `title`, `path`
and `idle_seconds` (`null` when asleep). `title` is what the program put in the
terminal title; AI CLIs write their current task there.

## Make the AI CLI ring the bell

The bell is how a console says "needs you" in the tab bar, in `ptty list` and to
`ptty wait`. Set this up on the server.

**Claude Code**, `~/.claude/settings.json`:

```json
{
  "preferredNotifChannel": "terminal_bell",
  "hooks": {
    "Stop": [
      { "hooks": [{ "type": "command", "command": "echo '{\"terminalSequence\": \"\\u0007\"}'" }] }
    ]
  }
}
```

The first line rings a few seconds after Claude asked for permission, and about a
minute after it has finished, unless you typed there since. The `Stop` hook rings
as soon as it has finished, so with both you hear it twice if you do not answer.
A hook has no terminal, so it hands the bell to Claude Code ([docs](https://code.claude.com/docs/en/hooks)).

**Codex CLI**, `~/.codex/config.toml`. Without `always` it stays silent while its
terminal has the focus:

```toml
[tui]
notifications = true
notification_method = "bel"
notification_condition = "always"
```

**Gemini CLI**, `~/.gemini/settings.json`:

```json
{ "general": { "enableNotifications": true, "notificationMethod": "bell" } }
```

**Aider**: start it with `aider --notifications`.

**GitHub Copilot CLI**: rings by default (`beep` in its settings).

**Anything else**: let the shell ring when the command ends:

```bash
ssh HOST ptty send 5 "'make deploy; printf \"\\a\"'"
```

## What `ptty read --new` stores

The last text each reader saw, in `~/.local/state/ptty/<reader>/<session>`
(or under `$XDG_STATE_HOME`). It is terminal content, so only you can read the
files. Delete the folder to make all readers start over. `uninstall-console`
removes it.

## `ptty: command not found` over ssh

The installer puts `~/bin` on `PATH` at the top of `~/.bashrc` and in
`~/.zshenv`. For another login shell, or an install older than this command:
call it by its path, `ssh HOST bin/ptty list`, or run the installer again.
