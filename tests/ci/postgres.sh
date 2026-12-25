#!/usr/bin/env bash
set -euo pipefail
script=$PWD/profiles/reference/claude-code-subagents/.claude/scripts/aes-preflight.py
tmp=$(mktemp -d)
cleanup() {
  while read -r v; do docker volume rm "$v" >/dev/null || true; done < <(awk '/^Build cache: aes-build-/ {print $3}' "$tmp"/*.log | sort -u)
  rm -rf "$tmp"
}
trap cleanup EXIT
cd "$tmp"
git init -qb dev project
cd project
git config user.name AES
git config user.email aes@example.invalid
mkdir -p ci .github/workflows
image=public.ecr.aws/docker/library/postgres:17-alpine
git config aes.preflightImage "$image"
git config aes.preflightMode full
echo '{"image":"public.ecr.aws/docker/library/postgres:17-alpine","port":55432,"user":"finanzas","password":"finanzas"}' > ci/preflight-postgres.json
cat > .github/workflows/aes.yml <<'YAML'
on: push
jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - run: |
          test ! -S /var/run/docker.sock
          if PGPASSWORD=wrong psql -h 127.0.0.1 -p 55432 -U finanzas -d postgres -c "select 1"; then exit 1; fi
          PGPASSWORD=finanzas psql -h 127.0.0.1 -p 55432 -U finanzas -d postgres -v ON_ERROR_STOP=1 -c 'create table isolated(id int)'
          test ! -f broken
YAML
git add .; git commit -qm init
git update-ref refs/remotes/origin/dev HEAD
git worktree add -qb qa/US-002 "$tmp/qa"
run() { python3 "$script" >"$tmp/$1.log" 2>&1 || { tail -25 "$tmp/$1.log"; return 1; }; }
run dev & first=$!
(cd "$tmp/qa" && run qa) & second=$!
rc=0; wait "$first" || rc=1; wait "$second" || rc=1; test "$rc" = 0
touch broken; git add broken; git commit -qm broken
if python3 "$script" >"$tmp/fail.log" 2>&1; then exit 1; fi
grep -q 'CREATE TABLE' "$tmp/fail.log"
git revert --no-edit HEAD >/dev/null
run retry
echo 'Concurrent isolated PostgreSQL and recovery passed'
