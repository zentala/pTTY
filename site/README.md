# The pTTY website

Five static Astro pages with one header and one footer, and one page for the people who build them. The site is not part of a
pTTY release: the installer never downloads anything from `site/`.

| Page | What it is for |
|---|---|
| `/` | choosing: what pTTY gives you, install and star, then a demo in five steps: your computer, the SSH connection and the server |
| `/install/` | installing, connecting, the optional login and icons, settings, updating, removing |
| `/use/` | the recorded consoles with their keys (plain digits first), Play, a word for what the screen on show does, the clock of the recording, the colours, the mouse, a phone |
| `/agents/` | two lines to paste into a coding agent (install, `SKILL.md for your agent`), the six `ptty` commands an agent uses, and one recorded round of them |
| `/compare/` | plain SSH, pTTY and Herdr TUI in one table; its facts and sources are in `src/lib/compare.ts` |
| `/kit/` | every part of the site in every state, on light and on dark; not in the menu, the sitemap or search engines |

Node: the version in `.nvmrc`. First run `npm ci` here, then from the repository root:

| Command | What it does |
|---|---|
| `just site-dev` | serves the site and reloads it on a change |
| `just site-build` | writes the site to `site/dist` |
| `just site-check` | builds, tests every page at 390 and 1280 px in both themes, then runs Lighthouse on every page; needs Chrome |

To look at the pages yourself, build, serve `dist` and take the pictures. The
script also prints how many words a visitor can read on each page:

```bash
cd site && npm run build && npx astro preview --host 127.0.0.1 --port 4354
MSYS_NO_PATHCONV=1 node capture/shots.mjs http://127.0.0.1:4354 /tmp/shots 390,1280 light,dark / /install/ /use/ /agents/ /compare/
```

## The screens are recordings

`src/data/*.json` holds real terminal text, read with `tmux capture-pane -e` from
the staged demo in [tools/demo](../tools/demo/README.md). Never edit it by hand.
After a change that a user can see on the screen, record again on Linux with tmux,
fzf, git and Python. It takes about a quarter of an hour:

```bash
python3 site/capture/capture.py            # everything
python3 site/capture/capture.py stage      # one part: remote, stage or use
```

| File | Page | What it holds |
|---|---|---|
| `stage-120.json`, `stage-48.json` | `/` | 22 rows wide, so that the terminal ends level with the server box, and 18 narrow: a new server with four consoles awake, every console, the manager and the help, the upgrade in console 1, the agent in console 2 as a film (its question, the answer, the work that follows), a short git log in console 3, console 5 just woken; and the terminal on your computer: the command typed key by key, a lost connection, arrow up and Enter, and the command typed again after the loss (`retype`) |
| `screens-120.json`, `screens-48.json` | `/use/` | 24 rows: every console, the manager, the help, a lost connection, the command typed again (`retype`, what "Connect again" plays), the note after `exit` |
| `remote.json` | `/agents/` | one round of an agent, as four calls with what each prints: `list`, `send`, `wait`, `read --new` |

The wide recordings have 120 columns: with icons on, the narrowest width at which
the bar shows `user@host`, and every tab has its icon from 93. A page shows them
from 60rem, where the text is 12 px or more. Only `src/lib/recordings.ts` names
the files.

The upgrade, the agent and the dev server are scripts that print fixed text:
`capture/programs/upgrade`, `capture/programs/codex` and `tools/demo/agents/vite`.
The agent follows the screen layout of the Codex CLI and runs no model: the
session header, the approval question, then the work with the input field and
its status line at the bottom. It shows no model name and no version. The
recorder presses Enter two seconds into the film, which is the answer. A page
shows the first frame, the question, for as long as nobody answers: a visitor
answers with Enter, Y or a click, and only then the rest of the film plays. Only
the automatic film of `/` answers by itself, and it shows the key and says so.
The pages say next to the screens that these are scripts; keep that sentence
when you change them.

Console 3 shows the real `git log` of this repository. The recorder sets
`format.pretty` in the git config of the stage, so that git breaks a long subject
between words; a terminal 48 columns wide would cut it inside a word.

A recording that plays as a film keeps the cursor with every frame: `[time, rows,
[column, row]]`. The typed command on `/` has one frame for each key. `ssh` prints
nothing while it connects, so those frames show only the cursor on the next line.

The recorder works in `/home/dev` and `/tmp/ptty-site-demo` on two tmux sockets of
its own, and removes all of it at the end. It stops if one of the folders exists
and it did not make it. On a machine with sessions you care about, record in a
container: `capture/check-safety.sh` first proves there that foreign sessions and
files survive, and with `RECORD=1` it then records. Its first lines give the command.

Then make the picture for shared links again. It lands in `site/public` and in
`docs/images`:

```bash
cd site && npm run build && npm run social && npm run build
```

`capture/fonts.py` cuts the fonts down to the characters in use. Run it when a
recording or a page brings a new character.

## The state of the SSH line

`src/lib/line.ts` holds the four words for the state of the line: "Not connected",
"Connecting", "Connected", "Connection lost". The demo of `/`, the row under the
window of `/use/` and the tests (`tests/site.ts`) use the same four. Its
`DIAL_MS` is how long "Connecting" stands on both pages.

On `/use/` the row under the window never says "Playing" beside a still screen
(`src/scripts/life.ts`): it says that nothing runs there and offers the busy
consoles. After a visitor has used Ctrl with an F-key there, the browser asks
before it leaves while Ctrl is held, because Ctrl+F4 closes a browser tab
(`src/scripts/leave-guard.ts`). It asks at no other time.

## Icons

One set of line icons, built into the pages: `src/lib/icons.ts` gives every
meaning one picture. Sources and licences: [src/icons/README.md](src/icons/README.md).

## Rules

- No cookies, and the build asks no other host. A test checks this. On the public address
  Cloudflare adds its Web Analytics script, which sets no cookie and follows nobody.
- Every page reads without JavaScript. Only the keys, the demo, the copy buttons
  and the colour switch need it.
- Light, dark or the system's colours: the switch in the header keeps the choice
  in `localStorage`, and a script in the `<head>` applies it before the first paint.
- Never take a key the browser needs: `src/scripts/keyboard.ts` lists the safe ones.
- Say what a server restart ends. Never promise more than the main README.
- A link to a file in the repository must exist there. A test checks this.
