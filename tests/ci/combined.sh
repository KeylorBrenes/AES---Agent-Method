#!/usr/bin/env bash
set -euo pipefail
ref=$PWD/profiles/reference/claude-code-subagents/.claude/scripts
tmp=$(mktemp -d)
cleanup() {
  while read -r volume; do docker volume rm "$volume" >/dev/null; done < <(awk '/^Build cache: aes-build-/ {print $3}' "$tmp"/*.log | sort -u)
  rm -rf "$tmp"
}
trap cleanup EXIT
git init -qb dev "$tmp/repo"
cd "$tmp/repo"
git config user.name AES
git config user.email local@example.org
git config aes.preflightImage debian:stable-slim
git config aes.preflightMode full
mkdir -p .github/workflows ci
cat > .github/workflows/aes.yml <<'YAML'
name: aes
on: [pull_request]
jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - run: bash ci/stack.sh validate
YAML
cat > ci/stack.sh <<'EOF'
set -eu
test "$1" = validate
if grep -q '^A$' shared && grep -q '^B$' shared; then echo incompatible-contract; exit 1; fi
EOF
printf 'a\n2\n3\n4\n5\n6\n7\n8\n9\nb\n' > shared
git add .; git commit -qm init
git update-ref refs/remotes/origin/dev HEAD
git worktree add -qb task/US-001/TASK-001 "$tmp/other"
git switch -qc task/US-002/TASK-001
sed -i '1s/a/A/' "$tmp/other/shared"
git -C "$tmp/other" commit -qam left
sed -i '1s/a/C/' shared
git commit -qam conflict
if python3 "$ref/aes-preflight.py" >"$tmp/wait.log" 2>&1; then exit 1; fi
grep -q 'AES WAIT' "$tmp/wait.log"
if grep -q 'Build cache' "$tmp/wait.log"; then exit 1; fi
sed -i '1s/C/a/;10s/b/B/' shared
git commit -qam right
if python3 "$ref/aes-preflight.py" >"$tmp/fail.log" 2>&1; then exit 1; fi
grep -q 'incompatible-contract' "$tmp/fail.log" || { tail -25 "$tmp/fail.log"; exit 1; }
sed -i '10s/B/Z/' shared
git commit -qam repair
python3 "$ref/aes-preflight.py" >"$tmp/retry.log" 2>&1 || { tail -25 "$tmp/retry.log"; exit 1; }
grep -q 'Combined stack validation' "$tmp/retry.log"
metrics=$(node "$ref/aes-metrics.mjs" US-002)
grep -q 'combined=2 failed=1' <<< "$metrics"
grep -q 'preflight deferred=1 .*pending=0' <<< "$metrics"
grep -q '^a$' shared
grep -q '^b$' "$tmp/other/shared"
test -z "$(git status --porcelain)"
echo 'Conflict wait, semantic integration failure and repair passed'
