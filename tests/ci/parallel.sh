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
for i in {1..12}; do node "$s/aes-items.mjs" allocate CH > "$tmp/id$i" & done
wait
test "$(sort -u "$tmp"/id* | grep -c '^CH-0[12][0-9]$')" = 12
grep -qx CH-022 "$tmp"/id*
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
hook s1 "$b" | reject bash "$h/subagent-gate.sh"
hook s2 "$a" | reject bash "$h/worktree-remove.sh"
reject wt close qa/US-001
test -d "$a"
hook s1 "$a" | bash "$h/worktree-remove.sh"
test ! -d "$a"
test -d "$b"
hook s2 "$b" | bash "$h/worktree-remove.sh"
test ! -d "$b"
echo 'Session ownership, gate isolation and concurrent IDs passed'
export AES_RUN_ID=interrupted
python3 "$s/aes-lease.py" run qa/US-001
AES_RUN_ID=other reject python3 "$s/aes-lease.py" release qa/US-001
AES_RUN_ID=other reject python3 "$s/aes-lease.py" run qa/US-001
python3 "$s/aes-lease.py" release qa/US-001
unset AES_RUN_ID
