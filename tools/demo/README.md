# Demo recordings

Makes the animation and the screenshots in `docs/images` from the real program.
Record again after a visible change.

```bash
tools/demo/record.sh          # Linux: tmux, fzf, python3
cd tools/demo && npm ci
mkdir fonts                   # any Nerd Font: regular.ttf and bold.ttf
node render.mjs               # Chrome and ffmpeg
```

What is real: tmux, the status bar, the manager, the help page, every key press.

What is staged: `claude`, `codex` and `vite` in `agents/` are scripts that print
fixed text, set the terminal title and ring the bell. "ssh" is a local tmux
client, and the lost connection is that client being killed.

Record on a machine named `server`, for example in a container with
`--hostname server`: the status bar shows the name.

`scenes.py` holds the story, `stage.html` the frame with steps, captions and key
caps. The rules of the story:

- Five steps, one idea each. The list of steps is always visible.
- The caption changes first, the screen a second or two later.
- While the line is cut, the picture stands still and grey, as a real terminal does.
- The file numbers in the last caption are read from the recorded screen.
- 25 to 35 seconds, under 1 MB. The first frame must make sense as a still.

The frame uses Archivo from `site/src/fonts`. All stills land in `out/stills`;
the ones the README shows are copied to `docs/images`.
Recording uses `/tmp/ptty-demo` with its own HOME and tmux socket. It stops
when that folder exists and another program made it.
