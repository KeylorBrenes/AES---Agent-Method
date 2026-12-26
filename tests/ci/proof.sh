#!/usr/bin/env bash
# AES — The proof each kind of change asks for (aes-proof.mjs, 05 §11). No network, no model.
#
# Usage: bash tests/ci/proof.sh
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
expect() { # expect <name> <exit code> <text> <arguments of aes-proof.mjs…>
  local name=$1 want=$2 text=$3 out rc; shift 3
  out=$(node .claude/scripts/aes-proof.mjs "$@" 2>&1); rc=$?
  if [[ $rc != "$want" ]]; then bad "$name: exit $rc, not $want" "$out"
  elif [[ "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$out"; else ok; fi
}
git init -qb dev "$tmp/project"; cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
mkdir -p .claude specs/US-001 crates/app-ui/src crates/store/src src; cp -R "$profile/.claude/scripts" .claude/; echo AES_LANG=es > .claude/aes.env
for t in 1 2 3 4 5 6; do printf '# TASK-00%s\n' "$t" > "specs/US-001/TASK-00$t.md"; done
printf -- '- **Prueba exigida:** speed, same — la exportación\n' >> specs/US-001/TASK-004.md
printf -- '- **Proof:** none\n' >> specs/US-001/TASK-005.md
echo 'fn a() {}' > crates/app-ui/src/lib.rs; echo 'fn b() {}' > crates/store/src/lib.rs; echo 'fn c() {}' > src/c.rs
git add .; git commit -qm base; git update-ref refs/remotes/origin/dev HEAD
task() { git switch -qc "task/US-001/TASK-00$1" origin/dev --no-track; }
report() { printf '%s\n' "$@" > "$tmp/r.md"; }

task 1; echo 'fn focus() {}' >> crates/app-ui/src/lib.rs; git commit -qam x; git switch -q dev
b=task/US-001/TASK-001; r=$tmp/r.md
expect "an interface in Rust is seen by its folder" 0 "ui: a screenshot" needs $b
report "- Resultado: **PASS**" "- **No comprobado:** nada"
expect "no screenshot" 1 'no row "ui"' check $b "$r"
report "- Resultado: **PASS**" "| ui | la tabla a 360 px | se ve bien |" "- **No comprobado:** nada"
expect "saying it looks right is not evidence" 1 'has no evidence' check $b "$r"
report "- Resultado: **PASS**" "| ui | la tabla | $tmp/no-existe.png |" "- **No comprobado:** nada"
expect "a screenshot that does not exist" 1 'The file must exist' check $b "$r"
echo png > "$tmp/tabla.png"
report "- Resultado: **PASS**" "| \`ui\` | la tabla a 360 px | \`$tmp/tabla.png\`: el anillo no toca el texto |" "" "## No comprobado" "" "El lector de pantalla: no hay uno en este equipo."
expect "a screenshot, and what was left out" 0 "Proof: OK (ui)" check $b "$r"
report "- Resultado: **PASS**" "| ui | la tabla | $tmp/tabla.png |"
expect "nothing says what was not checked" 1 'no section "Not checked"' check $b "$r"
report "- Resultado: **PASS**" "| ui | la tabla | $tmp/tabla.png |" "## No comprobado" "" "## Riesgos" "ninguno"
expect "an empty section is not an answer" 1 'no section "Not checked"' check $b "$r"
report "- Resultado: **PASS**" "| ui | no aplica: solo cambia el nombre de una función interna |" "- **No comprobado:** nada"
expect "a kind that does not apply says why" 0 "OK" check $b "$r"
report "- Resultado: **PASS**" "| ui | no aplica: no |" "- **No comprobado:** nada"
expect "but it does say why" 1 "has no evidence" check $b "$r"
report "- Resultado: **BLOCKED**" "| ui | x | $tmp/tabla.png |" "- **No comprobado:** nada"
expect "a BLOCKED is not recorded as a PASS" 1 "result is BLOCKED" check $b "$r" --pass
report "**Estado propuesto: BLOCKED. No integrar.**" "| ui | x | $tmp/tabla.png |" "- **No comprobado:** nada"
expect "nor worded as a proposed status" 1 "result is BLOCKED" check $b "$r" --pass
report "Todo bien." "| ui | x | $tmp/tabla.png |" "- **No comprobado:** nada"
expect "nor a report without a result" 1 "does not say its result" check $b "$r" --pass
report "- **Result:** PASS / FAIL / BLOCKED" "| ui | x | $tmp/tabla.png |" "- **No comprobado:** nada"
expect "nor the template as it is" 1 "does not say its result" check $b "$r" --pass
report "**Estado propuesto: PASS** para abc" "| ui | x | $tmp/tabla.png |" "- **No comprobado:** nada"
expect "a proposed PASS is a PASS" 0 "OK (ui)" check $b "$r" --pass
report "- Resultado: **BLOCKED**" "- **No comprobado:** nada"
expect "a verifier that ends BLOCKED is not sent back for it" 0 "a BLOCKED does not need it" check $b "$r"
expect "a report that is not there" 1 "does not exist" check $b "$tmp/none.md"

task 2; printf 'fn save() { sqlx::query("INSERT INTO accounts (id) VALUES ($1)"); }\n' >> crates/store/src/lib.rs; git commit -qam x; git switch -q dev
b=task/US-001/TASK-002
expect "a write is seen in the diff" 0 "data: the stored record read back" needs $b
report "- Result: PASS" "| data | created an account and read it with GET /accounts | {\"id\": 7}; accounts 3 → 4 |" "- **Not checked:** nothing"
expect "the record and the count" 0 "OK (data)" check $b "$r"

task 6; mkdir -p crates/app-ui/src/api; echo 'fn get() {}' > crates/app-ui/src/api/client.rs; echo 'x = 1' > crates/app-ui/Cargo.toml; git add .; git commit -qm x; git switch -q dev
expect "the API client of an interface draws nothing" 0 "No special proof" needs task/US-001/TASK-006

task 3; printf 'fn d() {}\n#[cfg(test)]\nmod tests {\n  fn t() { q("DELETE FROM accounts"); }\n}\n' >> src/c.rs; git commit -qam x; git switch -q dev
expect "what a test writes does not count" 0 "No special proof" needs task/US-001/TASK-003
task 4; echo 'fn e() {}' >> src/c.rs; git commit -qam x; git switch -q dev
b=task/US-001/TASK-004
expect "the task asks for it" 0 "speed: the result of aes-measure.py time" needs $b
report "- Resultado: PASS" "| speed | exportar | mucho más rápido |" "| same | exportar | SAME: exit 0 and 12 lines |" "- **No comprobado:** nada"
expect "an adjective is not a measurement" 1 'the row "speed" has no evidence' check $b "$r"
report "- Resultado: PASS" "| speed | exportar | FASTER (-80 %, chance 0.008) |" "| same | exportar | SAME: exit 0 and 12 lines |" "- **No comprobado:** nada"
expect "measured and compared" 0 "OK (speed, same)" check $b "$r"
task 5; echo 'body {}' > src/a.css; git add .; git commit -qm x; git switch -q dev
expect "the diff counts even if the task forgot it" 0 "ui:" needs task/US-001/TASK-005
sed -i '$a AES_PROOF_UI="^never$"' .claude/aes.env; git commit -qam env; git update-ref refs/remotes/origin/dev HEAD
expect "the project's own signs" 0 "No special proof" needs task/US-001/TASK-005
expect "an integration group joins its tasks" 0 "speed" needs task/US-001/TASK-003+TASK-004
expect "only a task has it" 2 "Usage" needs qa/US-001
echo
echo "Proof by kind of change: $pass passed, $failed failed."
(( failed == 0 ))
