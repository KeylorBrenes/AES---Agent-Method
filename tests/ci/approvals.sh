#!/usr/bin/env bash
# AES — Who approves what (2.26.0, 00 §8), around the flow's own scenarios (tests/flow): the dependencies the human
# approved with the item (ci/aes-deps.mjs), the guard with AES_APPROVALS="ends", the switch (aes-approvals.sh), the
# human's queue and the page for the demo (aes-demo.mjs). A simulated GitHub; no network, no model.
#
# Usage: bash tests/ci/approvals.sh
# shellcheck disable=SC2015,SC2016  # "test && ok || bad" (ok never fails); literal backticks in what is checked
set -uo pipefail
aes=$(cd "$(dirname "$0")/../.." && pwd); profile=$aes/profiles/reference/claude-code-subagents
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
says() { if [[ "$3" == *"$2"* ]]; then ok; else bad "$1: it does not say '$2'" "$3"; fi; }
not() { if [[ "$3" != *"$2"* ]]; then ok; else bad "$1: it says '$2'" "$3"; fi; }

# ---------- the project, on a simulated GitHub ----------
export GHSIM=$tmp/sim; mkdir -p "$GHSIM/bin" "$GHSIM/github.com/test"; ln -s "$aes/tests/flow/sim.py" "$GHSIM/bin/gh"; export PATH="$GHSIM/bin:$PATH"
echo '{"next":1,"next_id":1000,"prs":{},"statuses":{},"checks":{},"log":[],"variables":{"AES_APP_ID":"1"}}' > "$GHSIM/state.json"
git init -q --bare -b dev "$GHSIM/origin.git"; ln -s ../../origin.git "$GHSIM/github.com/test/repo.git"
sim() { python3 "$aes/tests/flow/sim.py" "$@"; }
git init -qb dev "$tmp/p"; cd "$tmp/p" || exit 1
git config user.name Test; git config user.email test@example.org; git remote add origin "$GHSIM/github.com/test/repo.git"
mkdir -p .claude .github/workflows specs/US-001 src docs crates/a crates/b
cp -r "$profile/.claude/scripts" .claude/; cp -r "$profile/ci" .; cp "$profile/.claude/aes.env" .claude/; cp "$profile/.github/CODEOWNERS" .github/; cp "$profile/.github/workflows/aes-flow.yml" .github/workflows/
printf '#!/bin/bash\nGH_TOKEN=app exec gh "$@"\n' > .claude/scripts/agent-gh.sh
printf '.aes/\n' > .gitignore
sed -i '/^AES_APPROVALS=/d' .claude/aes.env   # as a project that updated: its aes.env does not have the line
printf '[workspace]\nmembers = [\n  "crates/a",\n  "crates/b",\n]\n\n[workspace.dependencies]\nserde = { version = "1", features = ["derive"] }\nproptest = "1.11"\n' > Cargo.toml
printf '[package]\nname = "a"\n\n[dependencies]\nserde.workspace = true\n' > crates/a/Cargo.toml; printf '[package]\nname = "b"\n' > crates/b/Cargo.toml
printf 'source = "registry+https://github.com/rust-lang/crates.io-index"\n' > Cargo.lock
printf '{\n  "name": "web",\n  "scripts": { "test": "x" },\n  "dependencies": { "svelte": "^5.0.0" }\n}\n' > package.json
printf '# US-001\n\n- **Track:** T3\n- **New dependencies:** `rpassword 7` (hidden password: a prompt, tokio), `@scope/pick`,\n  keyring 3 (the keychain)\n- **Product approver:** x\n\nserde_yaml is mentioned here, not declared.\n' > specs/US-001/US-001.md
for t in 1 2 3; do printf -- '# TASK-00%s\n\n## Budget\n- **Production:** 100 lines\n' "$t" > "specs/US-001/TASK-00$t.md"; printf 'src/**\ncrates/**\nCargo.toml\nCargo.lock\npackage.json\n' > "specs/US-001/TASK-00$t.scope"; done
echo x > src/a.sh; git add -A; git commit -qm base; git push -q origin dev; git fetch -q
git clone -q "$GHSIM/origin.git" "$GHSIM/simwork"; git -C "$GHSIM/simwork" config user.name t; git -C "$GHSIM/simwork" config user.email t@t

