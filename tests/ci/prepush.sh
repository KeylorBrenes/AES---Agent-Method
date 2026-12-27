#!/usr/bin/env bash
# AES — What runs where: the quick pre-push, the role's gate, the CI of a change with only documents and a task
# stacked on another. Real git pushes to a local bare remote. No network, no model, and no Docker: here it is a stub
# that fails if the quick mode calls it.
#
# Usage: bash tests/ci/prepush.sh
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
check() { local name=$1; shift; if "$@" >"$tmp/check" 2>&1; then ok; else bad "$name" "$(tail -n 12 "$tmp/check")"; fi; }
refuse() { # refuse <name> <text it must say> <command…>
  local name=$1 text=$2 out; shift 2
  if out=$("$@" 2>&1); then bad "$name: accepted" "$(tail -n 8 <<< "$out")"
  elif [[ "$out" != *"$text"* ]]; then bad "$name: it does not say '$text'" "$(tail -n 12 <<< "$out")"
  else ok; fi
}
says() { local name=$1 text=$2 out; shift 2; out=$("$@" 2>&1); if [[ "$out" == *"$text"* ]]; then ok; else bad "$name: it does not say '$text'" "$(tail -n 12 <<< "$out")"; fi; }

mkdir "$tmp/bin"
printf '#!/bin/sh\necho "act $*" >> "%s/docker-calls"; exit 1\n' "$tmp" > "$tmp/bin/act"
# Looking for what an earlier run left is allowed; starting anything is not.
# shellcheck disable=SC2016  # expanded by the stub, not here
printf '#!/bin/sh\ncase "$1 $2" in "ps "*|"volume ls"|"info "*) exit 0 ;; esac\necho "docker $*" >> "%s/docker-calls"; exit 1\n' "$tmp" > "$tmp/bin/docker"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/opencode"
chmod +x "$tmp"/bin/*
export PATH="$tmp/bin:$PATH"
: > "$tmp/docker-calls"
git init -q --bare -b dev "$tmp/origin.git"
git init -qb dev "$tmp/project"
cd "$tmp/project" || exit 1
git config user.name Test; git config user.email test@example.org
cp -R "$profile/.claude" "$profile/ci" "$profile/.github" .
mkdir -p src specs/US-001 specs/active docs
cat > ci/stack.sh <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
ECOSYSTEMS=()
LANGUAGES=(rust)
TOOLS=(git)
stack_quick() { ! grep -rn unformatted src; }
stack_task() { echo "task $1" >> "$(git rev-parse --git-common-dir)/ran"; ! grep -rn broken src; }
stack_validate() { echo validate >> "$(git rev-parse --git-common-dir)/ran"; ! grep -rn broken src; }
case "${1:-}" in
  validate) stack_validate ;;
  quick) stack_quick ;;
  declared) echo "ecosystems:"; echo "languages: ${LANGUAGES[*]}" ;;
  tools) printf '%s\n' "${TOOLS[@]}" ;;
  functions) declare -F | awk '{ print $3 }' ;;
esac
EOF
printf '.aes/\nnode_modules/\n' > .gitignore
sed -i 's/^#* *AES_WT_DEPS=.*/AES_WT_DEPS=none/' .claude/aes.env; grep -q '^AES_WT_DEPS=none' .claude/aes.env || echo AES_WT_DEPS=none >> .claude/aes.env
printf '# US-001\n' > specs/US-001/US-001.md
printf '| ID | Title | Severity | Status |\n|---|---|---|---|\n| US-001 | a | | Ready |\n' > docs/backlog.md
for t in 1 2; do
  printf '# TASK-00%s\n\n- **Production budget:** 50\n' "$t" > "specs/US-001/TASK-00$t.md"
  echo none > "specs/US-001/TASK-00$t.criteria"
done
echo 'src/a.rs' > specs/US-001/TASK-001.scope
echo 'src/b.rs' > specs/US-001/TASK-002.scope
echo 'fn a() {}' > src/a.rs; echo 'fn b() {}' > src/b.rs; echo 'fn c() {}' > src/c.rs
git add .; git commit -qm base
git remote add origin "$tmp/origin.git"; git push -q origin dev dev:main; git fetch -q origin
s=.claude/scripts
python3 $s/aes-preflight.py --install >/dev/null
edit() { echo "$2" >> "$1"; git commit -qam "feat: $1"; }

