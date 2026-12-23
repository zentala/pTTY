# The pTTY website

Five static Astro pages with one header and one footer. The site is not part of a
pTTY release: the installer never downloads anything from `site/`.

| Page | What it is for |
|---|---|
| `/` | choosing: one sentence, a guided demo in five steps, install and star |
| `/install/` | installing, connecting, settings, updating, removing |
| `/use/` | the recorded consoles with their keys, the colours, the mouse, a phone |
| `/agents/` | the pTTY skill for a coding agent, and two `ptty` commands |
| `/compare/` | pTTY next to Herdr TUI |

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
After a change that a user can see on the screen, record again on Linux:

```bash
python3 site/capture/capture.py
```

It works in `/tmp/dev` and `/tmp/ptty-site-demo` on two tmux sockets of its own,
and removes all of it at the end. It stops if one of the folders exists and it did
not make it. After a change to `capture/stage.py`, prove in a container that your
sessions stay safe: the command is at the top of `capture/check-safety.sh`.

One screen is not a recording yet: console 1 of the demo on the first page. Its
lines are written in `src/lib/tour.ts`, the page says "A simplified picture", and
`STAND_IN` in that file turns the note off once a recording replaces them.

Then make the picture for shared links again. It lands in `site/public` and in
`docs/images`:

```bash
cd site && npm run build && npm run social && npm run build
```

`capture/fonts.py` cuts the fonts down to the characters in use. Run it when a
recording or a page brings a new character.

## Icons

One set of line icons, built into the pages: `src/lib/icons.ts` gives every
meaning one picture. Sources and licences: [src/icons/README.md](src/icons/README.md).

## Rules

- No tracking, no cookies, no request to another host. A test checks this.
- Every page reads without JavaScript. Only the keys, the demo, the copy buttons
  and the colour switch need it.
- Light, dark or the system's colours: the switch in the header keeps the choice
  in `localStorage`, and a script in the `<head>` applies it before the first paint.
- Never take a key the browser needs: `src/scripts/keyboard.ts` lists the safe ones.
- Say what a server restart ends. Never promise more than the main README.
- A link to a file in the repository must exist there. A file that reaches `main`
  only with the next release goes on `AFTER_RELEASE` in `tests/pages.spec.ts`.