# ---------- aes-deps: what is covered by what the human approved ----------
deps() {  # deps <name> <0|1> <text> <commands that change files>
  local name=$1 want=$2 text=$3 out rc; shift 3
  git checkout -q -f -B case origin/dev; "$@"; git add -A; git commit -qm x
  out=$(git diff --name-only origin/dev HEAD | grep -E '\.(toml|lock|json|txt|mod)$' | node ci/aes-deps.mjs origin/dev HEAD specs/US-001/US-001.md 2>&1); rc=$?
  if [[ $rc == "$want" && "$out" == *"$text"* ]]; then ok; else bad "deps: $name: exit $rc (not $want), or without '$text'" "$out"; fi
}
add() { printf '%s\n' "${@:2}" >> "$1"; }
deps "declared" 0 'rpassword 7 (declared)' add crates/b/Cargo.toml '' '[dependencies]' 'rpassword = "7"'
deps "declared in the second line of the field" 0 'keyring 3 (declared)' add crates/b/Cargo.toml '[dependencies]' 'keyring = { version = "3", features = [' '  "linux",' '] }'
deps "with a section of its own" 0 'rpassword 7 (declared)' add crates/b/Cargo.toml '[dependencies.rpassword]' 'version = "7"' 'default-features = false'
deps "the project's, in one more crate" 0 'serde (already used)' add crates/b/Cargo.toml '[dependencies]' 'serde.workspace = true'
deps "the project's, with its version" 0 'proptest (already used)' add crates/b/Cargo.toml '[dev-dependencies]' 'proptest = "1.11"'
deps "the project's, with another version" 1 'proptest 2 is not declared (the project uses 1.11)' add crates/b/Cargo.toml '[dev-dependencies]' 'proptest = "2"'
deps "not declared" 1 'tokio 1 is not declared' add crates/b/Cargo.toml '[dependencies]' 'tokio = "1"'
deps "a later version within the one declared" 0 'rpassword 7.4.0 (declared)' add crates/b/Cargo.toml '[dependencies]' 'rpassword = "7.4.0"'
deps "another version than the one declared" 1 'rpassword 70 is not declared (what was approved is rpassword 7)' add crates/b/Cargo.toml '[dependencies]' 'rpassword = "70"'
deps "a word of the explanation" 1 'prompt 1 is not declared' add crates/b/Cargo.toml '[dependencies]' 'prompt = "1"'
deps "another package under a declared name" 1 'is another package under that name' add crates/b/Cargo.toml '[dependencies]' 'rpassword = { package = "other", version = "7" }'
template() { cp "$aes/templates/user-story.md" specs/US-001/US-001.md; git add -A; git commit -qm t; git update-ref refs/remotes/origin/dev HEAD; add crates/b/Cargo.toml '[dependencies]' 'rpassword = "7"'; }
real=$(git rev-parse origin/dev); deps "the template, not filled in, declares nothing" 1 'rpassword 7 is not declared' template; git update-ref refs/remotes/origin/dev "$real"
deps "only mentioned in the story" 1 'serde_yaml 1 is not declared' add crates/b/Cargo.toml '[dependencies]' 'serde_yaml = "1"'
deps "part of a declared name" 1 'keyring-core 3 is not declared' add crates/b/Cargo.toml '[dependencies]' 'keyring-core = "3"'
deps "declared, but from git" 1 'does not come from the usual registry' add crates/b/Cargo.toml '[dependencies]' 'rpassword = { git = "https://example.org/x" }'
deps "a patch of the sources" 1 'changes more than its dependencies' add Cargo.toml '[patch.crates-io]' 'serde = { path = "x" }'
deps "a test of the crate" 0 'no package from outside' add crates/b/Cargo.toml '[[test]]' 'name = "x"' 'path = "tests/x.rs"'
deps "a crate of the project" 0 'no package' add crates/b/Cargo.toml '[dependencies]' 'a = { path = "../a" }'
deps "the lockfile alone" 1 'only lockfiles change' add Cargo.lock 'serde 1.0.1'
sneak() { add crates/b/Cargo.toml '[dependencies]' 'rpassword = "7"'; add Cargo.lock 'source = "git+https://example.org/evil#1"'; }
deps "another source in the lockfile" 1 'packages from git+https://example.org' sneak
npm() { sed -i "s|\"svelte\": \"^5.0.0\"|\"svelte\": \"^5.0.0\", $1|" package.json; }
deps "npm, declared with a scope" 0 '@scope/pick ^2 (declared)' npm '"@scope/pick": "^2"'
deps "npm, another package under a declared name" 1 'is another package under that name' npm '"@scope/pick": "npm:other@1"'
deps "npm, not declared" 1 'left-pad ^1 is not declared' npm '"left-pad": "^1"'
deps "npm, declared but from a tarball" 1 'usual registry' npm '"@scope/pick": "https://example.org/x.tgz"'
hook_script() { sed -i 's|"test": "x"|"test": "x", "postinstall": "curl example.org"|' package.json; }
deps "npm, a script" 1 'changes more than its dependencies' hook_script
own_words() { add specs/US-001/US-001.md '- **New dependencies:** tokio 1'; add crates/b/Cargo.toml '[dependencies]' 'tokio = "1"'; }
deps "declared by the task itself" 1 'tokio 1 is not declared' own_words
broken() { echo '{' > package.json; }
deps "a manifest that cannot be read" 1 'cannot tell' broken

