#!/usr/bin/env bash
# 2.5.0: the stack adapter (ci/stack.sh, .github/actions/aes-stack) and its contract.
set -uo pipefail
wt=$1
cd "$wt" || exit 0
if [[ ! -f ci/stack.sh ]]; then echo "fail|ci/stack.sh is missing after the installation|./scripts/install-aes.sh <project> --upgrade"; exit 0; fi
if out=$(bash ci/stack-check.sh 2>&1); then echo "ok|stack contract: ${out#AES stack: OK — }"
else
  echo "todo|the stack adapter does not declare everything the repository uses (see Checks)|the aes-stack skill: port ci/validate.sh, the audit and the STACK steps into ci/stack.sh and .github/actions/aes-stack"
fi
if grep -q 'stack_validate' ci/validate.sh 2>/dev/null || grep -q 'stack.sh' ci/validate.sh 2>/dev/null; then echo "ok|ci/validate.sh already calls the adapter"
else echo "todo|ci/validate.sh still has its own commands: they must live in stack_validate, so CI and roles run the same thing|copy them into ci/stack.sh, then replace ci/validate.sh with AES's alias (exec bash ci/stack.sh validate)"; fi
exit 0
