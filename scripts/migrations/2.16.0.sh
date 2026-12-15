#!/usr/bin/env bash
# 2.16.0: third-party skills at user level.
set -uo pipefail
echo "ok|AES 2.16.0: third-party skills now live in ~/.claude/skills (and ~/.agents/skills for Codex), not in the repository: this update moves them there; then run aes-doctor.sh (and aes-skills.sh sync if a role uses Codex)"
