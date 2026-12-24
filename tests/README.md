# Tests

## TLDR

`just check` before every commit. `just e2e-matrix` before a release, or when a
change may behave differently on another tmux version. GitHub runs all of it on
a pull request to `main`.

| Tests | Command | Needs | On GitHub |
|---|---|---|---|
| Syntax, references, links | `just syntax`, `just refs` | bash | yes |
| Unit tests in `unit/` | `just test` | bash, git | yes |
| End-to-end tests in [`e2e/`](e2e/README.md) | `just e2e` | Linux, tmux, fzf | yes, on four tmux versions |
| The same on tmux 3.2a, 3.3a, 3.4 and 3.5a | `just e2e-matrix` | Docker | yes |
| `ptty` and `ptty set login` over a real sshd | `just test-ssh` | Docker | yes |
| systemd service: `scripts/installer-roundtrip.sh` | GitHub only | a throwaway machine | yes |

`just check` runs the end-to-end tests when tmux and fzf are there, and says so
when it had to leave them out.

## Which kind to write

- A bug that a user sees on the screen gets an end-to-end case. Watch it fail on
  the broken version first; otherwise it proves nothing.
- A function that turns text into text gets a unit test.
- Do not test by reading the source with `grep`: such a test passes when the
  program is broken.