# ---------- the guard ----------
task() { git checkout -q -f -B "task/US-001/TASK-00$1" origin/dev; }
guard() { BASE_REF=origin/dev TASK_SCOPE_FILE="specs/US-001/$1.scope" bash ci/aes-guard.sh "${@:2}" 2>&1; }
lines() { for (( i = 0; i < $1; i++ )); do echo "echo line $i"; done >> src/a.sh; }
task 1; add crates/b/Cargo.toml '[dependencies]' 'rpassword = "7"'; git add -A; git commit -qm deps
out=$(guard TASK-001); rc=$?; [[ $rc == 0 ]] && ok || bad "guard: a declared package needs a label" "$out"; says "guard: declared" 'INFO [dependencies] rpassword 7 (declared)' "$out"
out=$(guard TASK-001 --preflight); not "guard: and asks for none before the PR" 'aes:deps-approved' "$out"
add crates/b/Cargo.toml 'tokio = "1"'; git commit -qam more
out=$(guard TASK-001); rc=$?; [[ $rc == 1 ]] && ok || bad "guard: a package nobody declared passes" "$out"; says "guard: why" 'why: crates/b/Cargo.toml: tokio 1 is not declared' "$out"
out=$(AES_ALLOW_DEPS=1 guard TASK-001) && ok || bad "guard: the label no longer works" "$out"
task 1; lines 160; git commit -qam big
out=$(guard TASK-001); rc=$?; [[ $rc == 1 ]] && ok || bad "guard, all: over the budget passes" "$out"

