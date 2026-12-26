#!/usr/bin/env bash
# AES — The hooks against the commands real roles ran. Each case that failed in a project stays here as it was
# written there. No network, no model.
#
#   allow <name> <role> <command>            the hook lets it through
#   block <name> <role> <command> [<text>]   the hook refuses it (and says <text>)
#
# Every refusal must also give a way out: "Do this instead: …", or that there is none and who decides.
#
# Usage: bash tests/ci/hooks.sh
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
check() { local name=$1; shift; if "$@" >"$tmp/check" 2>&1; then ok; else bad "$name" "$(tail -n 8 "$tmp/check")"; fi; }

# Delegating a task checks that these exist; the roles here never call them.
mkdir "$tmp/bin"; for tool in act opencode; do printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/$tool"; chmod +x "$tmp/bin/$tool"; done
export PATH="$tmp/bin:$PATH"
git init -qb dev "$tmp/project"
cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
cp -r "$profile/.claude" "$profile/ci" .
mkdir -p crates/store/tests tests/acceptance specs/US-003 docs
echo 'fn a() {}' > crates/store/a.rs; echo "fn t() {}" > crates/store/tests/t.rs
echo .aes/ > .gitignore
echo AES_WT_DEPS=none > .claude/aes.env
printf '# TASK-001\n\n- **Production budget:** 4\n' > specs/US-003/TASK-001.md
echo 'crates/**' > specs/US-003/TASK-001.scope
echo 'exit 0' > ci/validate.sh; echo 'exit 0' > ci/stack-check.sh; printf 'stack_task() { true; }\n' > ci/stack.sh
git add .; git commit -qm base
git clone -q --bare . "$tmp/origin.git"; git remote add origin "$tmp/origin.git"; git fetch -q origin
python3 .claude/scripts/aes-preflight.py --install >/dev/null
root=$PWD; hooks=.claude/hooks; s=.claude/scripts

guard() { jq -n --arg r "$1" --arg c "$2" --arg d "$root" '{agent_type: $r, cwd: $d, tool_input: {command: $c}}' | bash "$hooks/bash-guard.sh" 2>&1; }
allow() { local out; if out=$(guard "$2" "$3"); then ok; else bad "$1: refused" "$out"; fi; }
block() {
  local out rc; out=$(guard "$2" "$3"); rc=$?
  if [[ $rc != 2 ]]; then bad "$1: let through"; return; fi
  if [[ -n "${4:-}" && "$out" != *"$4"* ]]; then bad "$1: the refusal does not say '$4'" "$out"; return; fi
  if ! grep -qE 'Do this instead: |no allowed way' <<< "$out"; then bad "$1: the refusal gives no way out" "$out"; return; fi
  ok
}

echo "Each line of a command is a command of its own (Akashic_finance FL-US-003-3)"
allow "remove a tool's leftover, then run a ci/ script" programmer $'rm crates/store/tests/accounts.proptest-regressions\nbash ci/aes-each-commit.sh --now 2>&1 | tail -1 && git commit -qam "test: x"'
allow "edit the code, then run the guard" programmer $'f=crates/store/a.rs\nsed -i "s/a/b/" $f\nBASE_REF=origin/dev bash ci/aes-guard.sh 2>&1 | tail -25'
allow "edit a test, then run it with an AES script" qa $'sed -i "s/a/b/" tests/acceptance/x.spec.ts\nbash .claude/scripts/aes-lock.sh servers -- npm test'
block "a protected file on the second line" programmer $'bash ci/stack-check.sh\nrm ci/validate.sh' "rm ci/validate.sh"
block "a protected file after a continued line" programmer $'rm crates/store/a.rs \\\n  ci/validate.sh'
block "a push on the second line" verifier $'gh pr view 1\ngit push' "git push"
for role in programmer mechanic verifier auditor qa ""; do
  allow "the code map ($role)" "$role" "bash .claude/scripts/aes-map.sh symbol create_account 2>&1 | head -40"
  allow "the code map of a protected file ($role)" "$role" "bash .claude/scripts/aes-map.sh file tests/acceptance/fixture.ts ci/stack.sh"
