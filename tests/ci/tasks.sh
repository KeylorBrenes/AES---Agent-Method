#!/usr/bin/env bash
set -euo pipefail
profile=$PWD/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -qb dev
git config user.name AES
git config user.email local@example.org
mkdir -p .claude/scripts specs/US-001 bin
cp "$profile"/.claude/scripts/{aes-task.py,aes-parallel.py,aes-base.sh,aes-preflight.py} .claude/scripts/
ln -s /bin/true bin/opencode
export PATH="$tmp/bin:$PATH"
python3 .claude/scripts/aes-preflight.py --install
task=task/US-001/TASK-001
prefix=specs/US-001/TASK-001
echo 'task note' > "$prefix.md"
echo 'src/*' > "$prefix.scope"
echo none > "$prefix.criteria"
commit() {
  git add .
  git commit -qm spec
  git update-ref refs/remotes/origin/dev HEAD
}
run() { python3 .claude/scripts/aes-task.py "$@"; }
reject() {
  local reason=$1; shift
  if run "$@" > "$tmp/reason" 2>&1; then echo "Unexpected success: $*"; exit 1; fi
  grep -q "$reason" "$tmp/reason" || { cat "$tmp/reason"; exit 1; }
}
commit
git branch "$task"
run check "$task"
echo AC-01 >> "$prefix.criteria"
commit
reject Synchronize check "$task"
git branch -f "$task"
reject 'mixed criteria' check "$task"
echo AC-01 > "$prefix.criteria"
echo '# nothing' > "$prefix.scope"
commit; git branch -f "$task"
reject 'empty' check "$task"
echo 'src/*' > "$prefix.scope"
commit; git branch -f "$task"
mkdir -p .github/workflows
touch .github/workflows/new.yml
commit
reject 'Workflows changed' check "$task"
git branch -f "$task"
run check "$task"
run record "$task" approval pr-1
run record "$task" code build-1
run record "$task" code build-1
reject 'Conflicting' record "$task" method build-1
run record "$task" infrastructure runner-2
run record "$task" code build-3
reject 'Stop automatic' record "$task" code build-4
reject 'Stop automatic' check "$task"
git config --local "aes.resume.$task.through" 5
run check "$task"
for cause in method permissions requirements false-positive; do run record "$task" "$cause" "$cause"; done
reject 'Stop automatic' record "$task" infrastructure runner-5
run status task/US-002/TASK-001
echo 'Task readiness, deduplication, escalation and owner resume passed'
other=task/US-002/TASK-001
for i in 1 2 3 4; do run record "$other" method "parallel-$i" & done
wait
reject 'Stop automatic' record "$other" method parallel-5
