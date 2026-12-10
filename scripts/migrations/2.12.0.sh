#!/usr/bin/env bash
# 2.12.0: stack_quick for aes-each-commit.sh; aes-integrate.sh; qa/ runs the regression's .verify.
set -uo pipefail
cd "${1:-.}" || exit 0
if [[ -f ci/stack.sh ]] && ! grep -q 'stack_quick' ci/stack.sh; then
  echo "todo|ci/stack.sh has no stack_quick: each commit's quick checks (format, lint, typecheck, comment width) for ci/aes-each-commit.sh|a spec/ PR with the aes-stack skill: a stack_quick function and a 'quick)' line in its dispatch"
fi
echo "ok|AES 2.12.0: aes-integrate.sh runs an item's tasks together; qa/ PRs run the regression's verification commands"
