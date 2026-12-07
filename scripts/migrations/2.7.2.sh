#!/usr/bin/env bash
# 2.7.2: aes/verifier, a required check; the verifier's tools for the manual test.
set -uo pipefail
echo "todo|give the agents' app \"Commit statuses: Read and write\" (its settings → Permissions → Repository permissions) and accept the change in the installation: the orchestrator records the verifier's PASS with it|github.com/settings/apps → the app → Permissions & events"
echo "todo|make aes/verifier a required check, so a task merges only with the verifier's PASS, not even by hand (07 §10)|after merging this PR: bash .claude/scripts/aes-flow-setup.sh"
echo "ok|the verifier's manual test: aes-servers.sh and aes-probe.sh (one short command per check, 05 §11)"
