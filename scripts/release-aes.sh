#!/usr/bin/env bash
# AES — Publishes a version of AES (2.6.4): the tag on main's merge of that version, and its GitHub release
# with the CHANGELOG's notes. It refuses a tag on a commit that is not that version (v2.6.3 was first
# created on 2.6.2's commit, and the updater installed 2.6.2 again).
#
# Usage: bash scripts/release-aes.sh <version> [--retag]
#   --retag   moves an existing tag that points to the wrong commit (and refreshes its release's notes)
set -euo pipefail
v=${1:?Usage: release-aes.sh <version> [--retag]}; v=${v#v}
retag=0; [[ "${2:-}" == --retag ]] && retag=1
cd "$(git rev-parse --show-toplevel)"

git fetch -q origin main --tags --force
commit=$(git rev-parse origin/main)
readme=$(git show "$commit:README.md"); changelog=$(git show "$commit:CHANGELOG.md")
have=$(sed -nE 's/^\*\*Version:\*\* *([0-9.]+).*/\1/p' <<< "$readme" | head -n1)
if [[ "$have" != "$v" ]]; then
  echo "✗ origin/main ($(git log -1 --format=%h "$commit")) is AES $have, not $v: merge the release PR first." >&2; exit 1
fi
grep -q "^## \[$v\]" <<< "$changelog" || { echo "✗ CHANGELOG.md on origin/main has no entry for $v." >&2; exit 1; }

if git ls-remote --exit-code --tags origin "refs/tags/v$v" >/dev/null 2>&1; then
  tagged=$(git ls-remote origin "refs/tags/v$v^{}" | cut -f1)
  if [[ "$tagged" == "$commit" ]]; then echo "✓ v$v already points to $(git log -1 --format=%h "$commit")"
  elif (( retag )); then
    git push -q origin ":refs/tags/v$v"; git tag -d "v$v" >/dev/null 2>&1 || true
    echo "· v$v pointed to ${tagged:0:7}: moved"
  else
    echo "✗ v$v already exists on ${tagged:0:7}, not on main's $(git log -1 --format=%h "$commit"). To move it: bash scripts/release-aes.sh $v --retag" >&2; exit 1
  fi
fi
if ! git ls-remote --exit-code --tags origin "refs/tags/v$v" >/dev/null 2>&1; then
  git tag -f -a "v$v" "$commit" -m "AES $v" && git push -q origin "v$v"
  echo "✓ tag v$v on $(git log -1 --format='%h %s' "$commit")"
fi

notes=$(mktemp)
awk -v v="$v" '$0 ~ "^## \\[" v "\\]" { on = 1; next } /^## \[/ { on = 0 } on' <<< "$changelog" > "$notes"
if gh release view "v$v" >/dev/null 2>&1; then
  gh release edit "v$v" --title "AES $v" --notes-file "$notes" >/dev/null && echo "✓ release v$v updated"
else
  gh release create "v$v" --title "AES $v" --notes-file "$notes" --verify-tag >/dev/null && echo "✓ release v$v published"
fi
rm -f "$notes"