done
allow "the verifier refutes a finding" verifier "bash .claude/scripts/aes-ocr.sh refute 59176df199d99b48 'Masked hides it' crates/store/a.rs:1-1"
block "who wrote the code does not refute the review" programmer "bash .claude/scripts/aes-ocr.sh refute 59176df199d99b48 'no' crates/store/a.rs:1-1" "verifier"
block "a wait that needs the verifier's own PASS to end" verifier 'gh pr checks 3 --watch --interval 20' "aes-ci.sh"
block "the same, from the orchestrator" "" 'gh pr checks --watch 3' "aes-ci.sh"
allow "the checks, without waiting" verifier 'gh pr checks 3'
allow "one read of CI" verifier $'gh pr view 1\n'
allow "one read of CI, shortened (Akashic_finance, 9 refusals)" verifier 'gh run view 50657960563 --json headSha,jobs 2>&1 | head -60'
allow "one read of CI, filtered" verifier "gh run view 5 --log 2>/dev/null | grep -E 'test result|FAIL' | tail -n 5"
allow "one read of CI, saved outside" verifier 'gh run view 5 --log > /tmp/ci.log 2>&1'
block "a read of CI into a shell" verifier 'gh run view 5 --log | bash' "gh run view"
block "a read of CI, then a write" verifier 'gh pr view 1 | head -5; gh pr merge 1' "gh pr merge"
block "a read of CI into a repository file" verifier 'gh pr diff 1 | head -5 > crates/store/a.rs'
block "undo an edit with checkout" programmer 'git checkout -- crates/store/a.rs' "git restore"
allow "undo an edit with restore" programmer 'git restore crates/store/a.rs'

echo "Reading a protected file, or writing what the role owns, is not a violation"
allow "copy a protected file out" programmer 'cp ci/stack.sh /tmp/stack.sh'
block "copy over a protected file" programmer 'cp /tmp/stack.sh ci/stack.sh && echo ok'
allow "QA adds the RED output to its own plan" qa 'node ci/red-check.mjs /tmp/red.json US-003 0 specs/US-003/US-003.md >> specs/US-003/acceptance-test-plan.md && git status --short'
allow "QA writes a verification command" qa 'printf "exit 0\n" > specs/US-003/BUG-001.verify'
block "QA writes the story" qa 'echo x >> specs/US-003/US-003.md' "specs/US-003/US-003.md"

echo "The verifier: free in its disposable copy, never in the repository (FL-US-003-2)"
allow "edit the copy by absolute path" verifier 'sed -i "s/a/b/" /tmp/copy/crates/store/a.rs'
allow "edit the copy after cd" verifier 'cd /tmp/copy && sed -i "s/a/b/" crates/store/a.rs && rm -f crates/store/tests/x.proptest-regressions'
allow "the mutation script of FL-US-003-2" verifier $'S=/tmp/scratch\ncat > $S/m3.sh <<\'EOF\'\ncd "$S/mut" || exit 1\nm=migrations/1.sql\ncp $m "$S/m.orig"\nsed -i "s/a/b/" $m; touch crates/store/a.rs\nrm -f crates/store/tests/accounts.proptest-regressions\nEOF\nbash $S/m3.sh'
allow "copy a file out" verifier 'cp crates/store/a.rs /tmp/a.rs'
allow "a log outside, stderr dropped" verifier 'cargo test > /tmp/log 2>&1; cat crates/store/a.rs 2>/dev/null'
block "edit the repository" verifier 'sed -i "s/a/b/" crates/store/a.rs' "aes-mutate.py"
block "remove from the repository" verifier 'rm crates/store/a.rs' "aes-mutate.py"
block "write by redirection" verifier 'echo x > crates/store/a.rs' "aes-mutate.py"
block "edit the repository after cd to it" verifier "cd $root && rm crates/store/a.rs" "aes-mutate.py"
block "edit the repository by absolute path" verifier "rm $root/crates/store/a.rs" "aes-mutate.py"
spec=$'python3 .claude/scripts/aes-mutate.py - <<\'EOF\'\n{"test": ["true"], "mutations": [{"name": "m", "file": "crates/store/a.rs", "old": "git push", "new": "a > crates/store"}]}\nEOF'
allow "a mutation's text is data, not a command" verifier "$spec"
run_in_copy() { printf 'python3 .claude/scripts/aes-mutate.py - <<'"'EOF'"'\n{"test": %s, "mutations": [{"name": "m", "file": "crates/store/a.rs", "old": "a", "new": "b"}]}\nEOF' "$1"; }
block "the test command of a mutation is a command (verifier)" verifier "$(run_in_copy "[\"bash\", \"-c\", \"cd $root && git push\"]")" "git push"
block "the test command of a mutation is a command (programmer)" programmer "$(run_in_copy '["git", "reset", "--hard"]')" "git reset"
block "the test command cannot write in the repository" verifier "$(run_in_copy "[\"rm\", \"$root/crates/store/a.rs\"]")" "aes-mutate.py"
block "mutations that cannot be read are not skipped" verifier $'python3 .claude/scripts/aes-mutate.py - <<\'EOF\'\nnot json; git push\nEOF' "git push"
text=$'python3 .claude/scripts/aes-mutate.py - <<\'EOF\'\ntest: true\nmutation: m\nfile: crates/store/a.rs\nold: git push\nnew: a > crates/store\n| test: rm crates/store/a.rs\nEOF'
allow "the same as text" verifier "$text"
block "the test command, as text" verifier "${text/test: true/test: git push}" "git push"
block "a second test command, as text" verifier "${text/test: true/test: true$'\n'test: git push}" "git push"
block "text that is not mutations is not skipped" verifier "${text/mutation: m/git push}" "git push"
block "a command after the text" verifier "$text"$'\nrm crates/store/a.rs' "aes-mutate.py"
block "the repository by absolute path, after cd out of it" verifier "cd /tmp && rm $root/crates/store/a.rs" "rm crates/store/a.rs"
allow "the repository's .aes, after cd out of it" verifier "cd /tmp && cp shot.png $root/.aes/shot.png"
allow "read the repository, after cd out of it" verifier "cd /tmp && cp $root/crates/store/a.rs copy.rs && rm copy.rs"
block "a command after the mutations" verifier "$spec"$'\nrm crates/store/a.rs' "aes-mutate.py"

