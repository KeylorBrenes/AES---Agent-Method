#!/usr/bin/env bash
set -euo pipefail
profile=$PWD/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -qb dev "$tmp/main"
cd "$tmp/main"
git config user.name AES
git config user.email local@example.org
cp -r "$profile/.claude" .
mkdir ci docs .aes
echo .aes/ > .gitignore
echo 'AES_WT_DEPS=none' > .claude/aes.env
cat > docs/backlog.md <<'EOF'
| ID | Title | Status |
| --- | --- | --- |
| CH-010 | baseline | Accepted |
| US-001 | A | Ready |
| US-002 | B | Ready |
EOF
# shellcheck disable=SC2016
echo 'test "$(git branch --show-current)" != qa/US-001' >ci/aes-bom.sh
git add .; git commit -qm init
git update-ref refs/remotes/origin/dev HEAD
s=.claude/scripts
h=.claude/hooks
wt() { bash "$s/aes-wt.sh" "$@"; }
reject() { if "$@" >/dev/null 2>&1; then echo "Unexpected success: $*"; exit 1; fi; }
AES_SESSION_ID=owner node "$s/aes-items.mjs" claim US-001
AES_SESSION_ID=other reject node "$s/aes-items.mjs" release US-001
AES_SESSION_ID=owner node "$s/aes-items.mjs" release US-001
for i in {1..12}; do node "$s/aes-items.mjs" allocate CH > "$tmp/id$i" & done
wait
test "$(sort -u "$tmp"/id* | grep -c '^CH-0[12][0-9]$')" = 12
grep -qx CH-022 "$tmp"/id*
# A new item is reserved as soon as it has its number, before its row is in dev (2.26.0, three items of AES's own test repository).
AES_SESSION_ID=owner node "$s/aes-items.mjs" claim CH-022
AES_SESSION_ID=other reject node "$s/aes-items.mjs" claim CH-022
node "$s/aes-items.mjs" | grep -q 'CH-022.*reserved'
if node "$s/aes-items.mjs" | grep -q CH-021; then echo "a number nobody uses is listed"; exit 1; fi
AES_SESSION_ID=owner node "$s/aes-items.mjs" release CH-022
reject node "$s/aes-items.mjs" claim CH-099
chmod -x "$s/aes-wt.sh"
wt run qa/US-009 -- git branch --show-current | grep -qx qa/US-009
for i in 1 2; do
  git branch "qa/US-00$i"
  echo "{\"session_id\":\"s$i\"}" | CLAUDE_ENV_FILE="$tmp/env$i" bash "$h/session.sh"
  # shellcheck disable=SC1090
  source "$tmp/env$i"
  wt delegate "qa/US-00$i"
done
unset AES_SESSION_ID
hook() { jq -n --arg session "$1" --arg path "${2:-}" '{session_id:$session,worktree_path:$path,cwd:$path,agent_type:"qa"}'; }
b=$(hook s2 | bash "$h/worktree-create.sh")
a=$(hook s1 | bash "$h/worktree-create.sh")
test "$(git -C "$a" branch --show-current)" = qa/US-001
test "$(git -C "$b" branch --show-current)" = qa/US-002
echo "$b" > .aes/active-worktree
hook s1 "$a" | reject bash "$h/subagent-gate.sh"
hook s2 "$b" | bash "$h/subagent-gate.sh"
acc="$b/tests/acceptance"
mkdir -p "$acc/node_modules/.bin"
echo '{"devDependencies":{"typescript":"1","prettier":"1"}}' > "$acc/package.json"
touch "$acc/tsconfig.json"
for tool in prettier tsc; do
  printf '#!/bin/bash\nexit 1\n' > "$acc/node_modules/.bin/$tool"
  chmod +x "$acc/node_modules/.bin/$tool"
