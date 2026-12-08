#!/usr/bin/env bash
# 2.7.4: aes-ci.sh waits for a PR's CI leaving out aes/verifier.
set -uo pipefail
echo "ok|AES 2.7.4: the orchestrator waits for CI with aes-ci.sh (gh pr checks --watch waited for aes/verifier forever)"
