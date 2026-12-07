#!/usr/bin/env bash
# 2.6.0: the feature map, controls by layer, rules that make mistakes impossible, property-based tests.
set -uo pipefail
wt=$1
cd "$wt" || exit 0
if [[ ! -f docs/feature-map.md && -f docs/aes/templates/feature-map.md ]]; then
  cp docs/aes/templates/feature-map.md docs/feature-map.md
  echo "ok|docs/feature-map.md created from the template (03 §6)"
  echo "todo|fill the feature map with the features already delivered (the user's words, where, regression)|the orchestrator, in this PR or the next close"
fi
if [[ -f docs/agent-failure-log.md ]]; then
  bash .claude/scripts/aes-note.sh stats 2>/dev/null || true
fi
echo "todo|turn the level-1 principles that can be rules into the stack's linters (boundaries between layers, banned APIs), and choose the property-based testing tool (10 §7, 05 §3.1)|a CH with the aes-stack skill's recipes"
exit 0
