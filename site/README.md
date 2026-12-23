# The pTTY website

A static Astro page. It is not part of a pTTY release: the installer never
downloads anything from `site/`.

Node: the version in `.nvmrc`. First run `npm ci` here, then from the repository root:

| Command | What it does |
|---|---|
| `just site-dev` | serves the page and reloads it on a change |
| `just site-build` | writes the page to `site/dist` |
| `just site-check` | builds, tests at 390 and 1280 px in both themes, then runs Lighthouse; needs Chrome |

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

Then make the picture for shared links again. It lands in `site/public` and in
`docs/images`:

```bash
cd site && npm run build && npm run social && npm run build
```

`capture/fonts.py` cuts the fonts down to the characters in use. Run it when a
recording brings a new character.

## Rules

- No tracking, no cookies, no request to another host. A test checks this.
- Everything except the console switcher works without JavaScript.
- Never take a key the browser needs: `src/scripts/player.ts` lists the safe ones.
- Say what a server restart ends. Never promise more than the main README.
