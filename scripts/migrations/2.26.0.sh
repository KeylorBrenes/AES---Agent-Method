#!/usr/bin/env bash
# 2.26.0: the parts that live in files the project adapts (seeds). Nothing stops working without them: the pre-push
# checks the close, and aes-verified.sh asks for the report, from AES's own scripts.
set -uo pipefail
cd "$1" || exit 0
wf=.github/workflows/aes.yml
if [[ -f $wf ]]; then
  if grep -q 'aes-features\.mjs' "$wf"; then echo "ok|$wf checks the close's lessons and feature cards"
  else echo "todo|$wf does not check the close's lessons and feature cards (only the pre-push does)|copy the step \"Lessons and feature cards\" from $wf.aes-new"; fi
  if grep -q 'needs\.seen\.outputs\.green' "$wf"; then echo "ok|$wf does not test again a commit that is already green"
  else echo "todo|$wf runs everything again each time a PR's description or labels change|copy from $wf.aes-new the job \"seen\", the needs and if of \"checks\", the job \"aes\" and the permission actions: read"; fi
fi
if ! grep -qE '^#?[[:space:]]*AES_APPROVALS=' .claude/aes.env 2>/dev/null; then echo "ok|you can keep only the contract and the close of each item (00 §8): once this is merged, bash .claude/scripts/aes-approvals.sh ends"; fi
old=()
for r in programmer:aes-learn.mjs qa:aes-learn.mjs mechanic:aes-learn.mjs verifier:aes-proof.mjs; do
  f=.claude/agents/${r%%:*}.md
  [[ ! -f $f ]] || grep -q "${r#*:}" "$f" || old+=("$f")
done
f=.claude/agents/programmer.md; [[ ! -f $f || " ${old[*]:-} " == *" $f "* ]] || grep -q 'Budget-Review' "$f" || old+=("$f")
if (( ${#old[@]} )); then echo "todo|${old[*]}: without what 2.26.0 asks of the role (the proof of each kind of change, what was not checked, the review of a budget passed, the project's skills)|merge them from their .aes-new copies"
else echo "ok|the roles' contracts have what 2.26.0 asks"; fi
