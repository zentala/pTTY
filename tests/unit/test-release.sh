#!/bin/bash
# Unit tests for the release scripts, from the dev branch to a published tag.
# Everything happens in a temporary repository with a local "origin"; curl and gh
# are stubs, so nothing reaches GitHub.

set -u
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
CHECKS=0 FAILURES=0

ok() {
    local what="$1"; shift
    CHECKS=$((CHECKS + 1))
    "$@" > "$WORK/log" 2>&1 && return
    FAILURES=$((FAILURES + 1))
    echo "FAIL: $what"; sed 's/^/    /' "$WORK/log"
}
fails_with() { local text="$1"; shift; ! "$@" > "$WORK/out" 2>&1 && { cat "$WORK/out"; grep -qF "$text" "$WORK/out"; }; }
says() { local text="$1"; shift; "$@" > "$WORK/out" 2>&1 || { cat "$WORK/out"; return 1; }; cat "$WORK/out"; grep -qF "$text" "$WORK/out"; }
same() { echo "expected '$1', got '$2'"; [ "$1" = "$2" ]; }

save() { git add -A . && git commit -q -m "$1"; }

# --- a repository whose current version is already released -----------------

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

git init -q --bare "$WORK/origin.git"
mkdir "$WORK/repo" "$WORK/bin"
cd "$ROOT_DIR" || exit 1
cp -r install.sh CHANGELOG.md README.md .gitattributes src scripts tools "$WORK/repo/"
cd "$WORK/repo" || exit 1
git init -q
git symbolic-ref HEAD refs/heads/main
git remote add origin "$WORK/origin.git"

OLD="$(sed -n 's/^PTTY_VERSION="\(.*\)"/\1/p' install.sh)"
NEW="$((${OLD%%.*} + 1)).0.0"
bash tools/gen-sha256sums.sh > /dev/null
sed -i "s/^MANIFEST_SHA256=.*/MANIFEST_SHA256=\"$(sha256sum SHA256SUMS | cut -d' ' -f1)\"/" install.sh
printf '# Changelog\n\n## [%s] — 2026-01-01\n\n- old news\n' "$OLD" > CHANGELOG.md
save "the released version"
git tag -a "v$OLD" -m old
git checkout -q -b dev
git push -q origin main dev "v$OLD"

# --- what may be merged into main -------------------------------------------

ok "the released tree is fine" says "installs the published v$OLD" scripts/check-release.sh
echo "more" >> README.md; save docs
ok "a change of docs needs no release" says "installs the published v$OLD" scripts/check-release.sh

echo "# new" >> src/popup.sh; save feature
ok "an installed file without a release is refused" \
    fails_with "installed files changed" scripts/check-release.sh
git checkout -q -b by-hand
bash tools/gen-sha256sums.sh > /dev/null
sed -i "s/^MANIFEST_SHA256=.*/MANIFEST_SHA256=\"$(sha256sum SHA256SUMS | cut -d' ' -f1)\"/" install.sh
save "hashes by hand"
ok "fresh hashes under the old version are refused" \
    fails_with "differ from the published v$OLD" scripts/check-release.sh
git checkout -q dev

# --- preparing a release -----------------------------------------------------

ok "a release needs dev to be pushed" fails_with "differs from origin/dev" scripts/release.sh "$NEW"
git push -q origin dev
ok "a release needs a changelog" fails_with "[Unreleased]" scripts/release.sh "$NEW"
sed -i "s/^## \[$OLD\]/## [Unreleased]\n\n- shiny \& new\n\n&/" CHANGELOG.md
ok "a release needs a clean tree" fails_with "not clean" scripts/release.sh "$NEW"
save changelog; git push -q origin dev
ok "an existing version is refused" fails_with "already exists" scripts/release.sh "$OLD"
ok "an older version is refused" fails_with "is older than" scripts/release.sh 0.0.1
ok "a wrong version is refused" fails_with "usage" scripts/release.sh v1

before="$(git rev-parse HEAD)"
ok "--dry-run prints the plan" says "Release commit for v$NEW" scripts/release.sh "$NEW" --dry-run
ok "--dry-run commits nothing" same "$before" "$(git rev-parse HEAD)"
ok "--dry-run changes no file" same "" "$(git status --porcelain)"

