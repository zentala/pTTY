# Icons that are not from Lucide

The page's icons are [Lucide](https://lucide.dev) (ISC licence), read from the
`lucide-static` package when the page is built; the site ships the licence as
`/LICENSE-Lucide.txt`. `src/lib/icons.ts` gives each one
a meaning. Four pictures come from elsewhere and live here as files:

| File | What | From | Licence |
|---|---|---|---|
| `console-network.svg` | the pTTY logo and favicon: the icon pTTY shows in its status bar | [Material Design Icons](https://pictogrammers.com/library/mdi/icon/console-network/), `console-network` | [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0); the path is unchanged, `fill="currentColor"` added |
| `linkedin.svg` | the LinkedIn mark, next to the link to the author's profile | [Bootstrap Icons](https://icons.getbootstrap.com/icons/linkedin/), `linkedin` | MIT; the path is unchanged. The mark belongs to LinkedIn and stands only next to a link to LinkedIn |
| `github.svg` | the GitHub mark, next to links to the repository | [Simple Icons](https://simpleicons.org/?q=github) | CC0; GitHub's [logo rules](https://github.com/logos) allow the mark for a link to GitHub |
| `herdr.png` | the logo of Herdr, in the head of its column on "Compare" | [`assets/logo.png`](https://github.com/herdrdev/herdr/blob/master/assets/logo.png) of Herdr's public repository, read 2026-12-23 | [Apache 2.0](https://github.com/herdrdev/herdr/blob/master/LICENSE); made smaller, 512 px to 112 px, nothing else changed. The repository has no brand rules. The name and the logo belong to Herdr, Inc.; the page says so under the table |

The icons in `public/` are drawn by `npm run icons` (`capture/icons.mjs`): the same logo with a blue screen and heavier lines.
