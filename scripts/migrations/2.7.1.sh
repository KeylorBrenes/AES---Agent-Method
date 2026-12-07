#!/usr/bin/env bash
# 2.7.1: GitHub's "up to date before merging" off; aes-flow.yml updates only overlapping PRs.
set -uo pipefail
echo "todo|turn off GitHub's \"up to date before merging\" (it restarted every other PR's CI after each merge, 07 §10)|after merging this PR: bash .claude/scripts/aes-flow-setup.sh"
cd "${1:-.}" || exit 0
if [[ -d tests/acceptance ]] && ! grep -rqsE 'AES_PORT_[0-9]' tests/acceptance --include='*.ts' --include='*.js' --include='*.mjs' --include='*.cjs'; then
  echo "todo|the acceptance tests write their ports by hand: runs with servers still take turns, one at a time (04 §5)|a struct: chore: QA makes fixtures and playwright.config read AES_PORT_<default> (with the default as fallback); the programmer, the server's address and the web proxy; the orchestrator, AES_SERVER_ENV in .claude/aes.env"
fi
