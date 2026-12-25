#!/usr/bin/env bash
# AES — stack_task (05 §14, 2.25.0): the contract requires it, ci/aes-crates.sh finds the crates a change can
# break, and an update gives it to a project that does not have it. Real cargo on a small workspace, no network.
#
# Usage: bash tests/ci/stack-task.sh
set -uo pipefail
aes=$(cd "$(dirname "$0")/../.." && pwd); profile=$aes/profiles/reference/claude-code-subagents
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
check() { local name=$1; shift; if "$@" >"$tmp/check" 2>&1; then ok; else bad "$name" "$(tail -n 12 "$tmp/check")"; fi; }
refuse() { local name=$1 text=$2 out; shift 2; if out=$("$@" 2>&1); then bad "$name: accepted"; elif [[ "$out" == *"$text"* ]]; then ok; else bad "$name: it does not say '$text'" "$out"; fi; }
same() { local name=$1 want=$2 got; shift 2; got=$("$@" 2>&1); if [[ "$got" == "$want" ]]; then ok; else bad "$name: expected '$want'" "$got"; fi; }
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never

git init -qb dev "$tmp/p"; cd "$tmp/p" || exit 1
git config user.name Test; git config user.email test@example.org
cp -r "$profile/ci" .; mkdir -p docs specs .claude migrations
printf '[workspace]\nmembers = ["crates/*"]\nresolver = "2"\n' > Cargo.toml
crate() { # crate <name> <dependency>…
  local name=$1 dep; shift; mkdir -p "crates/$name/src"
  printf '[package]\nname = "%s"\nversion = "0.1.0"\nedition = "2021"\n\n[dependencies]\n' "$name" > "crates/$name/Cargo.toml"
  for dep in "$@"; do printf '%s = { path = "../%s" }\n' "$dep" "$dep" >> "crates/$name/Cargo.toml"; done
}
crate contract; crate store; crate api contract store; crate server api; crate ui contract
printf 'pub fn limit() -> u32 {\n    4\n}\n' > crates/contract/src/lib.rs
echo '// notes' > crates/store/src/extra.rs; echo '// notes' > crates/ui/src/extra.rs
echo 'pub fn save() {}' > crates/store/src/lib.rs
printf 'pub fn max() -> u32 {\n    contract::limit()\n}\n\n#[test]\nfn four() {\n    store::save();\n    assert_eq!(max(), 4);\n}\n' > crates/api/src/lib.rs
printf 'fn main() {\n    println!("{}", api::max());\n}\n' > crates/server/src/main.rs
printf 'pub fn shown() -> u32 {\n    contract::limit()\n}\n' > crates/ui/src/lib.rs
printf 'target/\n' > .gitignore; echo a > docs/a.md; echo 'select 1;' > migrations/1.sql
cargo generate-lockfile -q || { echo "cargo is needed"; exit 1; }
# The adapter of a Rust project before 2.25.0.
python3 - <<'PY'
import re
t = open('ci/stack.sh').read()
start, end = t.index('ECOSYSTEMS=('), t.index("# ---------- end of the project's declaration")
open('ci/stack.sh', 'w').write(t[:start] + '''ECOSYSTEMS=(cargo)
LANGUAGES=(rust sql)
TOOLS=(cargo)
cargo_audit() { true; }
stack_quick() { cargo fmt --all --check; }
stack_validate() {
  echo "validates everything"
  cargo test -q --workspace --locked || return 1
}
''' + t[end:])
PY
git add .; git commit -qm base; git branch base

echo "The contract requires it"
refuse "an adapter without stack_task" "has no stack_task" bash ci/stack-check.sh
check "AES's own adapter has one" bash -c "bash '$profile/ci/stack.sh' functions | grep -qx stack_task"

echo "An update adds it to a Rust project"
check "the migration" bash -c "bash '$aes/scripts/migrations/2.25.0.sh' '$PWD' 2.24.0 2.25.0 | grep '^ok|'"
check "the contract is met" bash ci/stack-check.sh
check "the adapter still parses" bash -n ci/stack.sh
cp ci/stack.sh "$tmp/once"; bash "$aes/scripts/migrations/2.25.0.sh" "$PWD" 2.24.0 2.25.0 >/dev/null
check "twice changes nothing" cmp "$tmp/once" ci/stack.sh
git commit -qam "struct: stack_task"; git branch -f base
mkdir "$tmp/other"; (cd "$tmp/other" && git init -q && mkdir ci && sed 's/^stack_task() {/old_task() {/' "$profile/ci/stack.sh" > ci/stack.sh)
check "another stack: the update stops and says how" bash -c "bash '$aes/scripts/migrations/2.25.0.sh' '$tmp/other' 2.24.0 2.25.0 | grep '^fail|.*stack_task'"

echo "The crates a change can break"
crates() { bash ci/aes-crates.sh base; }
change() { git reset -q --hard base; for f in "$@"; do mkdir -p "$(dirname "$f")"; echo >> "$f"; done; git add -A; git commit -qm x; }
change docs/a.md README.md specs/US-001/plan.md .claude/x.sh; same "documents: none" "" crates
change crates/server/src/main.rs; same "a leaf: itself" "-p server" crates
change crates/store/src/lib.rs; same "what depends on it, through others too" "-p api -p server -p store" crates
change crates/contract/src/lib.rs; same "both sides of a contract" "-p api -p contract -p server -p ui" crates
change crates/ui/src/new.rs docs/a.md; same "a new file" "-p ui" crates
change Cargo.lock; same "the lockfile: everything" "all" crates
change migrations/1.sql crates/ui/src/lib.rs; same "a file of no crate: everything" "all" crates
git reset -q --hard base; git rm -q crates/store/src/extra.rs; git commit -qm x; same "a deleted file" "-p api -p server -p store" crates
git reset -q --hard base; git mv crates/ui/src/extra.rs crates/store/src/moved.rs; git commit -qm x
same "a file moved between crates: both" "-p api -p server -p store -p ui" crates
git reset -q --hard base; same "nothing" "" crates
refuse "a base that does not exist" "nowhere" bash ci/aes-crates.sh nowhere

