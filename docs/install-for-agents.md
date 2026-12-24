# pTTY: installation for agents

## TLDR

You are an agent, and somebody asked you to install pTTY. It gives a Linux server ten
consoles that keep running when ssh drops. Do the five steps in order. No command here
waits for an answer.

Run the commands on the server. If you are on another machine, put `ssh HOST` in front
and quote the command.

## 1. Look first

```bash
tmux -V; command -v fzf; sudo -n true && echo "sudo works"
```

pTTY needs tmux 3.2 or newer. Its manager also needs fzf; without fzf all the rest works.
The installer adds both with sudo. If one is missing and sudo asks for a password, stop and
ask the person to run this: `sudo apt-get install -y tmux fzf` (or the same with the package
manager of the server).

Tell the person that their `~/.tmux.conf` is set aside, and that
`ptty uninstall --yes` puts it back. If tmux runs with sessions of theirs, the installer
leaves it as it is and prints the command that switches it over. Let the person decide.

## 2. Install

```bash
curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash -s -- --icons off
```

It is safe to run again and does not touch running programs. `--icons off` because you
cannot see whether the terminal of the person has a Nerd Font. They can change it later:
`ptty set icons on`.

## 3. Check

```bash
~/bin/ptty doctor
~/bin/ptty list
```

`ptty doctor` must end with `pTTY is fine.` Below each problem it prints the command that
fixes it. Lines with `!` are hints, not problems. `ptty list` shows ten consoles, four of
them started.

## 4. Learn the `ptty` command

This installs a skill for Claude Code and Codex. Run it on the machine where you run:

```bash
for dir in ~/.claude/skills ~/.agents/skills; do
    curl -fsSL --create-dirs -o "$dir/ptty/SKILL.md" https://raw.githubusercontent.com/zentala/pTTY/main/skills/ptty/SKILL.md
done
```

Other agents: read [the skill](../skills/ptty/SKILL.md) and
[pTTY for agents and scripts](AGENTS.md).

## 5. Turn the bell on

A console whose program rings the terminal bell gets an amber tab: "needs you". For each
AI program on the server, add the settings from
[Make the AI CLI ring the bell](AGENTS.md#make-the-ai-cli-ring-the-bell). Add them to the
file that is there; do not replace it. Then run `~/bin/ptty doctor` again: it says which
program rings the bell.

## Tell the person

- How to connect: `ssh -t HOST ptty`, with the real user and host name.
- `Ctrl+F1` to `Ctrl+F10` open the consoles, `Ctrl+F12` shows the help, `exit`
  leaves and closes nothing.
- What they can switch on: with `ptty set login on` a plain `ssh HOST` opens a console. It
  changes how they log in, so ask before you do it.
- `ptty uninstall --yes` removes pTTY and ends what runs in the consoles.
