#!/usr/bin/env bash
# 2.4.0: worktrees move to .aes/worktrees/; the audit leaves the workflow's STACK section for ci/audit.sh.
set -uo pipefail
wt=$1
main=$(dirname "$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir)")
if compgen -G "$main/.claude/worktrees/*" >/dev/null; then
  echo "todo|worktrees still in .claude/worktrees/ (the desktop app denies writing there)|bash .claude/scripts/aes-wt.sh close <branch> for each one"
else echo "ok|no worktrees left in .claude/worktrees/"; fi
if grep -qE '(npm|cargo|pnpm|yarn|pip|bundle)[ -]audit' "$wt/.github/workflows/aes.yml" 2>/dev/null; then
  echo "todo|the workflow still runs a dependency audit in its STACK section: it blocks every PR, not only the ones that change dependencies (07 §5)|move it to the adapter's <eco>_audit (aes-stack skill)"
fi
exit 0
