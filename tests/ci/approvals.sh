#!/usr/bin/env bash
# AES — Who approves what (2.26.0, 00 §8), around the flow's own scenarios (tests/flow): the dependencies the human
# approved with the item (ci/aes-deps.mjs), the guard with AES_APPROVALS="ends", the switch (aes-approvals.sh), the
# human's queue and the page for the demo (aes-demo.mjs). A simulated GitHub; no network, no model.
#
# Usage: bash tests/ci/approvals.sh
# shellcheck disable=SC2015,SC2016  # "test && ok || bad" (ok never fails); literal backticks in what is checked
set -uo pipefail
# In AES's own CI these say that everything runs in Actions, in AES's repository: here each case says its own.
unset "${!GITHUB_@}" GH_TOKEN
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
  out=$(git diff --name-only origin/dev HEAD | grep -E '\.(toml|lock|json|txt|mod|yaml)$' | node ci/aes-deps.mjs origin/dev HEAD specs/US-001/US-001.md 2>&1); rc=$?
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
# Donations are not an origin (AES's own test repository, #13); a package that does come from elsewhere still is, over ssh too
plock() { printf '{"lockfileVersion":3,"packages":{"":{"name":"web"},"node_modules/pick":{"version":"2.0.0","resolved":"%s","funding":{"url":"https://github.com/sponsors/x"}}}}\n' "$1" > package-lock.json; sed -i 's|"svelte": "^5.0.0"|"svelte": "^5.0.0", "@scope/pick": "^2"|' package.json; }
deps "npm, the author's donations" 0 '@scope/pick ^2 (declared)' plock https://registry.npmjs.org/pick/-/pick-2.0.0.tgz
deps "npm, from another host" 1 'packages from https://evil.example' plock https://evil.example/pick.tgz
deps "npm, from a git over ssh" 1 'packages from git+ssh://git@github.com' plock git+ssh://git@github.com/x/pick.git#1
old() { printf '{"lockfileVersion":1,"dependencies":{"a":{"resolved":"https://registry.npmjs.org/a.tgz","dependencies":{"b":{"resolved":"https://evil.example/b.tgz"}}}}}\n' > package-lock.json; }
deps "npm, an old lockfile, inside another" 1 'packages from https://evil.example' old
yarn() { printf 'pick@^2:\n  version "2.0.0"\n  resolved "https://evil.example/pick.tgz#1"\n' > yarn.lock; }
deps "yarn, from another host" 1 'packages from https://evil.example' yarn
php() { printf '{"packages":[{"name":"a/b","source":{"type":"git","url":"https://github.com/a/b.git"},"dist":{"url":"https://api.github.com/repos/a/b/zipball/1"},"funding":[{"url":"https://github.com/a"}]}]}\n' > composer.lock; }
deps "composer, its usual place" 1 'only lockfiles change' php
not "composer, neither its git nor its donations" 'packages from' "$(printf 'composer.lock\n' | node ci/aes-deps.mjs origin/dev HEAD specs/US-001/US-001.md 2>&1)"
uv() { printf '[[package]]\nname = "x"\nversion = "1"\nsource = { git = "https://evil.example/x?rev=1#2" }\n' > uv.lock; }
deps "uv, from a git" 1 'packages from https://evil.example' uv
pnpm() { printf "packages:\n  pick@https://evil.example/x:\n    resolution: {tarball: https://evil.example/x}\n" > pnpm-lock.yaml; }
deps "pnpm, from a tarball" 1 'packages from https://evil.example' pnpm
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
# The app's token works in any public repository to read; it is installed only on some (the 2.26.0 test repository)
reaches() { bash .claude/scripts/gh-app-token.sh --reaches "$@" 2>&1; }
says "without the app's data nobody says no" 'AES_APP_ID is missing' "$(HOME=$tmp XDG_CONFIG_HOME=$tmp reaches)"
export AES_APP_ID=1 AES_APP_INSTALLATION_ID=77 AES_APP_PRIVATE_KEY=$tmp/key.pem AES_TOKEN_CACHE_DIR=$tmp/tok; : > "$AES_APP_PRIVATE_KEY"; mkdir -p "$AES_TOKEN_CACHE_DIR"
printf '{"token":"app","expires_at":"2099-01-01T00:00:00Z","permissions":{}}\n' > "$AES_TOKEN_CACHE_DIR/token-77.json"
reaches >/dev/null && ok || bad "the app is installed and it says no" "$(reaches)"
out=$(reaches test/other); [[ $? == 4 ]] && ok || bad "another repository: not 4" "$out"; says "it says where to click" 'settings/installations/77 → Repository access → add other' "$out"
sim set installed '["test/other"]'; says "status: the app is not installed here" 'app is not installed on test/repo' "$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh 2>&1)"
out=$(GH_TOKEN=human bash .claude/scripts/aes-approvals.sh ends 2>&1) && bad "the switch without the app on the repository" "$out" || ok
sim set installed '["test/repo"]'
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