echo "stack_task runs them"
task() { bash -c 'source ci/stack.sh functions >/dev/null; set -eo pipefail; stack_task base'; }
change docs/a.md; check "documents" task
git reset -q --hard base; sed -i 's/^    4/    5/' crates/contract/src/lib.rs; git commit -qam x
refuse "a contract change that breaks the API" "four" task
change migrations/1.sql
check "a migration: the whole validation" bash -c "$(declare -f task); task 2>&1 | grep 'validates everything'"

echo "A whole update of a Rust project that is on 2.24.0"
version() { sed -i -E "/^\*\*Version:/s/[0-9]+\.[0-9]+\.[0-9]+/$1/" "$2/README.md"; }
mkdir "$tmp/aes"; (cd "$aes" && git ls-files -z -c -o --exclude-standard | xargs -0 cp --parents -t "$tmp/aes" 2>/dev/null)
(
  cd "$tmp/aes" || exit 1; git init -qb main .; git config user.name T; git config user.email t@example.org
  cp "profiles/reference/claude-code-subagents/ci/stack.sh" "$tmp/seed"
  python3 -c "
import re
p='profiles/reference/claude-code-subagents/ci/stack.sh'; t=open(p).read()
i=t.index('\n# What a task'); open(p,'w').write(t[:i]+t[t.index('# ---------- end of the project',i):])"
  version 2.24.0 .; git add -A; git commit -qm old; git tag v2.24.0
  cp "$tmp/seed" profiles/reference/claude-code-subagents/ci/stack.sh; version 2.25.0 .; git commit -qam new; git tag v2.25.0
) || exit 1
export AES_REPO_URL="$tmp/aes" XDG_CACHE_HOME="$tmp/cache" AES_LANG=en
git clone -q "$tmp/aes" "$tmp/old" -b v2.24.0 2>/dev/null
git init -qb dev "$tmp/q"; cd "$tmp/q" || exit 1; git config user.name T; git config user.email t@example.org
echo x > a.txt; git add .; git commit -qm start
bash "$tmp/old/scripts/install-aes.sh" "$tmp/q" >/dev/null 2>&1
cp -r "$tmp/p/crates" "$tmp/p/Cargo.toml" "$tmp/p/Cargo.lock" "$tmp/p/migrations" .; echo target/ >> .gitignore
python3 - <<'PY'
p = 'ci/stack.sh'; t = open(p).read()
i, j = t.index('ECOSYSTEMS=('), t.index("# ---------- end of the project's declaration")
open(p, 'w').write(t[:i] + 'ECOSYSTEMS=(cargo)\nLANGUAGES=(rust sql)\nTOOLS=(cargo)\ncargo_audit() { true; }\nstack_validate() {\n  cargo test -q --workspace --locked || return 1\n}\n' + t[j:])
PY
mkdir -p specs/US-001; printf '| ID | Title | Severity | Status |\n|---|---|---|---|\n| US-001 | a | | Accepted |\n' > docs/backlog.md
printf '#!/usr/bin/env bash\ngrep -q "" .github/workflows/aes.yml && test -x target/debug/server\n' > specs/US-001/US-001-AC-01.verify
printf '#!/usr/bin/env bash\ngrep -q "" .github/workflows/aes.yml && ! grep -q "^stack_task" ci/stack.sh\n' > specs/US-001/US-001-AC-02.verify
printf '#!/usr/bin/env bash\ngrep -q "" .github/workflows/aes.yml && sleep 30\n' > specs/US-001/US-001-AC-03.verify
echo US-001 > specs/regression; git add -A; git commit -qm project
git clone -q --bare . "$tmp/q.git"; git remote add origin "$tmp/q.git"; git fetch -q origin
AES_VERIFY_TIMEOUT=3 bash "$aes/scripts/aes-update.sh" --aes "$tmp/aes" --no-pr --no-agent --force "$tmp/q" > "$tmp/update" 2>&1
new=$(git show chore/aes-2.25.0:ci/stack.sh 2>/dev/null)
# shellcheck disable=SC2016
check "it has the Rust stack_task" grep -q 'aes-crates.sh "$1"' <<< "$new"
# shellcheck disable=SC2016
check "and not the example's of another stack" bash -c '! grep -q "web/" <<< "$1"' _ "$(sed -n '/^stack_task()/,/^}/p' <<< "$new")"
check "only one" test "$(grep -c '^stack_task()' <<< "$new")" = 1
check "a check the update breaks is announced" grep -q 'US-001-AC-02.verify fails on the updated tree' "$tmp/update"
# shellcheck disable=SC2016
check "one that fails without it too is not blamed on it" bash -c '! grep -q "AC-01.verify fails on the updated" "$1" && grep -q "AC-01.verify.*without the update" "$1"' _ "$tmp/update"
check "one with no time to end is not checked, and not blamed" grep -q 'AC-03.verify did not end in 3 s.*not checked here' "$tmp/update"
(( failed == 0 )) || tail -n 60 "$tmp/update"

echo; echo "stack_task: $pass passed, $failed failed."
(( failed == 0 ))
