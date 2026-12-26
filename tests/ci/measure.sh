#!/usr/bin/env bash
# AES — Before and after (aes-measure.py): two commits, each in its own copy. No network, no model. The timed programs
# sleep, so the verdicts do not depend on how fast the machine is.
#
# Usage: bash tests/ci/measure.sh
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
expect() { # expect <name> <exit code> <text> <arguments of aes-measure.py…>
  local name=$1 want=$2 text=$3 out rc; shift 3
  out=$(python3 .claude/scripts/aes-measure.py "$@" 2>&1); rc=$?
  if [[ $rc != "$want" ]]; then bad "$name: exit $rc, not $want" "$out"
  elif [[ "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$out"; else ok; fi
}
export TMPDIR="$tmp/scratch"; mkdir "$TMPDIR"
git init -qb dev "$tmp/project"; cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
mkdir -p .claude; cp -R "$profile/.claude/scripts" .claude/; echo .aes/ > .gitignore
cat > app.sh <<'APP'
#!/bin/sh
case "$1" in
  export) sleep 0.12; echo "rows: 50" ;;
  report) echo "total 10"; echo "at $(date +%s%N)" ;;
  names) echo a; echo b ;;
  quiet) : ;;
esac
APP
echo '[package]' > Cargo.toml   # a Rust project: its builds go to the repository's disk, not to /tmp
git add .; git commit -qm base; git update-ref refs/remotes/origin/dev HEAD
git switch -qc task/CH-001/TASK-001
expect "the same commit" 2 "same commit" same -- sh app.sh names
sed -i 's/sleep 0.12/sleep 0.02/' app.sh; git commit -qam "feat: faster"
expect "faster" 0 "FASTER" time --expect '^rows: 50$' --limit "the sleep" -- sh app.sh export
expect "with its range and its runs" 0 "(5 runs)" time --expect 'rows' -- sh app.sh export
expect "and asks what bounds it" 0 "Bound by: not said" time --expect 'rows' -- sh app.sh export
expect "nobody checked the work" 2 "INCONCLUSIVE" time -- sh app.sh export
expect "the work was not done" 2 "the work was not done" time --expect 'rows: 60' -- sh app.sh export
expect "a run that never ends is stopped" 2 "no end in time" time --seconds 1 --expect x -- sleep 60
expect "a run that fails is not fast" 2 "failed (exit 3)" time --expect x -- sh -c 'exit 3'
expect "the refactor kept the output" 0 "SAME: exit 0 and 2 lines" same -- sh app.sh names
expect "an output that changes by itself" 2 "different output each time" same -- sh app.sh report
expect "unless what changes is blanked" 0 "SAME" same --ignore '^at .*$' -- sh app.sh report
expect "nothing to compare" 2 "prints nothing" same -- sh app.sh quiet
# Waiting with a limit looks at the process every 50 ms: both sides gave the same rounded time (Akashic_finance).
git switch -qc task/CH-001/TASK-003; sed -i 's/sleep 0.02/sleep 0.145/' app.sh; git commit -qam "feat: a"
git switch -qc task/CH-001/TASK-004; sed -i 's/sleep 0.145/sleep 0.120/' app.sh; git commit -qam "feat: b"
expect "a small difference is not rounded away" 0 "FASTER" time --base task/CH-001/TASK-003 --expect rows -- sh app.sh export
git switch -q task/CH-001/TASK-001
git switch -qc task/CH-001/TASK-002; sed -i 's/sleep 0.02/sleep 0.2/; s/echo b/echo B/' app.sh; git commit -qam "feat: slower"
expect "slower" 1 "SLOWER" time --expect rows -- sh app.sh export
expect "a different output" 1 "+B" same -- sh app.sh names
expect "a number the tool prints" 0 "NO DIFFERENCE" time --expect rows --value 'rows: (\d+)' -- sh app.sh export
expect "a base that is asked for" 1 "DIFFERENT" same --base task/CH-001/TASK-001 -- sh app.sh names
expect "the setup runs in each copy" 0 "SAME" same --setup 'cp app.sh made.sh' --base task/CH-001/TASK-001 -- sh made.sh export
# shellcheck disable=SC2016  # expanded by the command
expect "each side builds on its own, on the repository's disk" 1 "/.aes/cache/" same -- sh -c 'readlink target; echo "$CARGO_TARGET_DIR"'
echo dirty >> app.sh
expect "uncommitted work is said" 1 "uncommitted changes are not measured" same -- sh app.sh names
if [[ -z "$(ls -A "$TMPDIR")" && -z "$(git worktree list | sed 1d)" && ! -e made.sh && -z "$(ls -A .aes/cache)" ]]; then ok; else bad "it leaves nothing behind" "$(ls -A "$TMPDIR")"; fi
echo
echo "Before and after: $pass passed, $failed failed."
(( failed == 0 ))
