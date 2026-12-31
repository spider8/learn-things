#!/bin/bash
# Publishes the site (build/site) to the gh-pages branch of learn-things, from which GitHub Pages
# serves it: https://spider8.github.io/learn-things/. The branch only has the generated site and is
# remade on each push.
#   tools/site/publish.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
REPO=spider8/learn-things

[ -z "$(git status --porcelain docs/courses docs/screenshots tools README.md README.pt-BR.md)" ] \
  || { echo "docs/courses, docs/screenshots, tools or the READMEs have uncommitted changes" >&2; exit 1; }
node tools/site/site.mjs
SOURCE=$(git rev-parse --short HEAD)

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
cp -R build/site/. "$WORK"
git -C "$WORK" init -q -b gh-pages
git -C "$WORK" add -A
git -C "$WORK" commit -q -m "Build the site from learn-things $SOURCE" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
git -C "$WORK" push -q --force "git@github.com:$REPO.git" gh-pages

# The first time, turns on Pages for the branch.
gh api "repos/$REPO/pages" >/dev/null 2>&1 \
  || gh api -X POST "repos/$REPO/pages" -f 'source[branch]=gh-pages' -f 'source[path]=/' >/dev/null
echo "https://spider8.github.io/learn-things/"