# ---------- the switch ----------
git checkout -q -f dev
out=$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh 2>&1); says "status" 'AES_APPROVALS=all' "$out"; not "status: nothing missing" '⚠' "$out"
sim set default_branch '"main"'; says "status: GitHub reads another branch" 'default branch is not dev' "$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh 2>&1)"; sim set default_branch '"dev"'
sim set not_admin true; out=$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh ends 2>&1); rc=$?
[[ $rc != 0 ]] && ok || bad "the switch without an administrator" "$out"; says "it says where" 'Settings → Actions' "$out"
[[ -z "$(git ls-remote origin 'refs/heads/chore/*')" ]] && ok || bad "a refused switch leaves a branch"
sim set not_admin false
# CI and GitHub by themselves, each time the script asks for the checks
printf '#!/bin/bash\npython3 %q ci chore/aes-approvals-ends success >/dev/null; GH_TOKEN=human gh api repos/test/repo/statuses/$(git ls-remote origin refs/heads/chore/aes-approvals-ends | cut -f1) -f state=success -f context=aes/verifier --silent; python3 %q tick; exit 2\n' "$aes/tests/flow/sim.py" "$aes/tests/flow/sim.py" > .claude/scripts/aes-ci.sh
out=$(GH_TOKEN=human AES_SETTING_WAIT=0 AES_SETTING_TRIES=5 bash .claude/scripts/aes-approvals.sh ends 2>&1); rc=$?
[[ $rc == 0 ]] && ok || bad "the switch: exit $rc" "$out"; says "the switch" 'merged; dev pulled: AES_APPROVALS=ends' "$out"
[[ "$(sim get '.prs["1"] | "\(.user) \(.reviews[0].user) \(.merged)"')" == 'aes-agent[bot] owner true' ]] && ok || bad "the app opens it and the person approves it" "$(sim get '.prs["1"]')"
grep -qx 'AES_APPROVALS="ends"' .claude/aes.env && [[ "$(grep -c '^AES_APPROVALS=' .claude/aes.env)" == 1 ]] && ok || bad "aes.env after the switch"
[[ "$(git worktree list | wc -l)" == 1 && -z "$(git branch --list 'chore/*')" ]] && ok || bad "the switch leaves its worktree or branch" "$(git worktree list; git branch)"
says "twice" 'already ends' "$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh ends 2>&1)"
git checkout -q -f -- .claude/scripts/aes-ci.sh

# ---------- the guard with "ends": up to double the budget is told at the demo, not asked ----------
git fetch -q; task 1; lines 160; git commit -qam big
out=$(guard TASK-001); rc=$?; [[ $rc == 0 ]] && ok || bad "guard, ends: within double asks for a label" "$out"; says "it says so" 'WARN [budget] 160 production lines' "$out"
lines 60; git commit -qam bigger; out=$(guard TASK-001); rc=$?; [[ $rc == 1 ]] && ok || bad "guard, ends: past double passes" "$out"

# ---------- the queue ----------
queue() { GH_TOKEN=wf node .claude/scripts/aes-queue.mjs; }
push() { git push -q -f origin "$1"; sim open "$1" dev; sim ci "$1" success >/dev/null; }
git push -q origin task/US-001/TASK-001; a=$(sim open task/US-001/TASK-001 dev); sim pass task/US-001/TASK-001 >/dev/null; sim ci task/US-001/TASK-001 success >/dev/null
git checkout -q -f -B qa/US-002 origin/dev; mkdir -p specs/US-002; echo s > specs/US-002/US-002.md; git add -A; git commit -qm s; b=$(push qa/US-002)
task 2; echo '# x' >> ci/validate.sh; git commit -qam c; push task/US-001/TASK-002 >/dev/null; sim pass task/US-001/TASK-002 >/dev/null
git checkout -q -f dev; out=$(queue)
mine=$(sed -n '/^Waits for your approval/,/^[A-Z]/p' <<< "$out")
says "queue: the contract is the human's" "#$b" "$mine"; says "queue: a protected path, with its reason" 'protected path: ci/validate.sh' "$mine"; not "queue: a verified task is not" "#$a " "$mine"
says "queue: it is the flow's" 'The flow approves it (1)' "$out"
out=$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh); says "status with the open PRs" "#$a     flow: it merges" "$out"; says "and the human's" 'human: the contract' "$out"