echo "Other refusals keep working, and each gives a way out"
block "publish" programmer 'git push origin x'
block "skip the git hooks" programmer 'git commit --no-verify -m x'
block "the manual test's tools" programmer 'bash .claude/scripts/aes-probe.sh GET /'
block "the manual test's tools, through a card" programmer 'node .claude/scripts/aes-features.mjs drive cuentas'
block "record a PASS" verifier 'bash .claude/scripts/aes-verified.sh 1 PASS'
block "stash" programmer 'git stash'
block "commit" verifier 'git commit -m x'
block "an inline script on a protected path" programmer "python3 -c \"open('ci/x','w')\""
block "the orchestrator writes code" "" 'echo x > src/a.rs'
block "the orchestrator enters a worktree" "" 'cd .aes/worktrees/x && ls'
edit() { jq -n --arg r "$1" --arg f "$root/$2" --arg d "$root" '{agent_type: $r, cwd: $d, tool_input: {file_path: $f}}' | bash "$hooks/role-guard.sh" 2>&1; }
for c in ":src/a.rs" "qa:src/a.rs" "programmer:ci/x.sh" "programmer:crates/store/a.rs" "verifier:crates/store/a.rs"; do
  out=$(edit "${c%%:*}" "${c#*:}"); rc=$?
  if [[ $rc == 2 ]] && grep -qE 'Do this instead: |no allowed way' <<< "$out"; then ok; else bad "role-guard $c: rc $rc" "$out"; fi
done

echo "A branch's reservation ends with its role (FL-US-003, ST-001, CH-020)"
export AES_SESSION_ID=owner
b=task/US-003/TASK-001; wt=/nonexistent
leases() { python3 "$s/aes-lease.py" list; }
start() { bash "$s/aes-wt.sh" delegate "$b" 2>&1 | tee "$tmp/delegate"; [[ ${PIPESTATUS[0]} == 0 ]] && wt=$(echo '{"session_id":"owner"}' | bash "$hooks/worktree-create.sh"); }
stop() { # stop <role> [<stop_hook_active>] [<session>]
  jq -n --arg r "$1" --argjson a "${2:-false}" --arg i "${3:-owner}" --arg d "$wt" '{session_id: $i, agent_type: $r, cwd: $d, stop_hook_active: $a}' |
    bash "$hooks/subagent-gate.sh" 2>&1 | tee "$tmp/gate"; return "${PIPESTATUS[1]}"; }
