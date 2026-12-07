#!/usr/bin/env bash
# 2.6.5: several orchestrators need nothing to turn on, and each item keeps its own notes.
set -uo pipefail
wt=$1
cd "$wt" || exit 0
env=.claude/aes.env
if [[ -f "$env" ]] && grep -qE '^#?[[:space:]]*AES_PARALLEL_ITEMS' "$env"; then
  sed -i.bak -E '/^#?[[:space:]]*AES_PARALLEL_ITEMS/d' "$env" && rm -f "$env.bak"
  echo "ok|AES_PARALLEL_ITEMS removed from $env: every session reserves its item, with one orchestrator or several (04 §11)"
fi
echo "ok|notes per item in .aes/items/<ID>/; the ones already in .aes/ go to the first item that closes"
