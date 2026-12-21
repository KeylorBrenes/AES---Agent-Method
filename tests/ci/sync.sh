#!/usr/bin/env bash
set -euo pipefail
profile=$PWD/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q --bare "$tmp/remote"
git init -qb dev "$tmp/repo"
cd "$tmp/repo"
git config user.name AES
git config user.email local@example.org
git remote add origin "$tmp/remote"
cp -r "$profile/.claude" .
mkdir docs
echo .aes/ >.gitignore
cat >docs/backlog.md <<'EOF'
| ID | Title | Status |
| --- | --- | --- |
| BUG-001 | A | Draft |
| BUG-002 | B | Draft |
EOF
git add .; git commit -qm initial
git branch spec/BUG-001-close
git branch spec/BUG-002-close
git branch spec/BUG-003-close
git switch -q spec/BUG-001-close
sed -i '/BUG-001/s/Draft/Accepted/' docs/backlog.md
git commit -qam first
git switch -q spec/BUG-002-close
sed -i '/BUG-002/s/Draft/Rejected/' docs/backlog.md
git commit -qam incompatible
git switch -q dev
sed -i '/BUG-002/s/Draft/Accepted/' docs/backlog.md
git commit -qam second
git push -q origin dev
prepare() { bash .claude/scripts/aes-sync.sh "spec/BUG-00$1-close" dev --prepare; }
before=$(git rev-parse spec/BUG-003-close)
prepare 3
test "$before" = "$(git rev-parse spec/BUG-003-close)"
prepare 1
test "$(git show spec/BUG-001-close:docs/backlog.md | grep -c Accepted)" = 2
before=$(git rev-parse spec/BUG-002-close)
if prepare 2 > "$tmp/conflict" 2>&1; then exit 1; fi
grep -q 'docs/backlog.md' "$tmp/conflict"
test "$before" = "$(git rev-parse spec/BUG-002-close)"
test -z "$(git --git-dir="$tmp/remote" branch --list 'spec/*')"
echo 'Backlog sync and refusal of incompatible rows passed'