done
hook s2 "$b" | reject bash "$h/subagent-gate.sh"
rm -rf "$acc"
hook s1 "$b" | reject bash "$h/subagent-gate.sh"
hook s2 "$a" | reject bash "$h/worktree-remove.sh"
reject wt close qa/US-001
test -d "$a"
hook s1 "$a" | bash "$h/worktree-remove.sh"
test ! -d "$a"
test -d "$b"
hook s2 "$b" | bash "$h/worktree-remove.sh"
test ! -d "$b"
# Six simultaneous sessions use one clone and finish in different orders.
workers=()
for i in {3..8}; do
  git branch "qa/US-00$i"
  (
    export AES_SESSION_ID="worker$i"
    wt delegate "qa/US-00$i"
    sleep "0.0$((RANDOM % 9))"
    own=$(hook "$AES_SESSION_ID" | bash "$h/worktree-create.sh")
    test "$(git -C "$own" branch --show-current)" = "qa/US-00$i"
    hook "$AES_SESSION_ID" "$own" | bash "$h/subagent-gate.sh"
    hook "$AES_SESSION_ID" "$own" | bash "$h/worktree-remove.sh"
    test ! -d "$own"
  ) &
  workers+=("$!")
done
for worker in "${workers[@]}"; do wait "$worker"; done
test "$(python3 "$s/aes-lease.py" list)" = '{}'
echo 'Session ownership, gate isolation and concurrent IDs passed'
export AES_RUN_ID=interrupted
python3 "$s/aes-lease.py" run qa/US-001
AES_RUN_ID=other reject python3 "$s/aes-lease.py" release qa/US-001
AES_RUN_ID=other reject python3 "$s/aes-lease.py" run qa/US-001
python3 "$s/aes-lease.py" release qa/US-001
unset AES_RUN_ID

# Parallel changes to the same file. The first task wins a true conflict only.
printf 'a\n2\n3\n4\n5\n6\n7\n8\n9\nb\n' > shared
git add shared; git commit -qm shared
git update-ref refs/remotes/origin/dev HEAD
left=task/US-001/TASK-001
right=task/US-002/TASK-001
git worktree add -qb "$left" "$tmp/left"
git worktree add -qb "$right" "$tmp/right"
preview() { python3 "$s/aes-parallel.py" "$1" "$(git rev-parse "$1")" origin/dev; }
sed -i '1s/a/A/' "$tmp/left/shared"
git -C "$tmp/left" commit -qam left
sed -i '10s/b/B/' "$tmp/right/shared"
mkdir -p "$tmp/right/specs/US-002"
echo shared > "$tmp/right/specs/US-002/TASK-001.scope"
rc=0
node "$s/aes-items.mjs" overlap US-001 >"$tmp/overlap" || rc=$?
test "$rc" = 1; grep -q shared "$tmp/overlap"
preview "$right" 2>"$tmp/result"
grep -q '"status": "pending"' "$tmp/result"
git -C "$tmp/right" commit -qam compatible
preview "$right" 2>"$tmp/result"
grep -q '"status": "compatible"' "$tmp/result"
sed -i '1s/a/C/' "$tmp/right/shared"
git -C "$tmp/right" commit -qam conflict
rc=0; preview "$right" 2>"$tmp/result" || rc=$?
test "$rc" = 75; grep -q '"conflicts": \["shared"\]' "$tmp/result"
git config "aes.preflightTarget.$left.base" main
preview "$right" 2>"$tmp/result"
test ! -s "$tmp/result"
git config --unset "aes.preflightTarget.$left.base"
preview "$left" 2>"$tmp/result"
grep -q '"status": "conflict"' "$tmp/result"
test -e "$tmp/right/specs/US-002/TASK-001.scope"
test -z "$(git -C "$tmp/right" ls-files -u)"
third=task/US-003/TASK-001
git worktree add -qb "$third" "$tmp/third"
touch "$tmp/third/other"
git -C "$tmp/third" add other
git -C "$tmp/third" commit -qm independent
preview "$third" 2>"$tmp/result"
test ! -s "$tmp/result"
sed -i '1s/a/D/' "$tmp/third/shared"
git -C "$tmp/third" commit -qam conflict
rc=0; preview "$third" 2>"$tmp/result" || rc=$?
test "$rc" = 75
test "$(grep -c '"status": "wait"' "$tmp/result")" = 2
git -C "$tmp/third" revert --no-edit HEAD >/dev/null
# After integration this is a base sync, no longer a dependency on a live peer.
git update-ref refs/remotes/origin/dev "$left"
preview "$right" 2>"$tmp/result"
test ! -s "$tmp/result"
echo 'Pending, compatible, conflicting and integrated worktrees passed'