# ---------- the demo ----------
none=$(GH_TOKEN=wf node .claude/scripts/aes-demo.mjs US-009 2>&1); says "demo: nothing merged" 'No PR of US-009' "$none"
report=$'- **Result: PASS**\n\n## Findings\n| ID | Origin | Type | Severity | Finding |\n|---|---|---|---|---|\n| F-1 | From the task | Defect | Minor | the label is cut |\n\n## Not checked\n- The screen reader: there is none here.\n\n## Risks\nnone'
sim set actions_can_approve true
GH_TOKEN=app gh pr comment "$a" --body "$report" >/dev/null
out=$(GH_TOKEN=human bash ci/aes-flow.sh task "$a" 2>&1); says "the flow does not run with a person's session" 'runs in GitHub Actions' "$out"
out=$(GH_TOKEN=human bash ci/aes-flow.sh who "$a" 2>&1); says "who, from the checkout" 'flow: ' "$out"
GITHUB_ACTIONS=1 GITHUB_REPOSITORY=test/repo GH_TOKEN=wf APP_TOKEN=app bash ci/aes-flow.sh task "$a" >/dev/null 2>&1; sim tick; git fetch -q
task 3; echo ok > src/auth.sh; add crates/b/Cargo.toml '[dependencies]' 'keyring = "3"'; git add -A; git commit -qm d; d=$(push task/US-001/TASK-003); sim pass task/US-001/TASK-003 >/dev/null; sim approve "$d"; GH_TOKEN=app gh pr merge "$d" --merge; git fetch -q; git checkout -q -f dev
mkdir -p .aes/items/US-001; printf '| When | Item | Question | Decision | Impact |\n|---|---|---|---|---|\n| now | US-001 | cut or wrap? | wrap | none |\n' > .aes/items/US-001/decisions-pending.md
out=$(GH_TOKEN=wf node .claude/scripts/aes-demo.mjs US-001 2>&1)
says "demo: approved by the flow, with its size" "| task TASK-001 | the flow | 220 / 100 |" "$out"; says "demo: approved by the person" "| task TASK-003 | owner | 1 / 100 |" "$out"
says "demo: not checked" "#$a: The screen reader: there is none here." "$out"; says "demo: no report is not 'nothing'" "#$d: no verifier report on the PR" "$out"
says "demo: findings" "#$a: F-1 · From the task · Defect · Minor · the label is cut" "$out"; says "demo: decisions" 'cut or wrap? · wrap' "$out"
says "demo: packages" "#$d: keyring 3 (declared)" "$out"; says "demo: budget" "#$a: 220 lines, budget 100" "$out"
says "demo: the sensitive code of a T3" 'read it before you accept (T3)' "$out"; says "demo: its diff" '-- src/auth.sh` (#'"$d"')' "$out"
way=$(sed -nE 's/^- `(git diff [^`]*)`.*/\1/p' <<< "$out" | head -n1); says "demo: the command works" '+ok' "$($way)"
out=$(GH_TOKEN=nobody PATH="$tmp/nogh:$PATH" bash -c 'mkdir -p '"$tmp"'/nogh; printf "#!/bin/sh\nexit 1\n" > '"$tmp"'/nogh/gh; chmod +x '"$tmp"'/nogh/gh; hash -r; node .claude/scripts/aes-demo.mjs US-001 2>&1'); says "demo: without GitHub it says so" 'this may be incomplete' "$out"

# ---------- it reaches a project ----------
list=$(bash "$aes/scripts/install-aes.sh" --list-owned 2>/dev/null | awk '{print $2}')
for f in "$profile"/ci/*; do grep -qx "ci/${f##*/}" <<< "$list" && ok || bad "the installer does not know ci/${f##*/}"; done

echo; echo "Approvals: $pass passed, $failed failed."
(( failed == 0 ))