echo "The quick pre-push (A1): seconds, no container"
says "quick is the default" quick python3 $s/aes-preflight.py --mode
git switch -qc task/US-001/TASK-001 origin/dev --no-track
edit src/a.rs 'fn a2() {}'
start=$SECONDS
check "a clean task" git push -q origin HEAD
if (( SECONDS - start <= 15 )); then ok; else bad "it took $((SECONDS - start)) s"; fi
edit src/c.rs 'fn c2() {}'
refuse "outside the surface" "src/c.rs" git push -q origin HEAD
check "the refused commit is not on origin" test "$(git ls-remote origin task/US-001/TASK-001 | cut -c1-40)" = "$(git rev-parse HEAD~)"
git reset -q --hard HEAD~
echo '// unformatted' >> src/a.rs
refuse "stack_quick fails: not even committed" "would not build on its own" git commit -qam "feat: a"
git commit -q --no-verify -am "feat: a"
refuse "stack_quick fails" "stack_quick" git push -q origin HEAD
git reset -q --hard HEAD~
printf '{}' > package-lock.json; git add package-lock.json; git commit -qm "chore: lock"
says "without installed packages the quick checks of the stack are CI's" "node_modules" python3 $s/aes-preflight.py
git reset -q --hard HEAD~
edit src/a.rs '// broken'
check "the tests are CI's" git push -q origin HEAD
echo local >> src/b.rs
says "uncommitted work: the stack's quick checks are not of this commit" "uncommitted" python3 $s/aes-preflight.py
git checkout -q -- src/b.rs
git switch -qc chore/CH-001-x origin/dev --no-track; echo a >> docs/backlog.md; git commit -qam "docs: x"
refuse "a route CI would refuse" "goes to dev" python3 $s/aes-preflight.py --target main
printf '\xef\xbb\xbfx\n' > docs/bom.md; git add docs/bom.md; git commit -qm "docs: bom"
refuse "a file with a BOM" "docs/bom.md" git push -q origin HEAD
git reset -q --hard HEAD~
git switch -q dev; echo b >> docs/backlog.md; git commit -qam "docs: y"; git push -q origin dev
git switch -q chore/CH-001-x
refuse "a conflict with dev" "aes-sync.sh chore/CH-001-x" git push -q origin HEAD
git switch -q dev
check "no container was used" test ! -s "$tmp/docker-calls"
git config aes.preflightMode full
says "a machine can ask for the full one" full python3 $s/aes-preflight.py --mode
git config --unset aes.preflightMode
sed -i 's/^AES_PREFLIGHT=.*/AES_PREFLIGHT="full"/' .claude/aes.env
says "and so can the project" full python3 $s/aes-preflight.py --mode
sed -i 's/^AES_PREFLIGHT=.*/AES_PREFLIGHT="fast"/' .claude/aes.env
refuse "an unknown mode" "quick or full" python3 $s/aes-preflight.py --mode
git checkout -q -- .claude/aes.env

echo "The tests come back to the role's gate"
export AES_SESSION_ID=owner
git switch -qc hold; wt=""
gate() { jq -n --arg d "$wt" '{session_id: "owner", agent_type: "programmer", cwd: $d, stop_hook_active: false}' | bash .claude/hooks/subagent-gate.sh; }
start_role() { bash $s/aes-wt.sh delegate "$1" >/dev/null && wt=$(echo '{"session_id":"owner"}' | bash .claude/hooks/worktree-create.sh); }
ran() { cat .git/ran 2>/dev/null; rm -f .git/ran; }
check "delegate" start_role task/US-001/TASK-001
refuse "broken code does not leave the role" "broken" gate
says "it ran the task's tests, not everything" "task origin/dev" ran
sed -i '/broken/d' "$wt/src/a.rs"; git -C "$wt" commit -qam "fix: a"
check "a green task ends" gate
ran >/dev/null
git switch -q dev
adapter() { # adapter <the body of stack_task>: on dev, and in the task
  git switch -q dev; sed -i "s/^stack_task() .*/stack_task() { $1; }/" ci/stack.sh; git commit -qam "struct: stack_task"
  git push -q origin dev 2>/dev/null; git switch -q hold; git -C "$wt" merge -q --no-edit origin/dev
}
adapter 'grep -rn "no such lint" src; echo "tests run"'
check "delegate, a lint that fails first" start_role task/US-001/TASK-001
refuse "a failure before the last command is a failure" "stack_task" gate
adapter 'sleep 20'
start=$SECONDS
AES_GATE_SECONDS=2 refuse "tests that never end do not let the role end untested" "AES_GATE_SECONDS" gate
if (( SECONDS - start <= 12 )); then ok; else bad "the limit was not applied: $((SECONDS - start)) s"; fi
adapter 'true'
check "and once they fit, it ends" gate
git config aes.preflightMode full
check "delegate, full pre-push" start_role task/US-001/TASK-001
check "the gate, full pre-push" gate
check "the full pre-push already runs them" test -z "$(ran)"
git config --unset aes.preflightMode

