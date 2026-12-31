#!/usr/bin/env bash
# AES — What orchestrators wrote by hand, or found out in a project's closes, and AES now does (2.26.0): the adversarial
# passes in one command, the check of each commit, free ports, the same output here and in CI, whose item a note is.
# Fake models. No network. Usage: bash tests/ci/tools.sh
# shellcheck disable=SC2016  # the commands are the text a role wrote
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d); trap 'rm -rf "${tmp:?}"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
is() { if [[ "$2" == "$3" ]]; then ok; else bad "$1: '$2', not '$3'" "${4:-}"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then ok; else bad "$1: without '$3'" "$2"; fi; }
mkdir "$tmp/bin" "$tmp/p"; export PATH="$tmp/bin:$PATH" FAKE="$tmp/fake"; mkdir "$FAKE"
cp -r "$profile/." "$tmp/p"; cd "$tmp/p" || exit 1
git init -qb dev; git config user.name Test; git config user.email test@example.org
s=.claude/scripts
printf 'stack_quick() { ! grep -rq BROKEN src; }\n[[ ${1:-} == functions ]] || true\n' > ci/stack.sh
mkdir -p src specs/US-001; echo a > src/a.rs; printf '\n.aes/\n' >> .gitignore; git add -Af; git commit -qm base
git clone -q --bare . "$tmp/origin.git"; git remote add origin "$tmp/origin.git"; git fetch -q

