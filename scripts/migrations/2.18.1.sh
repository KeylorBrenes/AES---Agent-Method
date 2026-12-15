#!/usr/bin/env bash
# 2.18.1: fixes from Akashic_finance BUG-001..003.
set -uo pipefail
if grep -qE "\\|docker info[[:space:]]*$" .claude/aes.env 2>/dev/null; then
  echo "todo|AES 2.18.1: in .claude/aes.env, AES_DOCTOR_CHECKS can use probe:docker instead of docker info: it starts Docker Desktop if it is not running"
else
  echo "ok|AES 2.18.1: aes-ci.sh waits for every workflow and required check; no UTF-8 BOM (ci/aes-bom.sh); run-verify.sh red . for uncommitted work"
fi