echo "A task stacked on another (A5)"
graph() { node $s/aes-graph.mjs US-001 --ref overlapping; }
git switch -qc overlapping dev; printf 'src/a.rs\nsrc/b.rs\n' > specs/US-001/TASK-002.scope; git commit -qam "docs: overlap"; git switch -q hold
refuse "two tasks that share a file, not stacked" "stack" graph
bash $s/aes-wt.sh close task/US-001/TASK-001
child=$(bash $s/aes-wt.sh open task/US-001/TASK-002 task/US-001/TASK-001)
(cd "$child" && edit src/b.rs 'fn b2() {}')
check "stacked, they do not block each other" graph
bash $s/aes-wt.sh open task/US-001/TASK-001 >/dev/null; bash $s/aes-wt.sh close task/US-001/TASK-002
check "a stacked task is delegated with its parent open" start_role task/US-001/TASK-002
check "and its role ends" gate
check "a fix of the parent" bash -c "cd '$(bash $s/aes-wt.sh path task/US-001/TASK-001)' && echo '// fix' >> src/a.rs && git commit -qam 'fix: a'"
check "goes into the child" bash $s/aes-wt.sh run task/US-001/TASK-002 -- git merge -q --no-edit task/US-001/TASK-001
bash $s/aes-wt.sh close task/US-001/TASK-001; child=$(bash $s/aes-wt.sh open task/US-001/TASK-002)
says "its base is the other task" "task/US-001/TASK-001" bash $s/aes-base.sh task/US-001/TASK-002
says "it can be pushed before the other is merged" "Depends on" git -C "$child" push -q origin HEAD
check "it is on origin" git ls-remote --exit-code origin task/US-001/TASK-002
(cd "$child" && edit src/c.rs 'fn c3() {}')
refuse "its own changes are still checked" "src/c.rs" git -C "$child" push -q origin HEAD
git -C "$child" reset -q --hard HEAD~
git switch -q dev; git merge -q --no-ff --no-edit task/US-001/TASK-001; git push -q origin dev
says "once merged, the base is dev" "origin/dev" bash $s/aes-base.sh task/US-001/TASK-002
git -C "$child" merge -q --no-edit origin/dev; git -C "$child" commit -q --allow-empty -m "chore: x"
check "and it is pushed as any task" git -C "$child" push -q origin HEAD

echo "The close asks for complete lessons (2.26.0)"
git switch -qc spec/US-001-close origin/dev --no-track
mkdir -p docs/records
printf '# US-001\n\n## Failures\n\n## FL-US-001-1 — 2026-12-26\n- **Symptom:** x\n- **Probable cause:** —\n- **Pattern:** —\n- **Proposed control:** [lint] x\n' > docs/records/US-001.md
git add .; git commit -qm "docs(US-001): close"
refuse "a failure without its cause" "FL-US-001-1: no probable cause" git push -q origin HEAD
sed -i 's/cause:\*\* —/cause:** y/; s/Pattern:\*\* —/Pattern:** a-name/' docs/records/US-001.md; git commit -qam "docs(US-001): cause"
check "complete" git push -q origin HEAD
mkdir -p docs/features
# shellcheck disable=SC2016  # literal Markdown
printf '# Una pantalla\n- **Code:** `no/existe.rs`\n' > docs/features/pantalla.md; git add .; git commit -qm "docs(US-001): card"
refuse "a feature card that points at nothing" "matches no file" git push -q origin HEAD
git rm -q docs/features/pantalla.md; git commit -qm "docs(US-001): without it"
git switch -qc spec/skill-datos origin/dev --no-track; mkdir -p .claude/skills/preparar-datos
printf -- '---\nname: preparar-datos\ndescription: Use it when a test needs a database with data\n---\n## Steps\nrun it\n## Never\nx\n## Proof\nok\n## Origin\n- **Tried:**\n' > .claude/skills/preparar-datos/SKILL.md
git add -f .claude/skills/preparar-datos; git commit -qm "docs: a skill"
refuse "a skill of the project nobody tried" "nobody has tried it whole" git push -q origin HEAD
node $s/aes-learn.mjs tried preparar-datos "verifier sonnet, the data of US-001, fine" > /dev/null; git add -f .claude/skills/preparar-datos; git commit -qm "docs: tried"
check "tried" git push -q origin HEAD
git switch -q dev

