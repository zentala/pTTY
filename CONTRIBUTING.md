**Purpose:** How to contribute to pTTY.

# Contributing to pTTY

Thanks for considering a contribution! pTTY is a small project; contributions are very welcome.

## Before You Start

1. Read [docs/SPEC.md](docs/SPEC.md) to understand what pTTY is and its scope
2. For larger changes, open an issue first to discuss

## How to Contribute

- **Bug reports:** Open an issue with reproduction steps, OS, tmux version, and terminal emulator
- **Feature requests:** Open an issue; check the spec first (some features intentionally out of scope)
- **Pull requests:**
  - Branch from `dev` and open the pull request to `dev`
  - Keep shell changes small and portable
  - Use conventional commits (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`)
  - Run `just check` before pushing. GitHub runs no tests on `dev`, so this is the only check there
  - Add a test for every bug you fix, see [tests/README.md](tests/README.md)
  - Describe what the user notices under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md)

## The website

The page lives in `site/` and is not part of a release. How to run, test and
record it: [site/README.md](site/README.md).

## Dev and main

| | `dev` | `main` |
|---|---|---|
| What it is | the next version | what the public installer serves |
| Tests on GitHub | none | all of them, on the pull request and after the merge |
| Changed by | pull requests and pushes | a pull request from `dev` with a green `gate` |
| A merge publishes | nothing | a release, when it brings a new version |

`install.sh` is served from `main` but downloads the files of the tag
`v$PTTY_VERSION`. So `main` may only hold installed files that are already
published, or a prepared release. `gate` refuses anything else. A change of docs,
tests or workflows needs no release.

### Making a release (maintainers)

1. On a clean, pushed `dev`, see the plan: `scripts/release.sh X.Y.Z --dry-run`.
2. Run it again without `--dry-run`. It makes one commit,
   `chore(release): vX.Y.Z`, with the new version, the changelog date and fresh
   hashes. It pushes and tags nothing.
3. Run the two commands it prints: they push `dev` and open the pull request to
   `main`.
4. When `gate` is green, merge with a merge commit, not a squash or a rebase.
5. The `Release` workflow tags the merge commit, waits until GitHub serves the
   files of that tag, and publishes the release with its changelog section.
6. Merge `origin/main` back into `dev`. The next release refuses to start while
   `dev` lacks a commit of `main`.

Between the merge and the tag the installer cannot download its files; it says
that a release may be on its way. If the `Release` workflow fails half way,
re-run it. It picks up where it stopped, and so does the next push to `main`
that keeps the version.

### Making `gate` required

`main` has no protection until an administrator runs this once:

```bash
gh api -X PUT repos/zentala/pTTY/branches/main/protection --input - <<'JSON'
{
  "required_status_checks": { "strict": true, "checks": [{ "context": "gate" }] },
  "enforce_admins": true,
  "required_pull_request_reviews": null,
  "restrictions": null
}
JSON
```

`strict` makes a pull request catch up with `main` before the merge, so the
tested tree is the merged one. No review is required, so a maintainer can merge
their own pull request.

## Working with AI Tools

This repo is friendly to AI-assisted contributions. We use [CLAUDE.md](CLAUDE.md) to guide Claude Code and other agents. If you use an AI assistant, please:

- Have it read [CLAUDE.md](CLAUDE.md) and [docs/SPEC.md](docs/SPEC.md) before generating user-facing content
- Verify any positioning/marketing copy against the spec's scope section

## License

By contributing, you agree your contributions will be licensed under the MIT License.
