#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -euo pipefail
bind="$PWD/profiles/reference/claude-code-subagents/.claude/scripts/aes-bind.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp"
cd "$tmp"
mkdir .claude
unset AES_BIND_QA AES_BIND_ADVERSARIAL
echo 'AES_BIND_QA="codex:gpt-6.1-terra@medium"' > .claude/aes.env
echo '**Model level:** claude:opus' > task.md
[[ $(bash "$bind" qa) == codex:gpt-6.1-terra@medium ]]
[[ $(bash "$bind" adversarial task.md) == codex:gpt-6.2-sol@medium ]]
[[ $(AES_BIND_ADVERSARIAL=claude bash "$bind" adversarial) == claude:claude-sonnet-5-6@medium ]]
if AES_BIND_QA=opencode:test bash "$bind" adversarial 2>/dev/null; then exit 1; fi

# QA waits until the story says who confirmed what was understood (2.26.0, 03 §1.1).
(
  repo=$(mktemp -d); trap 'rm -rf "$repo"' EXIT; cd "$repo"; git init -qb dev; git config user.name T; git config user.email t@example.org
  mkdir -p .claude specs/US-001 tests/acceptance; echo 'AES_BIND_QA="claude:sonnet"' > .claude/aes.env; git add .; git commit -qm base; git update-ref refs/remotes/origin/dev HEAD
  qa() { bash "$bind" qa "$1" 2>&1; }
  story() { printf '# US-001\n\n## Lo que entendí\n- **Objetivo:** x\n%s\n' "$1" > specs/US-001/US-001.md; git add .; git commit -qm s; }
  [[ $(qa qa/US-001) == *claude:sonnet ]] || { echo "without a branch there is nothing to ask"; exit 1; }
  git switch -qc qa/US-001; story '- **Confirmado por:** [quién, yyyy-mm-dd]'
  if out=$(qa qa/US-001); then echo "QA started without the confirmation: $out"; exit 1; fi
  [[ "$out" == *"Do this instead"* ]] || { echo "$out"; exit 1; }
  story '- **Confirmado por:** Ana, 2026-12-26: pero dejá el reporte del viernes'
  [[ $(qa qa/US-001) == *claude:sonnet ]] || { echo "a confirmed story"; exit 1; }
  story ''; echo x > tests/acceptance/US-001.spec.ts; git add .; git commit -qm tests
  [[ $(qa qa/US-001) == *claude:sonnet ]] || { echo "a story whose tests were already there before this rule"; exit 1; }
  git switch -qc qa/BUG-001 dev; mkdir -p specs/BUG-001; echo x > specs/BUG-001/BUG-001.md; git add .; git commit -qm b
  [[ $(qa qa/BUG-001) == *claude:sonnet ]] || { echo "a defect does not need it"; exit 1; }
  echo "What was understood: OK"
) || exit 1

# What the adversarial passes are worth: the cases they proposed and the tests that exist because of them (2.26.0).
(
  scripts=$(dirname "$bind"); repo=$(mktemp -d); trap 'rm -rf "$repo"' EXIT; cd "$repo"; git init -qb dev; git config user.name T; git config user.email t@example.org
  mkdir -p .claude tests/acceptance out
  one='{"criterion":"AC-01","invariant":"%s","scenario":"s","oracle":"o","replay":"r"}'
  printf "[$one,$one]" a b > out/d.json; printf "[$one]" c > out/r.json; echo '[]' > out/c.json
  printf "test('AC-01 a', { tag: ['@US-001', '@US-001-AC-01'] })\ntest('AC-01 b', {\n  tag: ['@US-001', '@US-001-AC-01', '@adversarial'],\n})\n" > tests/acceptance/US-001.spec.ts
  printf "test('AC-01 a', { tag: ['@US-002', '@adversarial'] })\n" > tests/acceptance/US-002.spec.ts
  git add .; git commit -qm x
  python3 "$scripts/aes-cases.py" --item US-001 --cycle out/d.json out/r.json out/c.json > /dev/null
  if python3 "$scripts/aes-cases.py" --item ../x --cycle out/d.json out/r.json out/c.json 2> /dev/null; then exit 1; fi
  out=$(node "$scripts/aes-metrics.mjs" US-001); [[ "$out" == *"adversarial proposed=2+1+0 cases=3 tests=1"* ]] || { echo "$out"; exit 1; }
  echo "What the adversarial passes are worth: OK"
) || exit 1