echo "The three passes, in one command"
cat > "$tmp/bin/claude" <<'F'
#!/usr/bin/env bash
n=$(( $(cat "$FAKE/n" 2>/dev/null || echo 0) + 1 )); echo $n > "$FAKE/n"
printf '%s\n' "$@" > "$FAKE/args.$n"; cat > "$FAKE/in.$n"; pwd > "$FAKE/cwd.$n"
[[ -f "$FAKE/limit" ]] && { echo '{"is_error":true,"result":"usage limit reached"}'; exit 1; }
case=$(printf '[{"criterion":"AC-01","invariant":"i%s","scenario":"s","oracle":"o","replay":"r"}]' "$n")
[[ -f "$FAKE/bad.$n" ]] && case="Here are the cases I found."
jq -n --arg r $'```json\n'"$case"$'\n```' '{result: $r, num_turns: 1, usage: {input_tokens: 10, output_tokens: 5}, total_cost_usd: 0.02}'
F
chmod +x "$tmp/bin/claude"
echo "Balances never go below zero." > "$tmp/b.md"
out=$(AES_BIND_ADVERSARIAL=claude bash $s/aes-adversarial.sh run US-001 "$tmp/b.md" 2>&1); is "three passes" "$?" 0 "$out"
has "what it leaves" "$out" "3 different cases"
is "each pass's cost" "$(grep -c ',adversarial,claude:claude-sonnet-5-6@medium,.*,0.02,ok$' .aes/costs.csv)" 3 "$(cat .aes/costs.csv)"
is "no tools" "$(grep -A1 -x -- --tools "$FAKE/args.1" | tail -n1)" ""
has "nor the project's settings" "$(cat "$FAKE/args.1")" "--setting-sources"
if [[ "$(cat "$FAKE/cwd.1")" != "$PWD"* ]]; then ok; else bad "it ran inside the project"; fi
has "the first gets its own instruction" "$(cat "$FAKE/in.1")" "1. Design."
if grep -q 'Challenge\.' "$FAKE/in.1"; then bad "and not the others'"; else ok; fi
has "with the output rules" "$(cat "$FAKE/in.1")" "exactly five nonempty strings"
has "the third gets what the others proposed" "$(cat "$FAKE/in.3")" '"invariant":"i2"'
has "as data" "$(cat "$FAKE/in.3")" "=== DATA: cases already proposed (review)"
out=$(AES_BIND_ADVERSARIAL=claude bash $s/aes-adversarial.sh run US-001 "$tmp/b.md" 2>&1); is "again, on the same text: nothing is asked" "$(cat "$FAKE/n")" 3 "$out"
echo "Nor above the limit." >> "$tmp/b.md"; touch "$FAKE/bad.4"
out=$(AES_BIND_ADVERSARIAL=claude bash $s/aes-adversarial.sh run US-001 "$tmp/b.md" 2>&1); is "another text, and a first answer that is not JSON: asked once more" "$?/$(cat "$FAKE/n")" 0/7 "$out"
echo x >> "$tmp/b.md"; touch "$FAKE/bad.8" "$FAKE/bad.9"
out=$(AES_BIND_ADVERSARIAL=claude bash $s/aes-adversarial.sh run US-001 "$tmp/b.md" 2>&1); is "twice: BLOCKED" "$?" 3 "$out"
touch "$FAKE/limit"; out=$(AES_BIND_ADVERSARIAL=claude bash $s/aes-adversarial.sh run US-001 "$tmp/b.md" 2>&1); is "the plan's limit" "$?" 4 "$out"
has "it says why" "$out" "usage limit reached"
cat > "$tmp/bin/codex" <<'F'
#!/usr/bin/env bash
cat > "$FAKE/codex.in"; while (( $# )); do [[ $1 == --output-last-message ]] && echo '[]' > "$2"; shift; done
echo '{"type":"turn.completed","usage":{"input_tokens":7,"output_tokens":2,"reasoning_output_tokens":1,"cached_input_tokens":3}}'
F
chmod +x "$tmp/bin/codex"
out=$(AES_BIND_ADVERSARIAL=codex bash $s/aes-adversarial.sh run US-002 "$tmp/b.md" 2>&1); is "with Codex, and no cases" "$?" 0 "$out"
is "its cost too" "$(grep -c ',US-002,.*,1,7,2,1,3,0,0,ok$' .aes/costs.csv)" 3 "$(cat .aes/costs.csv)"

echo "Every commit of a task builds on its own"
python3 $s/aes-preflight.py --install > "$tmp/install" 2>&1 || bad "install" "$(cat "$tmp/install")"
git switch -qc task/US-001/TASK-001
echo BROKEN > src/a.rs; if git commit -qam "feat: broken" 2> "$tmp/out"; then bad "a commit that does not build went in"; else ok; fi
echo b > src/a.rs; if git commit -qam "feat: b" > "$tmp/out" 2>&1; then ok; else bad "a good commit was refused" "$(cat "$tmp/out")"; fi
echo BROKEN > src/a.rs; mkdir -p docs; echo "# x" > docs/x.md; git add docs/x.md; if git commit -qm "docs: x" > "$tmp/out" 2>&1; then ok; else bad "a commit of documents runs no build" "$(cat "$tmp/out")"; fi
git switch -qc spec/US-001 2>/dev/null; if git commit -qam "a branch that is not a task's" > "$tmp/out" 2>&1; then ok; else bad "it only looks at task and chore branches" "$(cat "$tmp/out")"; fi
git switch -q -f task/US-001/TASK-001; mkdir -p web; echo '{}' > web/package-lock.json; echo '{}' > web/package.json; git add web; echo BROKEN > src/a.rs
if git commit -qam "feat: without packages" > "$tmp/out" 2>&1; then has "without installed packages CI makes the check, and it is said" "$(cat "$tmp/out")" "no packages for web/package-lock.json"; else bad "a checkout without packages could not commit" "$(cat "$tmp/out")"; fi
git reset -q --hard HEAD~
hook=$(git rev-parse --git-path hooks/pre-commit); rm "$hook"; python3 $s/aes-preflight.py --check-hook > "$tmp/out" 2>&1; if [[ -x "$hook" ]]; then ok; else bad "a clone from before 2.26.0 gets it at its next delegation" "$(cat "$tmp/out")"; fi
hook=$(git rev-parse --git-path hooks/pre-commit); echo '#!/bin/sh' > "$hook"; python3 $s/aes-preflight.py --install > "$tmp/install"
is "a project's own pre-commit stays" "$(cat "$hook")" '#!/bin/sh'; has "and it is said" "$(cat "$tmp/install")" "aes-preflight.py --commit"
git checkout -q -f dev

echo "Ports, colour, notes and messages"
mkdir -p tests/acceptance; echo 'process.env.AES_PORT_5080' > tests/acceptance/p.ts; sed -i.old -E 's/^AES_PORTS=.*/AES_PORTS="5080 5173"/' .claude/aes.env; grep -q '^AES_PORTS=' .claude/aes.env || echo 'AES_PORTS="5080 5173"' >> .claude/aes.env
mkdir -p .aes/locks/servers; echo "pid=$$ branch=x since=$(date +%s)" > .aes/locks/servers/owner
# shellcheck disable=SC2016
ports=$(bash $s/aes-lock.sh servers -- bash -c 'echo $AES_PORT_5080 $AES_PORT_5173' 2>/dev/null)
read -r one two <<< "$ports"
if (( ${one:-0} >= 20000 && ${one:-0} < 32000 && ${two:-0} >= 20000 && ${two:-0} < 32000 && one != two )); then ok; else bad "the second slot's ports are not the system's own" "$ports"; fi
rm -rf .aes/locks/servers
printf '# aes: no-red x\n[ "$CARGO_TERM_COLOR" = never ] && [ -z "$FORCE_COLOR" ] && [ "$NO_COLOR" = 1 ]\n' > specs/US-001/c.verify
if out=$(FORCE_COLOR=1 CARGO_TERM_COLOR=always bash ci/run-verify.sh green . specs/US-001/c.verify 2>&1); then ok; else bad "a check sees the same colours here and in CI" "$out"; fi
for i in US-001:one US-002:two US-003:two; do mkdir -p ".aes/locks/item-${i%%:*}"; echo "pid=$$ since=x session=${i#*:}" > ".aes/locks/item-${i%%:*}/owner"; done
AES_SESSION_ID=one bash $s/aes-note.sh finding "a design" "x" "Friction" "-" > "$tmp/out" 2>&1
if [[ -s .aes/items/US-001/findings-pending.md ]]; then ok; else bad "a note goes to the item its session reserved" "$(cat "$tmp/out")"; fi
if AES_SESSION_ID=two bash $s/aes-note.sh finding "a design" "x" "Friction" "-" > "$tmp/out" 2>&1; then bad "with two of its own, it asks which"; else ok; fi
git branch -f task/US-001/TASK-001 dev; echo x > specs/US-001/TASK-001.md; git add specs; git commit -qm specs; git update-ref refs/remotes/origin/dev HEAD
out=$(python3 $s/aes-task.py check task/US-001/TASK-001 2>&1); has "a branch behind says the command that fixes it" "$out" "bash .claude/scripts/aes-sync.sh task/US-001/TASK-001"

echo "A role with nobody to ask opens the temporary folder's files (the screenshots its contract asks it to look at)"
# shellcheck disable=SC2034
got=$(role=verifier TMPDIR=/tmp/mine/ args=(); eval "$(sed -n '/^openable=/,/^args=/p' "$profile/.claude/scripts/aes-claude.sh")"; printf '%s\n' "${args[@]}")
for w in 'Read(//tmp/**)' 'Edit(//tmp/**)' 'Read(//tmp/mine/**)' 'Read(~/.claude/skills/**)'; do has "the launcher allows $w" "$got" "$w"; done
if [[ $(grep -A2 -- '--allowedTools' <<< "$got") == *'Read('*$'\n--agent' ]]; then ok; else bad "a flag follows the list of tools (it takes the prompt otherwise)" "$got"; fi
check_resume=$(grep -c 'claude_run "$out2" -p --allowedTools "$openable" --resume' "$profile/.claude/scripts/aes-claude.sh"); if [[ $check_resume == 1 ]]; then ok; else bad "the resumed session loses them"; fi

echo "Semgrep where the home cannot be written (Codex's sandbox, 2.26.1)"
semgrep=$tmp/tools/semgrep-$(sed -nE 's/.*AES_SEMGREP_VERSION:=([0-9.]+).*/\1/p' $s/aes-semgrep.sh)/bin; mkdir -p "$semgrep"
cat > "$semgrep/semgrep" <<'F'
#!/usr/bin/env bash
# as the real one: it writes its settings on every run, before anything else
home=$HOME; [[ -d "${XDG_CONFIG_HOME:-}" ]] && home=$XDG_CONFIG_HOME
f=${SEMGREP_SETTINGS_FILE:-$home/.semgrep/settings.yml}
token=$(cat "$f" 2>/dev/null); mkdir -p "$(dirname "$f")" 2>/dev/null; echo "${token:-new}" > "$f" || exit 2
echo log > "${SEMGREP_LOG_FILE:-$home/.semgrep/semgrep.log}" || exit 2
echo "$f ${token:-new}"
F
chmod +x "$semgrep/semgrep"
sem() { XDG_CONFIG_HOME=$xdg AES_SEMGREP_VERSION="" AES_TOOLS_DIR="$tmp/tools" HOME="$tmp/home" TMPDIR="$tmp/t" bash $s/aes-semgrep.sh "$@" 2>&1; }
xdg=""; mkdir -p "$tmp/t" "$tmp/home" "$tmp/xdg"
out=$(sem -- x); is "a home that can be written keeps its settings" "$out" "$tmp/home/.semgrep/settings.yml new"
echo mine > "$tmp/home/.semgrep/settings.yml"; chmod 444 "$tmp/home/.semgrep/"*; chmod 555 "$tmp/home/.semgrep"
if touch "$tmp/home/.semgrep/x" 2>/dev/null; then echo "  - this user writes everywhere: the read-only home is not checked"
else
  out=$(sem -- x); is "read-only: it runs" "$?" 0 "$out"
  has "with settings in a temporary folder" "$out" "$tmp/t/"; has "that start from this user's" "$out" " mine"
  is "and nothing stays" "$(ls "$tmp/t")" ""
  out=$(sem scan HEAD); is "the scan too" "$?" 0 "$out"
fi
chmod -R u+w "$tmp/home"; rm -rf "$tmp/home/.semgrep"; echo x > "$tmp/home/.semgrep"
out=$(sem -- x); is "no folder, and it cannot be created" "$?" 0 "$out"
xdg=$tmp/xdg; out=$(sem -- x); is "the configuration folder this user chose" "$out" "$tmp/xdg/.semgrep/settings.yml new"; xdg=""
out=$(SEMGREP_SETTINGS_FILE="$tmp/own.yml" sem -- x); has "a file you chose is respected" "$out" "$tmp/own.yml"

echo "The servers lock between Codex's sandbox and the rest of the machine (2.26.1)"
sed -i.old -E 's/^AES_PORTS=.*/AES_PORTS=""/' .claude/aes.env   # one slot
lock=.aes/locks/servers; export AES_LOCK_POLL=0.05
try() { AES_LOCK_WAIT=2 bash $s/aes-lock.sh servers -- echo in 2>&1; }
elsewhere() { rm -rf "$lock"; mkdir -p "$lock"; echo "pid=$1 branch=x since=$(date +%s) place=elsewhere" > "$lock/owner"; echo 1 > "$lock/beat"; }
elsewhere 999999; ( n=1; while [[ -d "$lock" ]]; do n=$((n + 1)); echo $n > "$lock/beat"; sleep 0.1; done ) 2>/dev/null & beats=$!
out=$(try); is "a process this place does not see, and its lock beats: held" "$?" 75 "$out"
is "and it stays its owner's" "$(grep -c place=elsewhere "$lock/owner")" 1
has "the hooks see it held" "$(bash -c "source .claude/hooks/lib.sh; servers_lock_holder")" "place=elsewhere"
kill $beats; wait $beats 2>/dev/null
out=$(try); is "it stopped beating: abandoned" "$?" 0 "$out"
elsewhere $$; out=$(try); is "also when its number is, here, somebody else's" "$?" 0 "$out"
elsewhere $$; touch -t 202001010000 "$lock/beat"; is "nor do the hooks take it for held" "$(bash -c "source .claude/hooks/lib.sh; servers_lock_holder")" ""
rm -rf "$lock"; start=$SECONDS
out=$(bash $s/aes-lock.sh servers -- bash -c "cat $lock/owner; sleep 0.3; ls $lock" 2>&1); has "a lock says where it was born" "$out" " place="; has "and beats" "$out" "beat"
if (( SECONDS - start < 4 )) && [[ ! -d "$lock" ]]; then ok; else bad "it ends with its command and leaves nothing" "$((SECONDS - start)) s, $(ls -a "$lock" 2>&1)"; fi
mkdir -p "$lock"; sleep 0 & dead=$!; wait $dead; bash $s/aes-lock.sh servers-x -- sed "s/^pid=[0-9]*/pid=$dead/" .aes/locks/servers-x/owner > "$lock/owner" 2>/dev/null
start=$SECONDS; out=$(AES_LOCK_POLL=3 try); is "from the same place, a dead process is enough" "$?/$((SECONDS - start < 3))" 0/1 "$out"
elsewhere 999999; chmod 555 .aes/locks "$lock"
if touch .aes/locks/x 2>/dev/null; then rm -f .aes/locks/x; echo "  - this user writes everywhere: the read-only locks are not checked"
else out=$(timeout 10 bash $s/aes-lock.sh servers -- echo in 2>&1); is "where the locks cannot be written it says so at once" "$?" 73 "$out"; has "and what to do" "$out" "aes-codex.sh"; fi
chmod -R u+w .aes/locks; rm -rf "$lock"

echo; echo "Tools: $pass passed, $failed failed."; (( failed == 0 ))
