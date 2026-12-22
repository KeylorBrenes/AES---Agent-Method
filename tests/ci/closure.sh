#!/usr/bin/env bash
set -euo pipefail
profile=$PWD/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -qb dev "$tmp"
cd "$tmp"
for mode in red green; do
  echo 'missing_aes_test_command || true' > check.verify
  if CI=true bash "$profile/ci/run-verify.sh" "$mode" . check.verify >out; then exit 1; fi
  grep -q 'missing command' out
done
export CLAUDE_CONFIG_DIR="$tmp/claude" CODEX_HOME="$tmp/codex"
project="$CLAUDE_CONFIG_DIR/projects/$(pwd | sed 's/[^a-zA-Z0-9]/-/g')"
day="$CODEX_HOME/sessions/2026/12/22"
mkdir -p "$project" "$day" .git/aes-usage .git/aes-reviews .aes .claude
echo abc >.git/aes-usage/BUG-005
for _ in 1 2; do
  echo '{"type":"assistant","message":{"id":"same","model":"claude-opus-5-6","usage":{"input_tokens":1000000,"output_tokens":0}}}'
done > "$project/abc.jsonl"
printf 'header\n20261222T000000Z,BUG-005,qa/BUG-005,qa,codex:test,xyz\n' >.aes/costs.csv
echo '{"timestamp":"2026-12-22T01:00:00Z","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":456}},"rate_limits":{"primary":{"used_percent":7,"window_minutes":300}}}}' > "$day/run-xyz.jsonl"
echo 'AES_OC_LIST_PRICE="0.15 0.60 0.003"' >.claude/aes.env
echo '{"branch":"task/BUG-005/TASK-001","ms":1,"mode":"full","model":"deepseek/deepseek-flash","input":1000000,"output":0,"ok":true}' >.git/aes-reviews/test.jsonl
metrics() { node "$profile/.claude/scripts/aes-metrics.mjs" "$1"; }
metrics BUG-005 >out
grep -q 'API ~USD 4.0000' out
grep -q 'Codex 456 tok' out
grep -q '5h 7→7%' out
grep -q 'OCR ~USD 0.1500' out
metrics BUG-006 >out
if grep -Eq 'API ~USD|456 tok|OCR ~' out; then exit 1; fi
echo 'Missing commands and per-item cost isolation passed'