# ---------- the guard with "ends": over the budget the programmer reviews it, nobody is asked ----------
git fetch -q; task 1; lines 160; git commit -qam big
out=$(guard TASK-001); rc=$?; [[ $rc == 1 ]] && ok || bad "budget: over it, and nobody reviewed it" "$out"; says "budget: what to do" 'Budget-Review: TASK-001:' "$out"; not "budget: no label" 'aes:budget-approved' "$out"
out=$(guard TASK-001 --preflight); rc=$?; [[ $rc == 1 ]] && ok || bad "budget: the role ends without the review" "$out"
review() { git commit -q --allow-empty "$@"; }
review -m 'refactor: less' -m 'Budget-Review: TASK-001: ok'; guard TASK-001 >/dev/null && bad "budget: a review that says nothing" || ok
review -m 'refactor: less' -m 'Budget-Review: TASK-002: the parser and its errors are all needed'; guard TASK-001 >/dev/null && bad "budget: another task's review" || ok
review -m 'refactor: less' -m 'Budget-Review: TASK-0011: the parser and its errors are all needed'; guard TASK-001 >/dev/null && bad "budget: a review of TASK-0011" || ok
sed -i '$d' src/a.sh; sed -i '$d' src/a.sh; review -am 'refactor: less' -m $'Budget-Review: TASK-001: two repeated lines went; the parser\nand its errors are all needed' -m 'Co-Authored-By: x <x@example.org>'
out=$(guard TASK-001); rc=$?; [[ $rc == 0 ]] && ok || bad "budget: reviewed, and it still stops" "$out"; says "budget: counted here" 'reviewed by the programmer (160 before, 158 after)' "$out"; says "budget: its reason" 'the parser and its errors' "$out"
says "budget: for the verifier" $'160\t158\tTASK-001' "$(BASE_REF=origin/dev TASK_SCOPE_FILE=specs/US-001/TASK-001.scope bash ci/aes-guard.sh --review)"
lines 10; git commit -qam fix; guard TASK-001 >/dev/null && ok || bad "budget: a small fix asks for another review"
lines 52; git commit -qam bigger; out=$(guard TASK-001); rc=$?; [[ $rc == 1 ]] && ok || bad "budget: it grew after the review" "$out"; says "budget: by how much" '62 more than in the last Budget-Review (158)' "$out"
review -m 'refactor: nothing left' -m 'Budget-Review: TASK-001: the second half is the export, every line of it is used'
out=$(guard TASK-001); rc=$?; [[ $rc == 0 ]] && ok || bad "budget: past double, reviewed" "$out"; says "budget: past double, the split" 'More than double' "$out"

