# Troubleshooting

## TLDR

Run `ptty doctor` on the server first. It checks the installation and prints one command
for each problem. This page covers what it cannot see: your terminal, its font and ssh.

## 🔍 Start here

```bash
ptty doctor
```

If a new version is out, it says so: `ptty update`. If `ptty` does not start, run
`~/bin/ptty-doctor`. If that is missing too, or the doctor says so, install again. Running programs are not touched:

```bash
curl -fsSL https://raw.githubusercontent.com/zentala/pTTY/main/install.sh | bash -s -- --update
```

## ⌨️ Function Key Issues

`Ctrl+B` then `1` to `0` opens a console in every terminal, and `Ctrl+B` then `H` the
help. To get the F-keys back, find out who takes them. Outside tmux, run `cat -v` on
your laptop and press `Ctrl+F1`:

- **It prints something like `^[[1;5P`.** The terminal sends the key. Run `ptty doctor`
  on the server; it checks whether tmux knows the keys.
- **Nothing appears, or something else happens.** Your terminal or desktop takes the
  key.

| Where | What to do |
|---|---|
| macOS | System Settings, Keyboard: use F1, F2 etc. as standard function keys. Under Keyboard Shortcuts, Keyboard, switch off those on `Ctrl+F1` to `Ctrl+F8` |
| KDE, GNOME and others | In the keyboard shortcuts of the desktop, remove those on `Ctrl+F1` to `Ctrl+F12` |
| Windows Terminal | It takes a key only when `settings.json` has a line for it under `actions`. Remove that line |
| PuTTY | Terminal, Keyboard, "The Function keys and keypad": choose "Xterm 216+". The other modes do not send `Ctrl` with an F-key in a form tmux knows. It needs a PuTTY that has this choice |
| Phone or tablet | [Remote access](remote-access.md), or tap the tabs |

**Clicks on tabs do nothing.** They need tmux 3.4 or newer on the server.

**`Ctrl+Shift+←` and `Ctrl+Shift+→` switch the tabs of the terminal.** Some terminals keep
these keys. Give them to pTTY, or use `Ctrl+F1` to `Ctrl+F10`:

| Terminal | What to do |
|---|---|
| kitty | It [always takes them](https://sw.kovidgoyal.net/kitty/conf/#shortcut-kitty.Next-tab). Put `map ctrl+shift+left` and `map ctrl+shift+right`, with nothing behind them, into `kitty.conf` |
| Ghostty on Linux | It takes them when it has more than one tab. Put `keybind = ctrl+shift+left=unbind` and `keybind = ctrl+shift+right=unbind` into its config. On macOS they are free |

**Shift+Enter sends the text.** It needs tmux 3.5 or newer and a terminal that reports
the key. Connect again after an upgrade. `Ctrl+J` works everywhere.

## 🎨 Icons & Status Bar Display Issues

### Icons show as `_`, `?` or boxes

Find out which side is wrong. Run this on your laptop, without ssh:

```bash
printf '\xf3\xb0\xa2\xa9\n'
```

**You do not see an icon.** The font of your terminal has none. Run `ptty set icons off`
on the server, and the status bar has plain characters. Or install a
[Nerd Font](https://www.nerdfonts.com) and choose it in the profile you connect with.

**You see an icon.** tmux on the server does not know that your terminal can show it,
because the locale there is not UTF-8. Connect with `ssh -t HOST ptty`, which tells it.

For programs inside the consoles set the locale as well, in `~/.bashrc` on the server:
`export LANG=C.UTF-8`. Consoles started after that have it.

### Text next to the icons is shifted

Choose the "Mono" variant of the font, for example "JetBrainsMono Nerd Font Mono".

### The screen is garbled

Press `Ctrl+Alt+R`.

## 🔌 Consoles

**A console is gone.** Press its key and it starts again, empty. If all are gone, the
server has restarted, or tmux was stopped or ran out of memory.

**`sessions should be nested with care`.** You are in a console already. Press
`Ctrl+F1` to `Ctrl+F10` instead of running tmux again.

**After a restart of the server no console runs until you open one.** pTTY has no service
here, because lingering is off or you installed with `--no-systemd`. Run
`sudo loginctl enable-linger $USER`, then the installer again.

**Your programs end when you log out.** Lingering is off and the service is on, as an older
installer could leave it. `ptty doctor` prints the command that repairs it.

**Selecting text with the mouse copies nothing.** The mouse belongs to pTTY. Hold `Shift`
while you drag (`Option` in iTerm2, `Fn` in macOS Terminal), and copy as usual.

**`sudo` says "The no new privileges flag is set".** The console was started by a version
up to 0.2.1. After `ptty update` and a restart of the server it works. Until then use
`ssh -t HOST bash`.

**A console does not react.** `Ctrl+B`, then `R`, resets it: its program stops, the other
consoles stay. If `Ctrl+B` does nothing either, the connection is dead. Close the
window and connect again.

## 🌐 The connection

**You cannot get in, or no console appears.** `ssh -t HOST bash` opens a normal shell, whatever
state pTTY is in. More: [if pTTY breaks](remote-access.md#if-ptty-breaks).

**`ssh HOST` opens a shell although `ptty set login` says on.** The shell prints a line
when tmux failed. Without that line your start file is not read to its end, or you have a
new one: run `ptty set login on` again. mosh always opens a shell.

**`ssh HOST` opens a console and you want a shell.** `ssh -t HOST bash`. To switch it off:
`ssh HOST ptty set login off`.

**The terminal hangs when the network drops.** Let ssh notice it, in `~/.ssh/config`:

```sshconfig
ServerAliveInterval 30
ServerAliveCountMax 3
```

**`ptty: command not found` over ssh.** See
[pTTY for agents](AGENTS.md#ptty-command-not-found-over-ssh).

**`ptty update` gets no answer from GitHub.** The server is offline, or curl needs the
proxy of your network in `https_proxy`. Nothing has changed, and pTTY works without it.

## 📞 Report a problem

[Open an issue](https://github.com/zentala/pTTY/issues/new/choose) with the output of
`ptty doctor --markdown`. It holds no user name, no host name and nothing from your
files.
