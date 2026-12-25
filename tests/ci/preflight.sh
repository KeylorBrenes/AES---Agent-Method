#!/usr/bin/env bash
# Integration with real act, Docker, three concurrent worktrees and a local bare remote.
set -euo pipefail
script=$PWD/profiles/reference/claude-code-subagents/.claude/scripts/aes-preflight.py
tmp=$(mktemp -d)
cleanup() {
  while read -r vol; do
    docker volume rm "$vol" >/dev/null 2>&1 || true
  done < <(awk '/^Build cache: aes-build-/ {print $3}' "$tmp"/*.log 2>/dev/null | sort -u)
  rm -rf "$tmp"
}
trap cleanup EXIT
git init -q --bare "$tmp/remote"
git init -qb dev "$tmp/project"
cd "$tmp/project"
git config user.name AES
git config user.email local@example.org
git remote add origin "$tmp/remote"
mkdir -p .github/workflows .claude/scripts
cp "$script" "$(dirname "$script")/aes-parallel.py" .claude/scripts/
cat >.github/workflows/aes.yml <<'EOF'
name: aes
on: [pull_request, push]
jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - name: remote only
        env:
          GH_TOKEN: ${{ github.token }}
        run: exit 1
      - name: snapshot
        run: |
          test -d .git
          test ! -e dirty
          test ! -S /var/run/docker.sock
          test "$PIPX_BIN_DIR" = /usr/local/bin
          test -e base
      - if: ${{ github.event_name == 'pull_request' }}
        run: |
          test "${{ github.base_ref }}" = dev
          test "${{ github.head_ref }}" = "$(cat task)"
          mkdir -p "$CARGO_TARGET_DIR"
          if test -e retry; then
            test "$(cat "$CARGO_TARGET_DIR/built")" = "$(cat task)"
            test "$(stat -c %Y task)" = "$(cat "$CARGO_TARGET_DIR/stamp")"
          else
            test ! -e "$CARGO_TARGET_DIR/built"
            cp task "$CARGO_TARGET_DIR/built"
            stat -c %Y task > "$CARGO_TARGET_DIR/stamp"
          fi
          test ! -e fail
          sleep 0.2
      - if: ${{ startsWith(github.head_ref, 'qa/') }}
        run: test -e qa-only
      - if: ${{ startsWith(github.head_ref, 'task/') }}
        run: test ! -e qa-only
  unrelated:
    runs-on: ubuntu-latest
    steps:
      - run: exit 1
EOF
git add .; git commit -qm init
git push -q origin dev dev:main
git config aes.preflightImage debian:stable-slim
git config aes.preflightMode full
python3 "$script" --install
branches=(unused task/US-001/TASK-001 task/US-001/TASK-002 qa/US-002)
for i in 1 2 3; do
  git worktree add -q -b "${branches[$i]}" "$tmp/w$i"
done
touch base; git add base; git commit -qm base
git push -q origin dev > "$tmp/dev.log" 2>&1 || { cat "$tmp/dev.log"; exit 1; }
pids=()
for i in 1 2 3; do
  (
    cd "$tmp/w$i"
    git branch --show-current > task
    if [[ $i == 3 ]]; then touch qa-only; git add qa-only; fi
    git add task; git commit -qm change; touch dirty
    git push -q origin HEAD
    test ! -e base
    test -e dirty
  ) > "$tmp/$i.log" 2>&1 &
  pids+=("$!")
done
for pid in "${pids[@]}"; do
  wait "$pid" || { cat "$tmp"/*.log; exit 1; }
done
cd "$tmp/w1"
touch retry fail; git add retry fail; git commit -qm broken
if git push -q origin HEAD > "$tmp/fail.log" 2>&1; then exit 1; fi
grep -q 'Job failed' "$tmp/fail.log" || { cat "$tmp/fail.log"; exit 1; }
test "$(git --git-dir="$tmp/remote" rev-parse task/US-001/TASK-001)" = "$(git rev-parse HEAD~)"
git rm -q fail; git commit -qm fixed
git push -q origin HEAD > "$tmp/retry.log" 2>&1 || { cat "$tmp/retry.log"; exit 1; }
metrics=$(node "$(dirname "$script")/aes-metrics.mjs" US-001)
grep -q 'act new=2 failed=0' <<< "$metrics" || { echo "$metrics"; exit 1; }
grep -q 'act existing=2 failed=1' <<< "$metrics" || { echo "$metrics"; exit 1; }
# Change stack configuration and require a new cache. Restoring it reuses the old one.
git rm -q retry
mkdir -p ci
echo '# stack v2' > ci/stack.sh
git add ci/stack.sh; git commit -qm stack
git push -q origin HEAD > "$tmp/stack.log" 2>&1 || { cat "$tmp/stack.log"; exit 1; }
cache_key() { awk '/^Build cache:/ { print $3 }' "$tmp/$1.log"; }
test "$(cache_key stack)" != "$(cache_key retry)"
git revert --no-edit HEAD >/dev/null
git push -q origin HEAD > "$tmp/revert.log" 2>&1 || { cat "$tmp/revert.log"; exit 1; }
test "$(cache_key revert)" = "$(cache_key retry)"

# Two refs in one push. One failing check must prevent publication of either ref.
before=$(git --git-dir="$tmp/remote" rev-parse "${branches[1]}")
git commit --allow-empty -qm ready
git switch -qc task/US-000/TASK-001
git branch --show-current > task
git rm -q retry
touch fail; git add task fail; git commit -qm broken
if git push -q origin "${branches[1]}" HEAD > "$tmp/multi.log" 2>&1; then exit 1; fi
grep -q 'Job failed' "$tmp/multi.log" || { cat "$tmp/multi.log"; exit 1; }
test "$(git --git-dir="$tmp/remote" rev-parse "${branches[1]}")" = "$before"
if git --git-dir="$tmp/remote" show-ref --verify --quiet refs/heads/task/US-000/TASK-001; then exit 1; fi
git switch -q "${branches[1]}"

# A deleted target must not be silently replaced with the stale tracking branch.
base=$(git --git-dir="$tmp/remote" rev-parse dev)
git --git-dir="$tmp/remote" update-ref -d refs/heads/dev
if git push -q origin HEAD > "$tmp/missing.log" 2>&1; then exit 1; fi
grep -q 'Missing remote base origin/dev' "$tmp/missing.log"
git --git-dir="$tmp/remote" update-ref refs/heads/dev "$base"

# Merge conflicts are reported from the temporary snapshot, never left in the caller.
echo conflict > "$tmp/project/task"
git -C "$tmp/project" add task
git -C "$tmp/project" commit -qm conflict
git -C "$tmp/project" push -q origin dev > "$tmp/conflict-base.log" 2>&1
if git push -q origin HEAD > "$tmp/conflict.log" 2>&1; then exit 1; fi
grep -q 'Cannot merge .* into dev: .*task' "$tmp/conflict.log" || { cat "$tmp/conflict.log"; exit 1; }
test -z "$(git ls-files -u)"
test -e dirty
test "$(cat task)" = "${branches[1]}"
test "$(git --git-dir="$tmp/remote" rev-parse "${branches[1]}")" = "$before"

# Tag-only pushes and deletion of a branch have no build.
git tag replay-tag
git push -q origin replay-tag > "$tmp/tag.log" 2>&1
git push -q origin --delete "${branches[2]}" > "$tmp/delete.log" 2>&1
test -z "$(cache_key tag)$(cache_key delete)"
python3 "$script" --check-hook
sed -i 's/^  unrelated:/  ocr:/' .github/workflows/aes.yml
if python3 "$script" --check-hook 2>/dev/null; then exit 1; fi
git checkout -q -- .github
git merge -q -X ours --no-edit origin/dev

# Ended from outside (A7): nothing of the run may stay, neither after a signal nor after a kill -9.
sed -i 's/sleep 0.2/sleep 40/' .github/workflows/aes.yml; git commit -qam slow
start() { # start <log>: a run in the background, until its container works; its process in $run, its name in $job
  python3 "$script" > "$tmp/$1.log" 2>&1 & run=$!
  for _ in $(seq 60); do
    job=$(sed -nE 's/^pull_request: .*\((aes[0-9a-f]{16})\)$/\1/p' "$tmp/$1.log")
    if [[ -n "$job" && -n "$(docker ps -q --filter "name=$job")" ]]; then return 0; fi
    kill -0 "$run" 2>/dev/null || break
    sleep 0.5
  done
  cat "$tmp/$1.log"; return 1
}
left() { docker ps -aq --filter "name=$job"; docker network ls -q --filter "name=$job"; }
start signal; kill -TERM "$run"; rc=0; wait "$run" || rc=$?
test "$rc" = 143
test -z "$(left)" || { echo "left after SIGTERM"; exit 1; }
start killed; kill -KILL "$run"; wait "$run" 2>/dev/null || true
test -n "$(left)"
folder=$(cat "$(git rev-parse --git-common-dir)/aes-preflight-jobs/$job"); test -d "$folder"
git reset -q --hard HEAD~
python3 "$script" > "$tmp/after.log" 2>&1 || { cat "$tmp/after.log"; exit 1; }
test -z "$(left)" || { echo "left after SIGKILL and another run"; exit 1; }
test ! -d "$folder"

# The build cache of a branch that no longer exists is removed; the others stay.
gone=$(cache_key 2); kept=$(cache_key after)
git -C "$tmp/project" worktree remove --force "$tmp/w2"; git branch -qD "${branches[2]}"
git update-ref -d "refs/remotes/origin/${branches[2]}"
python3 "$script" > "$tmp/prune.log" 2>&1
if docker volume inspect "$gone" >/dev/null 2>&1; then echo "cache of a deleted branch kept"; exit 1; fi
docker volume inspect "$kept" >/dev/null
echo 'Preflight integration passed'
