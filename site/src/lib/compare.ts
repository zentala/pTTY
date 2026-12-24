/**
 * The comparison: plain SSH, pTTY and Herdr TUI, row by row.
 *
 * SOURCE: the public docs of Herdr TUI, read 2026-12-23 through its index
 * https://herdr.dev/llms.txt and the whole text https://herdr.dev/llms-full.txt.
 * Read them again before an edit. Herdr is also a separate desktop and phone app
 * (https://herdr.dev); the rows are about the TUI only. Its words, as the docs have them:
 * - "Herdr is mouse-first: click panes, drag borders, split and switch from right-click menus."
 * - "Keyboard control is optional; the mouse covers everything. Press `ctrl+b` to enter
 *   prefix mode, then press an action key." Direct chords without a prefix can be set.
 * - "Collapsed and mobile views keep their compact layouts."
 * - "Herdr recognizes these agents and reads their state from what they draw on screen."
 *   Integrations report state too; states are blocked, working, done, idle. Other programs
 *   "show up as plain terminals". `herdr notification show` has `--sound`.
 * - `herdr --remote <machine>` attaches through SSH.
 * - Server restart: processes end, the layout returns, agents with an integration resume.
 * - Windows: native support, "generally available".
 * - Size of Herdr: the Linux x86_64 file among the release assets on GitHub, 30 MB,
 *   2026-12-23. The docs give no size.
 * - Size of pTTY: measured 2026-12-23 in a clean `debian:13` container (amd64).
 *   Method: `du -sxk /` without apt's lists, cache and logs, before and after
 *   `apt-get install -y tmux` and `apt-get install -y fzf`, which is what install.sh
 *   runs. tmux added 2,436 KB (tmux, libevent-core, libjemalloc2), fzf 4,496 KB:
 *   6,932 KB together. Then `bash install.sh --no-systemd --icons off` from this
 *   checkout: ~/.tmux-persistent-console holds 32 files, about 100 KB of text, 168 KB
 *   on a disk with 4 KB blocks. Sum: 7.1 MB. A server that already has tmux's
 *   libraries gets less.
 * SOURCE for the panes of pTTY: src/tmux.conf leaves the split keys of tmux alone, and src/safe-exit.sh knows split panes.
 * NOTE(intent): pTTY still connects over SSH. The first column is SSH alone, so the
 * second shows what pTTY adds. Never write that pTTY replaces the protocol.
 */
export type Mark = 'yes' | 'no'

export interface Cell {
  /** A few words to read at a glance. */
  value: string
  note?: string
  mark?: Mark
}

export const PRODUCTS = [
  { id: 'ssh', name: 'plain SSH', line: 'one shell per connection' },
  { id: 'ptty', name: 'pTTY', line: 'ten consoles that stay' },
  { id: 'herdr', name: 'Herdr TUI', line: 'a workspace for many agents' },
] as const

type Row = [what: string, ssh: Cell, ptty: Cell, herdr: Cell]

const yes = (note?: string): Cell => ({ value: 'Yes', note, mark: 'yes' })
const no = (note?: string): Cell => ({ value: 'No', note, mark: 'no' })

export const GROUPS: { name: string; rows: Row[] }[] = [
  {
    name: 'Your programs',
    rows: [
      [
        'When the connection drops',
        { value: 'They end', mark: 'no' },
        { value: 'They keep running', mark: 'yes' },
        { value: 'They keep running', mark: 'yes' },
      ],
      [
        'When the server restarts',
        { value: 'They end' },
        { value: 'They end', note: 'consoles 1 to 4 start again, empty' },
        { value: 'They end', note: 'the layout returns, and agents with an integration resume' },
      ],
    ],
  },
  {
    name: 'How you work',
    rows: [
      [
        'How you reach a terminal',
        { value: 'A window each', note: 'one connection per terminal' },
        { value: 'One key', note: 'Ctrl+F1 to Ctrl+F10' },
        { value: 'A click', note: 'or Ctrl+B, then a key; you can set direct keys' },
      ],
      [
        'Mouse or keyboard',
        { value: 'Your shell', note: 'SSH adds nothing' },
        { value: 'Keyboard first', note: 'fully usable from the keyboard; the mouse works too' },
        { value: 'Mouse-first', note: '“Keyboard control is optional.”' },
      ],
      [
        'On a small screen',
        { value: 'Your shell' },
        { value: 'Numbered tabs', note: 'under 70 columns' },
        { value: 'Compact mobile view' },
      ],
      [
        'How you learn that something waits',
        { value: 'You look', note: 'at each window' },
        { value: 'An amber tab', note: 'for any program that rings the bell' },
        { value: 'The state of each agent', note: 'it reads the screen of agents it knows, integrations report; notifications and sound' },
      ],
      [
        'How many terminals',
        { value: 'One per connection' },
        { value: 'Ten, fixed' },
        { value: 'As many as you open', note: 'in workspaces, tabs and panes' },
      ],
      ['Panes side by side', no(), { value: 'With tmux keys', note: 'Ctrl+B, then %; pTTY itself shows one console' }, yes()],
      ['Git worktrees', no(), no(), yes()],
    ],
  },
  {
    name: 'What it needs',
    rows: [
      [
        'On your computer',
        { value: 'An SSH client' },
        { value: 'An SSH client' },
        { value: 'An SSH client', note: 'or Herdr itself, with herdr --remote' },
      ],
      ['The server runs', { value: 'Any system with SSH' }, { value: 'Linux' }, { value: 'Linux, macOS or Windows' }],
      [
        "Size on the server's disk",
        { value: 'Nothing to add' },
        { value: 'about 7 MB', note: 'tmux, fzf and 100 KB of scripts you can read' },
        { value: '30 MB', note: 'one program' },
      ],
    ],
  },
]
