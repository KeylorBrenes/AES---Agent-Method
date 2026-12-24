#!/usr/bin/env bash
set -euo pipefail
bind="$PWD/profiles/reference/claude-code-subagents/.claude/scripts/aes-bind.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp"
cd "$tmp"
mkdir .claude
unset AES_BIND_QA AES_BIND_ADVERSARIAL
echo 'AES_BIND_QA="codex:gpt-6.1-terra@medium"' > .claude/aes.env
echo '**Model level:** claude:opus' > task.md
[[ $(bash "$bind" qa) == codex:gpt-6.1-terra@medium ]]
[[ $(bash "$bind" adversarial task.md) == codex:gpt-6.2-sol@medium ]]
[[ $(AES_BIND_ADVERSARIAL=claude bash "$bind" adversarial) == claude:claude-sonnet-5-6@medium ]]
if AES_BIND_QA=opencode:test bash "$bind" adversarial 2>/dev/null; then exit 1; fi
