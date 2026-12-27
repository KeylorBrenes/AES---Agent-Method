#!/usr/bin/env bash
# AES — The learning loop (09 §2–3): a failure's cause and pattern, the second case, what happened to its control, the
# hooks' refusals counted by themselves, and the close's gate. The texts come from Akashic_finance's records. No
# network, no model.
#
# Usage: bash tests/ci/lessons.sh
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
says() { # says <name> <text> <command…>: it passes and says the text
  local name=$1 text=$2 out; shift 2
  if ! out=$("$@" 2>&1); then bad "$name: it failed" "$(tail -n 12 <<< "$out")"
  elif [[ "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$(tail -n 12 <<< "$out")"; else ok; fi
}
refuse() { # refuse <name> <text> <command…>: it fails and says the text
  local name=$1 text=$2 out; shift 2
  if out=$("$@" 2>&1); then bad "$name: accepted" "$(tail -n 8 <<< "$out")"
  elif [[ "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$(tail -n 12 <<< "$out")"; else ok; fi
}
silent() { local name=$1 text=$2 out; shift 2; out=$("$@" 2>&1); if [[ "$out" == *"$text"* ]]; then bad "$name: it says '$text'" "$out"; else ok; fi; }

git init -qb dev "$tmp/project"; cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
cp -R "$profile/.claude" "$profile/ci" .
echo .aes/ > .gitignore; echo AES_LANG=en > .claude/aes.env
mkdir -p docs/records src; echo a > src/a.txt
note() { bash .claude/scripts/aes-note.sh "$@"; }
lessons() { node .claude/scripts/aes-lessons.mjs "$@"; }
git add .; git commit -qm base

echo "A failure's cause and pattern"
export AES_ITEM=US-002
says "a new pattern" "Noted in" note failure --new-pattern interface-budget-short --cause "each new component costs about 200 lines" programmer "TASK-003 went over its budget: 612 lines against 350" "guard" "[prose: estimating is judgement] count each component apart"
refuse "an invented pattern" "interface-budget-short (1)" note failure --pattern budget-small programmer x guard "[lint] x"
refuse "a new pattern that exists" "Use --pattern interface-budget-short" note failure --new-pattern interface-budget-short programmer x guard "[lint] x"
refuse "a name that is not a name" "lower case words" note failure --new-pattern "Interface budget" programmer x guard "[lint] x"
says "the four fields alone still work" "Noted in" note failure "qa / Codex" "it ended BLOCKED with no commits and no changes" "aes-codex.sh | exit 3" "[aes][script] resume the session once"
says "consolidate" "FL-US-002-1…2" note consolidate US-002
says "the cause is in the record" "**Probable cause:** each new component costs" cat docs/records/US-002.md
says "a pipe is not a column" "**Detected by:** aes-codex.sh | exit 3" cat docs/records/US-002.md
says "and what follows it stays in place" "**Proposed control:** [aes][script] resume the session once" cat docs/records/US-002.md
refuse "the close asks for what is missing" "FL-US-002-2: no probable cause" lessons check US-002
refuse "and for the pattern" "FL-US-002-2: no pattern" lessons check US-002
sed -i '/FL-US-002-2/,$ { s/\*\*Probable cause:\*\* —/**Probable cause:** the first build was interrupted/; s/\*\*Pattern:\*\* —/**Pattern:** empty-delivery/ }' docs/records/US-002.md
says "complete" "OK (2 failures)" lessons check US-002
git add .; git commit -qm US-002

echo "The second case"
export AES_ITEM=US-003
says "a failure that reads like another one says so" "[empty-delivery]" note failure programmer "the role ended BLOCKED with no commits and no changes after the build" "aes-codex.sh" "[aes][script] resume the session once"
says "the same pattern again" "Text did not stop it" note failure --pattern interface-budget-short --cause "the same" programmer "TASK-002 over its budget again" guard "[prose: estimating is judgement] add a margin"
note consolidate US-003 >/dev/null
sed -i '/FL-US-003-1/,/FL-US-003-2/ { s/\*\*Probable cause:\*\* —/**Probable cause:** interrupted/; s/\*\*Pattern:\*\* —/**Pattern:** empty-delivery/ }' docs/records/US-003.md
refuse "text is not enough the second time" "\"interface-budget-short\" already happened (FL-US-002-1)" lessons check US-003
silent "a check AES has to make is enough" "empty-delivery" lessons check US-003
cp docs/records/US-003.md "$tmp/US-003.md"
sed -i 's/\[prose: estimating is judgement\] add a margin/[script] aes-graph.mjs warns of a component with no budget of its own/' docs/records/US-003.md
says "a check is" "OK (2 failures)" lessons check US-003
cp "$tmp/US-003.md" docs/records/US-003.md
sed -i '/FL-US-003-2/,$ s/\*\*Approved by \/ date:\*\* —/**Approved by \/ date:** owner, 2026-12-26/' docs/records/US-003.md
says "or the human accepts the text" "OK (2 failures)" lessons check US-003
says "the report puts the decision" "Never applied: [aes][script] resume the session once. Decide: take it to AES" lessons report
git add .; git commit -qm US-003

echo "What happened to a control later"
export AES_ITEM=CH-005
sha=$(git rev-parse --short HEAD)
refuse "a control nobody can find" "cites where the control lives" note control FL-US-003-1 applied "in the script"
refuse "a check nobody saw fail" "seen FAILING on the original mistake" note control FL-US-003-1 applied "$sha"
refuse "an unknown failure" "is not in docs/records" note control FL-US-009-1 applied "$sha" "x"
refuse "an unknown event" "the event is one of" note control FL-US-003-1 "done" "$sha"
says "applied, with its proof" "Noted in" note control FL-US-003-1 applied "$sha" "without the fix the run ends at once, exit 3"
refuse "verified without a later item" "names a later item" note control FL-US-003-1 verified "it works"
refuse "verified by the item that failed" "names a later item" note control FL-US-003-1 verified "US-003"
note consolidate CH-005 >/dev/null
says "it goes to this item's record" "| FL-US-003-1 | applied | $sha — without the fix" cat docs/records/CH-005.md
says "and the old record is not touched" "" git diff --quiet -- docs/records/US-003.md
silent "no longer waits for a decision" "empty-delivery — 2" lessons report
printf '\n## Metrics\n\n| Item | Start | End | x |\n|---|---|---|---|\n| CH-006 | 2027-01-01 10:00 | 2027-01-02 11:00 | - |\n' > docs/records/CH-006.md
says "closes without it are counted" "empty-delivery (1)" lessons report
printf '# US-008\n\n## Failures\n\n## FL-US-008-1 — 2027-02-01\n- **Symptom:** ended with nothing\n- **Probable cause:** the same\n- **Pattern:** empty-delivery\n- **Proposed control:** [aes][script] resume twice\n- **Approved by / date:** —\n' > docs/records/US-008.md
says "it came back after its control" "It came back after its control ($sha" lessons report
rm docs/records/US-008.md docs/records/CH-006.md

echo "A Spanish project with records from before 2.26.0"
echo AES_LANG=es > .claude/aes.env
cat > docs/records/ST-001.md <<'REC'
# ST-001 — registro

## Fallos

## FL-ST-001-1 — 2026-12-20
- **Agente / harness / modelo:** programador
- **Tarea / historia:** ST-001
- **Síntoma:** TASK-001: terminó BLOCKED sin cambios ni impedimento, justo después de una línea base en verde
- **Detectado por:** aes-codex.sh
- **Causa probable:** —
- **Control propuesto:** [aes][script] aes-codex.sh reanuda una vez la sesión
- **Aprobado por / fecha:** —
- **Verificado en:** —
REC
export AES_ITEM=BUG-011
says "an older failure without a pattern is found" "FL-ST-001-1 [sin patrón todavía]" note failure programador "TASK-002 terminó BLOCKED sin cambios tras la línea base" aes-codex.sh "[aes][script] reanudar"
says "also when the new failure names its pattern" "FL-ST-001-1 [sin patrón todavía]" note failure --new-pattern otra-cosa programador "TASK-003 terminó BLOCKED sin cambios tras la línea base" aes-codex.sh "[aes][script] reanudar"
sed -i '$d' .aes/items/BUG-011/failures-pending.md
says "and gets one from a later item" "Noted in" note control FL-ST-001-1 pattern entrega-vacia
says "which is then known" "FL-ST-001-1" lessons known entrega-vacia
# A note written before the update, still pending: five columns.
printf '| 2026-12-25 10:00 | qa | un sintoma | CI | [lint] una regla |\n' >> .aes/items/BUG-011/failures-pending.md
says "a note from before the update is consolidated" "FL-BUG-011-1…2" note consolidate BUG-011
says "with its fields in place" "**Control propuesto:** [lint] una regla" cat docs/records/BUG-011.md
says "and the fields it did not have" "**Patrón:** —" cat docs/records/BUG-011.md
says "a consolidated note is not a second case" "entrega-vacia (1)" lessons patterns
refuse "the close asks in Spanish" "sin causa probable" lessons check BUG-011
says "history blocks nobody: an item without failures passes" "OK (0 fallos)" lessons check BUG-012

echo "The hooks' refusals, counted by themselves"
unset AES_ITEM AES_SESSION_ID
guard() { jq -n --arg s "$1" --arg c "$2" --arg d "${3:-$PWD}" '{session_id: $s, cwd: $d, tool_input: {command: $c}}' | bash .claude/hooks/bash-guard.sh; }
mkdir -p .aes/locks/item-US-004 .aes/locks/item-US-005
echo "pid=1 since=x session=one" > .aes/locks/item-US-004/owner; echo "pid=2 since=x session=two" > .aes/locks/item-US-005/owner
# shellcheck disable=SC2016  # the command the role wrote
cd_var='cd "$(cat .aes/worktrees/last)" && git status'
refuse "the refusal says the same as always" "Do this instead" guard one "$cd_var"
refuse "from another session" "Do this instead" guard two "$cd_var"
refuse "and with nobody's session" "Do this instead" guard three "$cd_var"
says "it is the session's item" $'\tcd-variable\torchestrator' cat .aes/items/US-004/blocks.tsv
says "each session its own" "1" grep -c cd-variable .aes/items/US-005/blocks.tsv
says "without an item it is not guessed" "1" grep -c cd-variable .aes/blocks.tsv
silent "the command is never written" "worktrees" cat .aes/items/US-004/blocks.tsv
guard one "$cd_var" >/dev/null 2>&1
says "the metrics row counts them" "hooks cd-variable 2" env AES_ITEM=US-004 node .claude/scripts/aes-metrics.mjs US-004 --start "2026-12-26 10:00" --end "2026-12-26 11:00"
AES_ITEM=US-004 note consolidate US-004 >/dev/null
says "and the item's record" "| cd-variable | orchestrator | 2 |" cat docs/records/US-004.md
AES_ITEM=US-004 note consolidate US-004 >/dev/null
says "once" "1" grep -c "cd-variable" docs/records/US-004.md
for i in 6 7; do printf '# US-00%s\n\n## Bloqueos de los hooks\n\n| Regla | Rol | Veces |\n|---|---|---|\n| cd-variable | orchestrator | 1 |\n' $i > docs/records/US-00$i.md; done
says "the third item with it asks for a decision" "hook cd-variable — 4 rechazos, 3 ítems" lessons report
chmod 500 .aes/items/US-004; refuse "a count that cannot be written changes nothing" "Do this instead" guard one "$cd_var"; chmod 700 .aes/items/US-004
if out=$(grep -nE '(^|[^_a-z])aes_block "' .claude/hooks/*.sh); then bad "every refusal has its rule's name" "$out"; else ok; fi

echo
echo "Learning loop: $pass passed, $failed failed."
(( failed == 0 ))