# ---------- the packages: looked up, not asked (recorded answers, no network) ----------
export AES_VET_ANSWERS=$tmp/answers.json AES_VET_NOW=2026-06-01
node - > "$AES_VET_ANSWERS" <<'JS'
const a = {}, p = (sys, name, versions, licenses = ['MIT']) => {   // version → days old, or [days, extra]
  a[`systems/${sys}/packages/${encodeURIComponent(name)}`] = { versions: Object.entries(versions).map(([v, d]) => { const [old, more] = [d].flat(); return { versionKey: { version: v }, publishedAt: new Date(Date.parse('2026-06-01') - old * 864e5).toISOString(), isDeprecated: false, ...more }; }) };
  for (const x of a[`systems/${sys}/packages/${encodeURIComponent(name)}`].versions) a[`systems/${sys}/packages/${encodeURIComponent(name)}/versions/${encodeURIComponent(x.versionKey.version)}`] = { ...x, licenses };
};
const v = (id, name, severity, fixed, more = {}, kind) => { a[`vulns/${id}`] = { id, summary: `${id} in ${name}`, affected: [{ package: { name }, database_specific: kind ? { informational: kind } : {}, ranges: [{ events: [{ introduced: '0' }, ...(fixed ? [{ fixed }] : [])] }] }], ...(severity && { database_specific: { severity } }), ...more }; };
p('cargo', 'tokio', { '1.0.0': 900, '1.1.0': 100, '1.2.0': 2 });
p('cargo', 'rpassword', { '7.4.0': 400, '7.5.0': 30, '7.6.0': 1 }); v('GHSA-r', 'rpassword', 'LOW', '7.5.0'); a['rpassword@7.4.0'] = ['GHSA-r'];
p('cargo', 'inner', { '0.1.0': 400, '0.1.1': 300, '0.1.2': 200, '0.1.3': 1 }); v('GHSA-h', 'inner', 'HIGH', '0.1.1', { aliases: ['CVE-1'] }); v('RUSTSEC-h', 'inner', null, '0.1.1', { aliases: ['CVE-1'] }); a['inner@0.1.0'] = ['RUSTSEC-h', 'GHSA-h'];
v('GHSA-m', 'inner', 'MODERATE', '0.1.2'); a['inner@0.1.1'] = ['GHSA-m'];
p('cargo', 'payload', { '1.0.0': 1 }); p('cargo', 'paged', { '1.0.0': 900 }); v('GHSA-p', 'paged', 'HIGH'); a['paged@1.0.0'] = ['more']; a['paged@1.0.0#'] = ['GHSA-p'];
p('cargo', 'dos', { '1.0.0': 900 }); v('GHSA-d', 'dos', 'LOW', null, { summary: 'Denial of service via malicious input' }); a['dos@1.0.0'] = ['GHSA-d'];
p('cargo', 'old', { '1.0.0': 900 }); v('RUSTSEC-u', 'old', null, null, {}, 'unmaintained'); a['old@1.0.0'] = ['RUSTSEC-u'];
p('cargo', 'evil', { '1.0.0': 900, '1.0.1': 300 }); v('MAL-1', 'evil'); a['evil@1.0.1'] = ['MAL-1'];
p('cargo', 'sly', { '1.0.0': 900 }); v('MAL-2', 'sly', 'LOW'); a['sly@1.0.0'] = ['MAL-2'];
p('cargo', 'gone', { '1.0.0': [900, { isDeprecated: true, deprecatedReason: 'yanked' }], '1.0.1': 800 });
p('cargo', 'newborn', { '1.0.0': 20 }); p('cargo', 'copyleft', { '1.0.0': 900 }, ['GPL-3.0-only']); p('cargo', 'dual', { '1.0.0': 900 }, ['GPL-3.0-only OR MIT']);
p('cargo', 'hotfix', { '1.0.0': 900, '1.0.1': 1 }); v('GHSA-f', 'hotfix', 'HIGH', '1.0.1'); a['hotfix@1.0.0'] = ['GHSA-f'];
p('cargo', 'back', { '1.0.0': 900 }); v('GHSA-w', 'back', 'HIGH', null, { withdrawn: '2026-01-01' }); a['back@1.0.0'] = ['GHSA-w'];
p('cargo', 'proptest', { '1.11.0': 400, '2.0.0': 300 });
p('npm', 'left', { '1.0.0': 900 }); p('npm', '@scope/pick', { '2.0.0': 900 }); p('npm', 'inner-js', { '3.0.0': 900 });
p('pypi', 'typing-extensions', { '4.0.0': 900 }); p('go', 'example.org/x/y', { 'v1.2.3': 900 }); p('nuget', 'acme.json', { '1.0.0': 900 }); p('rubygems', 'rake', { '13.0.0': 900 });
console.log(JSON.stringify(a));
JS
lock() { for x in "$@"; do printf '\n[[package]]\nname = "%s"\nversion = "%s"\nsource = "registry+https://github.com/rust-lang/crates.io-index"\n' "${x%@*}" "${x#*@}"; done >> Cargo.lock; }
vet() {  # vet <name> <exit> <text> <commands that change files>: the guard, as CI runs it
  local name=$1 want=$2 text=$3 out rc; shift 3
  task 1; "$@"; git add -A; git commit -qm x; out=$(guard TASK-001); rc=$?
  if [[ $rc == "$want" && "$out" == *"$text"* ]]; then ok; else bad "packages: $name: exit $rc (not $want), or without '$text'" "$out"; fi
}
crate() { printf '[dependencies]\n%s = "%s"\n' "$1" "${2%%.*}" >> crates/b/Cargo.toml; lock "$1@$2" "${@:3}"; }
vet "nobody declared it, and it is fine" 0 'INFO [dependencies] 2 new versions, nothing against them; asked for: tokio 1.1.0.' crate tokio 1.1.0 inner@0.1.2
vet "too new" 1 'tokio 1.2.0: 1.1.0 has nothing against it: cargo update tokio@1.2.0 --precise 1.1.0' crate tokio 1.2.0
vet "declared, with a vulnerability" 1 'rpassword 7.4.0: GHSA-r low: GHSA-r in rpassword (fixed in 7.5.0)' crate rpassword 7.4.0
vet "declared, fixed" 0 'asked for: rpassword 7.5.0' crate rpassword 7.5.0
vet "an indirect one, high under two names" 1 'inner 0.1.0 (indirect): RUSTSEC-h/GHSA-h high' crate tokio 1.1.0 inner@0.1.0
vet "an indirect one, moderate: said" 0 'WARN [dependencies] note: inner 0.1.1 (indirect): GHSA-m moderate' crate tokio 1.1.0 inner@0.1.1
vet "only the lockfile" 1 'inner 0.1.3 (indirect): released 1 days ago: at least 3' lock inner@0.1.3
vet "abandoned: said" 0 'note: old 1.0.0: RUSTSEC-u unmaintained' crate old 1.0.0
vet "malicious" 1 'evil 1.0.1: MAL-1 MALICIOUS' crate evil 1.0.1
vet "malicious, an indirect one" 1 'evil 1.0.1 (indirect): MAL-1 MALICIOUS' crate tokio 1.1.0 evil@1.0.1
vet "malicious, an indirect one somebody called low" 1 'sly 1.0.0 (indirect): MAL-2 MALICIOUS' crate tokio 1.1.0 sly@1.0.0
vet "withdrawn by its author" 1 'gone 1.0.0: withdrawn or deprecated: yanked' crate gone 1.0.0
vet "not in the registry" 1 "ghost 1.0.0: it is not in the registry's public data" crate ghost 1.0.0
vet "a package that has just been born" 1 'the package itself is 20 days old' crate newborn 1.0.0
vet "a licence that binds" 1 'copyleft 1.0.0: licence: GPL-3.0-only' crate copyleft 1.0.0
vet "one that offers another licence" 0 'asked for: dual 1.0.0' crate dual 1.0.0
vet "the fix is younger than the limit" 0 'every older one has something against it' crate hotfix 1.0.1
vet "an advisory they took back" 0 'asked for: back 1.0.0' crate back 1.0.0
vet "another version of what the project uses" 0 'asked for: proptest 2.0.0' crate proptest 2.0.0
unused() { lock inner@0.1.2; sed -i '/^proptest/a tokio = "1"' Cargo.toml; }
vet "the workspace keeps it, but no crate takes it" 0 'no crate takes it, so it does not come in' unused
taken() { unused; add crates/b/Cargo.toml '[dependencies]' 'tokio.workspace = true'; }
vet "the workspace keeps it, a crate takes it, and the lockfile was left behind" 1 'Commit the lockfile with it' taken
behind() { lock inner@0.1.2; add crates/b/Cargo.toml '[dependencies]' 'tokio = "1"'; }
vet "the lockfile was left behind" 1 'tokio 1: no lockfile says which version comes in. Commit the lockfile with it.' behind
older() { lock proptest@1.11.0; add crates/b/Cargo.toml '[dependencies]' 'proptest = "2"'; }
vet "the lockfile still has the version before" 1 'proptest 2: the lockfile still has 1.11.0' older
vet "an indirect one born yesterday, with no other version" 1 'payload 1.0.0 (indirect): released 1 days ago' crate tokio 1.1.0 payload@1.0.0
vet "a direct one born yesterday" 1 'payload 1.0.0: released 1 days ago' crate payload 1.0.0
vet "declared, and released yesterday" 1 'rpassword 7.6.0: 7.5.0 has nothing against it' crate rpassword 7.6.0
vet "an answer in pages" 1 'paged 1.0.0 (indirect): GHSA-p high' crate tokio 1.1.0 paged@1.0.0
vet "a bug that something malicious can use is not malware" 0 'note: dos 1.0.0 (indirect): GHSA-d low' crate tokio 1.1.0 dos@1.0.0
vet "from a repository: the human" 1 'the human decides: crates/b/Cargo.toml: tokio does not come from the usual registry' add crates/b/Cargo.toml '[dependencies]' 'tokio = { git = "https://github.com/x/tokio" }'
gitlock() { crate tokio 1.1.0; printf '\n[[package]]\nname = "fork"\nversion = "1.0.0"\nsource = "git+https://github.com/x/fork#abc"\n' >> Cargo.lock; }
vet "an indirect one from a repository: the human" 1 'the human decides: fork 1.0.0 does not come from the usual registry' gitlock
npm_() { sed -i 's/"svelte": "^5.0.0"/"svelte": "^5.0.0", "left": "^1.0.0", "@scope\/pick": "^2.0.0"/' package.json
  echo '{"lockfileVersion":3,"packages":{"":{},"node_modules/left":{"version":"1.0.0","resolved":"https://registry.npmjs.org/left/-/left-1.0.0.tgz"},"node_modules/left/node_modules/inner-js":{"version":"3.0.0"},"node_modules/@scope/pick":{"version":"2.0.0","resolved":"https://registry.npmjs.org/x.tgz"},"node_modules/mine":{"resolved":"packages/mine","link":true}}}' > package-lock.json; }
