#!/usr/bin/env bash
# AES — The code map (aes-map.sh, 2.25.0) with the real Graphify, and the outline of Rust code.
# The first run installs the fixed version of Graphify in this machine's AES cache (network). No model.
#
# Usage: bash tests/ci/map.sh
# shellcheck disable=SC2016
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
check() { local name=$1; shift; if "$@" >"$tmp/check" 2>&1; then ok; else bad "$name" "$(tail -n 12 "$tmp/check")"; fi; }
has() { local name=$1 text=$2; shift 2; out=$("$@" 2>&1); if [[ "$out" == *"$text"* ]]; then ok; else bad "$name: it does not say '$text'" "$out"; fi; }
hasnt() { local name=$1 text=$2; shift 2; out=$("$@" 2>&1); if [[ "$out" != *"$text"* ]]; then ok; else bad "$name: it says '$text'" "$out"; fi; }

git init -qb dev "$tmp/p"; cd "$tmp/p" || exit 1
git config user.name Test; git config user.email test@example.org
mkdir -p .claude docs crates/store/src crates/api/src web/src
cp -r "$profile/.claude/scripts" .claude/; echo '.aes/' > .gitignore
cat > crates/store/src/lib.rs <<'EOF'
pub struct Database {
    url: String,
}

/// What can go wrong.
pub enum CreateError {
    Taken,
}

pub const LIMIT: usize = 4;

impl Database {
    pub async fn create_account(
        &self,
        alias: &str,
        limit: usize,
    ) -> Result<u32, CreateError> {
        check(alias);
        Ok(1)
    }

    fn private_helper(&self) {}
}

pub trait Store {
    fn save(&self) -> bool;
}

impl Store for Database {
    fn save(&self) -> bool {
        true
    }
}

fn check(_alias: &str) {}

pub(crate) unsafe fn raw() {}

#[macro_export]
macro_rules! money {
    () => {};
}

#[cfg(test)]
mod tests {
    pub fn only_in_tests() {}

    #[test]
    fn creates() {}
}
EOF
cat > crates/api/src/lib.rs <<'EOF'
use store::Database;

pub async fn register(database: &Database) {
    let _ = database.create_account("a", 4).await;
}
EOF
echo 'export function showAccount(id: number) { return id; }' > web/src/account.ts
echo 'Call `create_account` once.' > docs/notes.md
git add .; git commit -qm base
map() { bash .claude/scripts/aes-map.sh "$@"; }
outline() { bash .claude/scripts/aes-outline.sh HEAD crates; }

echo "The outline of Rust code"
has "a signature on several lines, joined" 'pub async fn create_account(&self, alias: &str, limit: usize) -> Result<u32, CreateError>' outline
has "the type of its methods" 'impl Database' outline
has "a trait implementation" 'impl Store for Database' outline
has "a trait's functions" 'fn save(&self) -> bool' outline
has "a constant" 'pub const LIMIT: usize' outline
has "visible in the crate" 'pub(crate) unsafe fn raw()' outline
has "a macro" 'macro_rules! money' outline
hasnt "what is private" 'private_helper' outline
hasnt "the tests" 'only_in_tests' outline
mkdir -p zz; echo 'const hidden = 1' > zz/a.ts; echo 'export const shown = 1' > zz/b.ts; git add zz; git commit -qm zz
check "a file without signatures does not end the list" bash -c 'bash .claude/scripts/aes-outline.sh HEAD zz | grep -q "export const shown"'
check "a long one is cut without failing" bash -c 'AES_OUTLINE_MAX=8 bash .claude/scripts/aes-outline.sh HEAD . > "$1"' _ "$tmp/cut"
check "and says so" grep -q 'more lines' "$tmp/cut"

echo "The map"
check "it installs the fixed version" map install
has "a file: its symbols with their lines" 'l.13' map file crates/store/src/lib.rs
has "with their signatures" 'pub async fn create_account(&self, alias: &str, limit: usize) -> Result<u32, CreateError>' map file crates/store/src/lib.rs
has "private ones too" 'fn check(_alias: &str)' map file crates/store/src/lib.rs
hasnt "not the body" 'Ok(1)' map file crates/store/src/lib.rs
has "a symbol: where it is" 'crates/store/src/lib.rs:13' map symbol create_account
has "who calls it, though the graph does not know (Akashic_finance)" 'crates/api/src/lib.rs' map symbol create_account
has "from which function" 'l.4 in register()' map symbol create_account
hasnt "documents are not uses" 'docs/notes.md' map symbol create_account
has "another language" 'web/src/account.ts:1' map symbol showAccount
has "a name nobody has" 'Nothing is called nowhere_at_all' map symbol nowhere_at_all
has "words" 'crates/store/src/lib.rs:13' map find create account
has "words of a file's name" 'web/src/account.ts' map find account
check "the tree stays clean" test -z "$(git status --porcelain)"

echo "It is always up to date"
sed -i 's/create_account/open_account/' crates/store/src/lib.rs
has "an uncommitted change" 'crates/store/src/lib.rs:13' map symbol open_account
hasnt "what is gone is gone" 'crates/store/src/lib.rs:13' map symbol create_account
echo 'pub fn brand_new() {}' > crates/api/src/new.rs
has "a new file" 'crates/api/src/new.rs:1' map symbol brand_new
git worktree add -q "$tmp/wt" -b other HEAD
has "a worktree has its own" 'crates/store/src/lib.rs:13' bash -c "cd '$tmp/wt' && bash .claude/scripts/aes-map.sh symbol create_account"
git worktree remove "$tmp/wt"; check "which goes with it" bash -c '! ls .git/worktrees/wt 2>/dev/null'
map symbol open_account >/dev/null & map symbol brand_new >/dev/null & map file crates/api/src/lib.rs >/dev/null & wait
has "several at once" 'crates/api/src/new.rs:1' map symbol brand_new
mkdir .git/aes-map/lock; touch -d '10 minutes ago' .git/aes-map/lock; echo 'pub fn later() {}' >> crates/api/src/new.rs
has "after a run that was killed" 'crates/api/src/new.rs:2' map symbol later

echo "Without Graphify it still answers, and says so"
without() { AES_TOOLS_DIR="$tmp/none" AES_MAP_INSTALL=0 bash .claude/scripts/aes-map.sh "$@"; }
has "it says so" 'aes-map.sh install' without symbol open_account
has "by text" 'crates/store/src/lib.rs' without symbol open_account
has "a file" 'create_account' without file crates/store/src/lib.rs
has "each query is counted" '"command":"symbol"' cat .git/aes-map-uses/dev.jsonl
has "and it is in the item's metrics" 'code map=' bash -c 'git switch -qc task/US-001/TASK-001 -f; bash .claude/scripts/aes-map.sh file crates/store/src/lib.rs >/dev/null; mkdir -p docs/records; node .claude/scripts/aes-metrics.mjs US-001'

echo "It never stops a task"
# A headless programmer ended BLOCKED because Claude Code refused the map (sandbox of 2.25.0): it is an aid.
for role in programmer verifier mechanic auditor; do
  has "$role goes on without it" 'is never a reason for `BLOCKED`' cat "$profile/.claude/agents/$role.md"
done

echo; echo "Code map: $pass passed, $failed failed."
(( failed == 0 ))