ok "the release prints the next command" says "gh pr create --base main --head dev" scripts/release.sh "$NEW"
ok "it makes one commit" same "$before" "$(git rev-parse HEAD~1)"
ok "with the agreed message" same "chore(release): v$NEW" "$(git log -1 --format=%s)"
ok "it leaves the tree clean" same "" "$(git status --porcelain)"
ok "it tags nothing" same "v$OLD" "$(git tag)"
ok "it pushes nothing" same "$before" "$(git ls-remote origin refs/heads/dev | cut -f1)"
ok "install.sh has the version" grep -q "^PTTY_VERSION=\"$NEW\"" install.sh
ok "the manager has the version" grep -q "^VERSION=\"$NEW\"" src/mission-control.sh
ok "the help has the version" grep -q "^VERSION=\"$NEW\"" src/help-reference.sh
ok "the changelog section is only its own" same "- shiny & new" "$(scripts/changelog-section.sh "$NEW")"
ok "main may take it" says "merging this publishes v$NEW" scripts/check-release.sh

# --- publishing it from main -------------------------------------------------

cat > "$WORK/bin/curl" <<'EOF'
#!/bin/bash
# Serves SHA256SUMS of the tag in the URL, from the origin repository.
tag="$(sed 's#.*/pTTY/\(.*\)/SHA256SUMS#\1#' <<< "${!#}")"
git --git-dir="$ORIGIN" show "$tag:SHA256SUMS" 2>/dev/null
EOF
cat > "$WORK/bin/gh" <<'EOF'
#!/bin/bash
case "$1 $2" in
    "release view")   [ -f "$RELEASES/$3" ] ;;
    "release create") cat > "$RELEASES/$3"; echo "$3" >> "$RELEASES/created" ;;
esac
EOF
chmod +x "$WORK/bin/"*
mkdir "$WORK/releases"
touch "$WORK/releases/v$OLD"
export ORIGIN="$WORK/origin.git" RELEASES="$WORK/releases" PATH="$WORK/bin:$PATH" RETRY_SECONDS=0

git checkout -q main
ok "a push to main without a release does nothing" says "nothing to do" \
    bash -c 'echo x >> README.md; git commit -q -m docs -- README.md; scripts/publish-release.sh'
git merge -q --no-ff -m "Merge dev" -X theirs dev
ok "merging a release publishes it" says "Published v$NEW" scripts/publish-release.sh
ok "the tag is on the merge commit" same "$(git rev-parse HEAD)" "$(git ls-remote origin "refs/tags/v$NEW^{}" | cut -f1)"
ok "the notes are the changelog section" same "- shiny & new" "$(cat "$RELEASES/v$NEW")"

rm "$RELEASES/v$NEW"
ok "a second run finishes a broken one" says "Published v$NEW" scripts/publish-release.sh
ok "a complete release is left alone" says "nothing to do" scripts/publish-release.sh
ok "it created the release twice, not three times" same 2 "$(wc -l < "$RELEASES/created" | tr -d ' ')"

tagged="$(git rev-parse HEAD)"
echo y >> README.md; git commit -q -m docs -- README.md
ok "the next push to main does nothing" says "nothing to do" scripts/publish-release.sh
rm "$RELEASES/v$NEW"
sed -i "s/^## \[$NEW\]/## [renamed]/" CHANGELOG.md
ok "without a changelog section it fails" fails_with "add its changelog section" scripts/publish-release.sh
ok "and publishes nothing" [ ! -e "$RELEASES/v$NEW" ]
git checkout -q -- CHANGELOG.md
ok "the next push finishes a broken one too" says "Published v$NEW" scripts/publish-release.sh
ok "with the notes of that version" same "- shiny & new" "$(cat "$RELEASES/v$NEW")"
ok "and moves no tag" same "$tagged" "$(git ls-remote origin "refs/tags/v$NEW^{}" | cut -f1)"

echo "# newer" >> src/popup.sh
bash tools/gen-sha256sums.sh > /dev/null
sed -i "s/^MANIFEST_SHA256=.*/MANIFEST_SHA256=\"$(sha256sum SHA256SUMS | cut -d' ' -f1)\"/" install.sh
save "other files under a released version"
ok "main that differs from its tag is an error" \
    fails_with "differ from the published v$NEW" scripts/publish-release.sh

if [ "$FAILURES" -gt 0 ]; then
    echo "FAIL: $FAILURES/$CHECKS checks failed"
    exit 1
fi
echo "PASS: $CHECKS/$CHECKS checks passed"