for t in 1 2 3; do :; done; git checkout -q -f -B scope origin/dev; printf 'package-lock.json\npnpm-lock.yaml\nyarn.lock\nrequirements.txt\ngo.*\n*.csproj\npackages.lock.json\nGemfile*\nuv.lock\n' >> specs/US-001/TASK-001.scope; git commit -qam scope; git push -q origin HEAD:dev; git fetch -q
vet "npm" 0 '3 new versions, nothing against them; asked for: @scope/pick 2.0.0, left 1.0.0' npm_
pnpm_() { npm_; rm package-lock.json; printf "lockfileVersion: '9.0'\n\nimporters:\n\n  .:\n    dependencies:\n      left:\n        version: 1.0.0\n\npackages:\n\n  '@scope/pick@2.0.0':\n    resolution: {integrity: x}\n\n  left@1.0.0:\n    resolution: {integrity: x}\n\nsnapshots:\n\n  left@1.0.0: {}\n" > pnpm-lock.yaml; }
vet "pnpm" 0 '2 new versions, nothing against them; asked for: @scope/pick 2.0.0, left 1.0.0' pnpm_
yarn_() { npm_; rm package-lock.json; printf '# yarn lockfile v1\n\n\n"@scope/pick@^2.0.0":\n  version "2.0.0"\n  resolved "https://registry.yarnpkg.com/@scope/pick/-/pick-2.0.0.tgz#x"\n\nleft@^1.0.0:\n  version "1.0.0"\n  resolved "https://registry.yarnpkg.com/left/-/left-1.0.0.tgz#x"\n' > yarn.lock; }
vet "yarn" 0 '2 new versions, nothing against them; asked for: @scope/pick 2.0.0, left 1.0.0' yarn_
berry() { npm_; rm package-lock.json; printf '__metadata:\n  version: 8\n\n"@scope/pick@npm:^2.0.0":\n  version: 2.0.0\n  resolution: "@scope/pick@npm:2.0.0"\n\n"left@npm:^1.0.0":\n  version: 1.0.0\n  resolution: "left@npm:1.0.0"\n\n"web@workspace:.":\n  version: 0.0.0-use.local\n  resolution: "web@workspace:."\n' > yarn.lock; }
vet "yarn berry" 0 '2 new versions, nothing against them; asked for: @scope/pick 2.0.0, left 1.0.0' berry
vet "python, the exact version" 0 'asked for: typing_extensions 4.0.0' add requirements.txt 'typing_extensions==4.0.0'
vet "python, no exact version" 1 'no lockfile says which version comes in' add requirements.txt 'typing_extensions>=4'
go_() { printf 'module x\n\nrequire example.org/x/y v1.2.3\n' > go.mod; printf 'example.org/x/y v1.2.3 h1:a=\nexample.org/x/y v1.2.3/go.mod h1:b=\n' > go.sum; }
vet "go" 0 '1 new version, nothing against it; asked for: example.org/x/y v1.2.3' go_
vet "nuget" 0 'asked for: Acme.Json 1.0.0' add x.csproj '<Project>' '<PackageReference Include="Acme.Json" Version="1.0.0" />' '</Project>'
gem_() { printf 'gem "rake"\n' > Gemfile; printf 'GEM\n  remote: https://rubygems.org/\n  specs:\n    rake (13.0.0)\n\nDEPENDENCIES\n  rake\n' > Gemfile.lock; }
vet "ruby" 0 'asked for: rake 13.0.0' gem_
uv_() { printf '[project]\n' > pyproject.toml; add uv.lock '[[package]]' 'name = "typing-extensions"' 'version = "4.0.0"' 'source = { registry = "https://pypi.org/simple" }'; }
vet "a file this cannot read: the human" 1 'this cannot tell what it changes' uv_
# Without an answer nothing passes, and the role is not stopped for it.
echo '{"down":1}' > "$tmp/down.json"; task 1; crate tokio 1.1.0; git add -A; git commit -qm x
out=$(AES_VET_ANSWERS=$tmp/down.json guard TASK-001); rc=$?; [[ $rc == 1 ]] && ok || bad "packages: no answer, and it passes" "$out"; says "packages: no answer" 'could not be looked up' "$out"
out=$(AES_VET_ANSWERS=$tmp/down.json guard TASK-001 --preflight); rc=$?; [[ $rc == 0 ]] && ok || bad "packages: no network stops the role" "$out"; says "packages: it says who does" 'CI looks them up' "$out"
out=$(AES_ALLOW_DEPS=1 AES_VET_ANSWERS=$tmp/down.json guard TASK-001) && ok || bad "packages: the human's label no longer works" "$out"
out=$(node ci/aes-vet.mjs --look cargo:rpassword@7.4.0 cargo:tokio 2>&1); rc=$?; [[ $rc == 1 ]] && ok || bad "--look: exit $rc" "$out"; says "--look: another version" 'the newest one with nothing against it: 7.5.0' "$out"; says "--look: picks one" '· tokio 1.1.0 (cargo)' "$out"