says "the quick runs are in the item's metrics" "pre-push quick=" node $s/aes-metrics.mjs US-001

echo "The CI of a change with only documents"
ctx() { EVENT=pull_request HEAD_BRANCH=$1 TARGET=${2:-dev} BASE=origin/dev bash ci/aes-ctx.sh 2>&1 | grep '^docs_only='; }
docs() { # docs <true|false> <name> <branch> <file>…
  local want=$1 name=$2 branch=$3 f; shift 3
  git switch -qc "$branch" origin/dev --no-track
  for f in "$@"; do mkdir -p "$(dirname "$f")"; echo x >> "$f"; done
  git add -A; git commit -qm "docs: x"
  says "$name" "docs_only=$want" ctx "$branch" "${target:-dev}"
  git switch -q dev; git branch -qD "$branch"
}
docs true "a note" chore/CH-002-n docs/notes.md README.md
docs true "a close" spec/US-001-close specs/active/US-001 docs/records/US-001.md docs/backlog.md docs/retrospectives/US-001.md
docs true "a plan" spec/US-002 specs/US-002/US-002.md specs/US-002/plan.md specs/US-002/TASK-001.scope specs/US-002/TASK-001.criteria
docs false "a verification command" spec/US-002 specs/US-002/US-002.md specs/US-002/US-002.verify
docs false "design tokens the code reads" chore/CH-003-t docs/design/tokens/colors.json
docs false "code" chore/CH-003-t docs/notes.md src/a.rs
docs false "a document inside the code" chore/CH-003-t src/README.md
docs false "a workflow" chore/CH-003-t .github/workflows/x.yml
docs false "a qa/ branch always shows RED" qa/US-001 specs/US-001/acceptance-test-plan.md
docs false "a task always goes through the guard" task/US-001/TASK-001x docs/notes.md
target=main docs false "a hotfix" spec/BUG-001 specs/BUG-001/BUG-001.md
echo 'const TEXT: &str = include_str!("../docs/legal.md");' >> src/a.rs; echo 'grep -q x docs/spike.md' > specs/US-001/US-001.verify
echo x > docs/legal.md; echo x > docs/spike.md; git add .; git commit -qm "feat: text"; git push -q origin dev
docs false "a document the code includes" chore/CH-004-l docs/legal.md
docs false "a document a verification command reads" chore/CH-004-l docs/spike.md
git switch -qc chore/CH-005-mv origin/dev --no-track; git mv src/b.rs docs/b.md; git commit -qm "docs: mv"
says "code renamed into a document" "docs_only=false" ctx chore/CH-005-mv
git switch -q dev
says "a push is never only documents" "docs_only=false" bash -c 'EVENT=push TARGET=dev bash ci/aes-ctx.sh'
wf=.github/workflows/aes.yml
slow=$(python3 - "$wf" <<'EOF'
import sys, yaml
for step in yaml.safe_load(open(sys.argv[1]))['jobs']['checks']['steps']:
    text = step.get('run', '') + step.get('uses', '')
    heavy = ('aes-stack', 'stack-check.sh" --tools', 'stack.sh validate', 'npm ci', '/run-verify.sh"', 'playwright test', 'audit.sh')
    if any(word in text for word in heavy) and not any(
            skip in step.get('if', '') for skip in ("docs_only != 'true'", 'steps.pw.outputs.ready', 'steps.stack.outcome',
                                                   'verify_red')):
        print(step['name'])
EOF
)
check "every slow step is skipped: $slow" test -z "$slow"

echo
echo "Pre-push and CI lanes: $pass passed, $failed failed."
(( failed == 0 ))