git branch "$b"
check "delegate a programmer" start
echo 'fn b() {}' >> "$wt/crates/store/a.rs"; git -C "$wt" commit -qam "feat: b"
check "the programmer finishes" stop programmer
check "its reservation is gone" test "$(leases)" = '{}'
check "resumed after finishing, its gate still knows the branch" stop programmer
check "the next role is delegated with no manual step" start
echo seed > "$wt/crates/store/tests/accounts.proptest-regressions"
if stop programmer >/dev/null; then bad "the gate accepts a dirty tree"; else ok; fi
check "the gate names the file left over" grep -q 'crates/store/tests/accounts.proptest-regressions' "$tmp/gate"
check "the gate says who removes it" grep -q 'rm <path>' "$tmp/gate"
check "stopped by the gate, it keeps its reservation" grep -q '"active"' <(leases)
check "the role ends BLOCKED" stop programmer true
check "BLOCKED frees the reservation too" test "$(leases)" = '{}'
check "its files are kept" test -f "$wt/crates/store/tests/accounts.proptest-regressions"
if start >/dev/null; then bad "delegate over uncommitted work"; else ok; fi
check "delegate says what is uncommitted" grep -q 'accounts.proptest-regressions' "$tmp/delegate"
rm "$wt/crates/store/tests/accounts.proptest-regressions"
check "delegate a verifier" start
check "a verifier ends BLOCKED" stop verifier true
check "its reservation is gone (verifier)" test "$(leases)" = '{}'
check "its clean worktree is closed" test ! -d "$wt"
check "delegate a role that is then interrupted" start
if AES_SESSION_ID=other bash "$s/aes-wt.sh" close "$b" >/dev/null 2>&1; then bad "another session closed it"; else ok; fi
if AES_SESSION_ID=other bash "$s/aes-wt.sh" delegate "$b" >"$tmp/delegate" 2>&1; then bad "another session took it"; else ok; fi
check "closing it by hand frees it" bash "$s/aes-wt.sh" close "$b"
check "no reservation is left" test "$(leases)" = '{}'
bash "$s/aes-wt.sh" delegate "$b" >/dev/null 2>&1
if bash "$s/aes-wt.sh" delegate "$b" >"$tmp/delegate" 2>&1; then bad "delegated twice"; else ok; fi
check "a busy branch: which one, and how to free it" grep -q "aes-lease.py release $b" "$tmp/delegate"
python3 "$s/aes-lease.py" release "$b"

echo "Waiting for a label is not being blocked (TASK-002)"
check "delegate the task over budget" start
seq 1 9 | sed 's/.*/fn f&() {}/' >> "$wt/crates/store/a.rs"; git -C "$wt" commit -qam "feat: many"
check "the gate lets it finish" stop programmer
out=$(cd "$wt" && BASE_REF=origin/dev TASK_SCOPE_FILE=specs/US-003/TASK-001.scope bash ci/aes-guard.sh --preflight 2>&1)
check "the guard gives the figures and says it does not block the role" grep -qE 'PENDING \[aes:budget-approved\] 10 production lines, over the budget of 4 .*not BLOCKED' <<< "$out"
check "CI still fails without the label" bash -c "cd '$wt' && ! BASE_REF=origin/dev TASK_SCOPE_FILE=specs/US-003/TASK-001.scope bash ci/aes-guard.sh"
documented=$(grep -rnE 'TASK_SCOPE_FILE=\S+ bash ci/aes-guard\.sh' "$profile"/{CLAUDE.md,README.md,.claude/agents,.claude/skills} | grep -v -- --preflight)
check "every documented local command defers the labels" test -z "$documented"

echo "The contracts say the same as the hooks"
for f in "$profile"/.claude/agents/{programmer,mechanic,qa,verifier}.md "$profile"/../../../agent-contracts/{programmer,mechanic,qa-test-designer,verifier}.md; do
  check "$f: a refusal with a way out is a correction, not a blocker" grep -q 'Do this instead' "$f"
done
# shellcheck disable=SC2016
check "its mutations have no brace that Claude Code asks about" bash -c '! grep -q "^ *{\"test\"" "$1"' _ "$profile/.claude/agents/verifier.md"
check "the verifier mutates with aes-mutate.py" grep -q 'aes-mutate\.py' "$profile/.claude/agents/verifier.md"
old_rule=$(grep -nE 'refuses something you need, report BLOCKED' "$profile"/.claude/scripts/*.sh)
check "the launchers' prompts say it too" test -z "$old_rule"
check "a reservation of a dead session: how to free it" grep -q 'AES_RUN_ID=.*release' <(AES_SESSION_ID=dead python3 "$s/aes-lease.py" run x/y; AES_SESSION_ID=alive python3 "$s/aes-lease.py" run x/y 2>&1)
over=$(grep -hiE 'budget[^.]*BLOCKED' "$profile/.claude/agents/programmer.md" "$profile/../../../agent-contracts/programmer.md" | grep -v 'not BLOCKED')
check "over budget is not BLOCKED in the contract" test -z "$over"

echo
echo "Hooks: $pass passed, $failed failed."
(( failed == 0 ))
