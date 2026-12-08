#!/usr/bin/env bash
# Force-pushes the contents of preview/ to the preview-output branch.
set -e
SHA=$(git rev-parse --short HEAD)
mkdir -p preview
rm -rf /tmp/out && mkdir /tmp/out && cp -r preview/. /tmp/out/
cd /tmp/out
echo "$SHA $1" > source_commit.txt
git init -q -b preview-output
git config user.name "preview-bot"
git config user.email "preview-bot@users.noreply.github.com"
git add -A
git commit -q -m "preview for $SHA ($1)"
git push -f "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" preview-output