# ---------- the queue ----------
task 1; lines 220; review -am big -m 'Budget-Review: TASK-001: the export, every line of it is used'
queue() { GH_TOKEN=wf node .claude/scripts/aes-queue.mjs; }
push() { git push -q -f origin "$1"; sim open "$1" dev; sim ci "$1" success >/dev/null; }
git push -q origin task/US-001/TASK-001; a=$(sim open task/US-001/TASK-001 dev); sim pass task/US-001/TASK-001 >/dev/null; sim ci task/US-001/TASK-001 success >/dev/null
git checkout -q -f -B qa/US-002 origin/dev; mkdir -p specs/US-002; echo s > specs/US-002/US-002.md; git add -A; git commit -qm s; b=$(push qa/US-002)
task 2; echo '# x' >> ci/validate.sh; git commit -qam c; push task/US-001/TASK-002 >/dev/null; sim pass task/US-001/TASK-002 >/dev/null
git checkout -q -f dev; git reset -q --hard origin/dev; out=$(queue)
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
task 3; echo ok > src/auth.sh; add crates/b/Cargo.toml '[dependencies]' 'keyring = "3"' 'tokio = "1"'; git add -A; git commit -qm d; d=$(push task/US-001/TASK-003); GH_TOKEN=app gh pr edit "$d" --body $'| Package | For | Found |\n|---|---|---|\n| `tokio@1.1.0` | the timer | nothing: https://example.org |'; sim pass task/US-001/TASK-003 >/dev/null; sim approve "$d"; GH_TOKEN=app gh pr merge "$d" --merge; git fetch -q; git checkout -q -f dev
mkdir -p .aes/items/US-001; printf '| When | Item | Question | Decision | Impact |\n|---|---|---|---|---|\n| now | US-001 | cut or wrap? | wrap | none |\n' > .aes/items/US-001/decisions-pending.md
out=$(GH_TOKEN=wf node .claude/scripts/aes-demo.mjs US-001 2>&1)
says "demo: approved by the flow, with its size" "| task TASK-001 | the flow | 220 / 100 |" "$out"; says "demo: approved by the person" "| task TASK-003 | owner | 1 / 100 |" "$out"
says "demo: not checked" "#$a: The screen reader: there is none here." "$out"; says "demo: no report is not 'nothing'" "#$d: no verifier report on the PR" "$out"
says "demo: findings" "#$a: F-1 · From the task · Defect · Minor · the label is cut" "$out"; says "demo: decisions" 'cut or wrap? · wrap' "$out"
says "demo: packages" "#$d: keyring 3 (declared)" "$out"; says "demo: budget, and why" "#$a: 220 lines, budget 100. TASK-001: the export, every line of it is used" "$out"
says "demo: a package the contract did not have" "#$d: tokio@1.1.0 · the timer · nothing: https://example.org (not in the contract)" "$out"
says "demo: the sensitive code of a T3" 'read it before you accept (T3)' "$out"; says "demo: its diff" '-- src/auth.sh` (#'"$d"')' "$out"
way=$(sed -nE 's/^- `(git diff [^`]*)`.*/\1/p' <<< "$out" | head -n1); says "demo: the command works" '+ok' "$($way)"
out=$(GH_TOKEN=nobody PATH="$tmp/nogh:$PATH" bash -c 'mkdir -p '"$tmp"'/nogh; printf "#!/bin/sh\nexit 1\n" > '"$tmp"'/nogh/gh; chmod +x '"$tmp"'/nogh/gh; hash -r; node .claude/scripts/aes-demo.mjs US-001 2>&1'); says "demo: without GitHub it says so" 'this may be incomplete' "$out"

# ---------- it reaches a project ----------
list=$(bash "$aes/scripts/install-aes.sh" --list-owned 2>/dev/null | awk '{print $2}')
for f in "$profile"/ci/*; do grep -qx "ci/${f##*/}" <<< "$list" && ok || bad "the installer does not know ci/${f##*/}"; done

echo; echo "Approvals: $pass passed, $failed failed."
(( failed == 0 ))
