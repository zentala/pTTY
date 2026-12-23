# Demo recordings

Makes the animation and the screenshots in `docs/images` from the real program.
Record again after a visible change.

```bash
tools/demo/record.sh          # Linux: tmux, fzf, gum, python3
cd tools/demo && npm ci
mkdir fonts                   # any Nerd Font: regular.ttf and bold.ttf
node render.mjs               # Chrome and ffmpeg
```

What is real: tmux, the status bar, the manager, the help page, every key press.

What is staged: `claude`, `codex` and `vite` in `agents/` are scripts that print
fixed text, set the terminal title and ring the bell. "ssh" is a local tmux
client, and the lost connection is that client being killed.

`scenes.py` holds the story, `stage.html` the frame with captions and key caps.
Recording uses `/tmp/ptty-demo` with its own HOME and tmux socket. It stops
when that folder exists and another program made it.
