#!/usr/bin/env bash
# Exercise the installed entry points against real Git history, without provider credentials.
set -euo pipefail
ref=$(cd "$(dirname "$0")/../../profiles/reference/claude-code-subagents" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export AES_TOOLS_DIR="$tmp/tools" PATH="$tmp/bin:$PATH" CALLS="$tmp/calls"
launcher="$AES_TOOLS_DIR/ocr-1.14.4/node_modules/@alibaba-group/open-code-review/bin"
mkdir -p "$launcher" "$tmp/bin" "$tmp/project/.claude/scripts"
cp "$ref"/.claude/scripts/{aes-ocr.sh,aes-base.sh,aes-machine.sh,aes-review.mjs,aes-verified.sh} "$tmp/project/.claude/scripts/"
cat > "$launcher/ocr.js" <<'JS'
const args = process.argv;
if (args.includes('preview')) {
  const from = args[args.indexOf('--from') + 1];
  const names = require('child_process').execFileSync('git',['diff','--name-only',from,'HEAD'],{encoding:'utf8'}).trim().split('\n');
  console.log(JSON.stringify({merge_base:from,reviewable_files:names.filter(n=>n && n!=='.env').map(path=>({path}))}));
} else console.log('fixture rules');
JS
cat > "$tmp/bin/opencode" <<'SH'
#!/usr/bin/env bash
set -eu
[[ "$*" == "run --model deepseek/deepseek-flash --format json" ]]
[[ "$OPENCODE_CONFIG_CONTENT" == *deny* ]]
cat >> "$CALLS"
case "$REPLY" in
  broken) echo invalid; exit 0 ;;
  fail) exit 1 ;;
esac
node -e 'console.log(JSON.stringify({type:"text",part:{text:process.env.REPLY}})); console.log(JSON.stringify({type:"step_finish",part:{reason:"stop",tokens:{input:12,output:4}}}))'
SH
chmod +x "$tmp/bin/opencode"
cd "$tmp/project"
git init -qb dev
git config user.email test@example.org
git config user.name test
git remote add origin https://github.com/example/project.git
git config aes.ocrMode off  # a legacy setting must not disable review
cat > .claude/scripts/agent-gh.sh <<'SH'
if [[ "$*" == *".head.ref"* ]]; then echo task/US-001/TASK-001; exit 0; fi
echo posted >> "$CALLS"
SH
git add .; git commit -qm base
git update-ref refs/remotes/origin/dev HEAD
git switch -qc task/US-001/TASK-001
ocr() { bash .claude/scripts/aes-ocr.sh "$@"; }
verify() { bash .claude/scripts/aes-verified.sh 1 --sha "$(git rev-parse HEAD)"; }
expect() {
  local want=$1 rc=0; shift
  "$@" > "$tmp/output" 2>&1 || rc=$?
  if [[ "$rc" != "$want" ]]; then cat "$tmp/output"; exit 1; fi
}
echo secret-marker > .env
echo initial-marker > a.js
git add .; git commit -qm feature
expect 2 verify
export REPLY='{"findings":[{"path":"a.js","symbol":"a","category":"wrong result","severity":"critical","detail":"bad"}],"resolved":[]}'
critical=$REPLY
expect 1 ocr review
grep -q initial-marker "$CALLS"
if grep -q secret-marker "$CALLS"; then exit 1; fi
id=$(node -p 'JSON.parse(require("fs").readFileSync(".git/aes-reviews/"+require("fs").readdirSync(".git/aes-reviews").find(f=>f.endsWith(".json")))).findings[0].id')
: > "$CALLS"
expect 1 ocr review
expect 1 verify
[[ ! -s $CALLS ]]
git config aes.ocrDismissed "$(git rev-parse HEAD)/$id"
expect 0 verify
grep -q posted "$CALLS"
verified=$(git rev-parse HEAD)
git switch -q dev
bash .claude/scripts/aes-verified.sh 1 --sha "$verified" > "$tmp/result"
git switch -q task/US-001/TASK-001
echo second-marker > b.js
git add .; git commit -qm other
expect 2 verify
export REPLY='{"findings":[],"resolved":[]}'
expect 1 ocr review
grep -q '"recheck": false' "$tmp/output"
grep -q second-marker "$CALLS"
if grep -q initial-marker "$CALLS"; then exit 1; fi
echo fixed > a.js
git commit -qam fix
REPLY=broken expect 2 ocr review
REPLY=fail expect 2 ocr review
expect 2 ocr status
REPLY="{\"findings\":[],\"resolved\":[\"$id\"]}" expect 0 ocr review
expect 0 verify
expect 0 ocr review --full
grep -q 'Full review' "$tmp/output"
git commit -qm rewrite --amend
expect 0 ocr review
grep -q 'Full review' "$tmp/output"
REPLY=$critical
echo regression >> a.js
git commit -qam regression
expect 1 ocr review
grep -q '"regression": true' "$tmp/output"
expect 1 ocr review --full
[[ $(grep -c '"category":' "$tmp/output") == 1 ]]
git config aes.ocrModel another/model
expect 2 ocr status
metrics=$ref/.claude/scripts/aes-metrics.mjs
node "$metrics" US-001 --write > "$tmp/metrics"
grep -q 'full=4 incremental=5 reuse=1 empty=0 errors=2 in/out=84/28 (7/9)' docs/records/US-001.md || { cat "$tmp/metrics"; exit 1; }
if node "$metrics" US-0010 | grep -q 'OCR deepseek'; then exit 1; fi
expect 0 ocr plan origin/dev
if grep -q 'UI first pass' "$tmp/output"; then exit 1; fi
mkdir -p crates/finanzas-ui/src
touch crates/finanzas-ui/src/main.rs
git add crates; git commit -qm ui
expect 0 ocr plan origin/dev
grep -q 'Shift+Tab' "$tmp/output"
# A truncated event must not erase other samples. No patch content belongs in metrics.
if grep -qE 'initial-marker|secret-marker|second-marker' .git/aes-reviews/*.jsonl; then exit 1; fi
echo '{' >> .git/aes-reviews/incomplete.jsonl
node "$metrics" US-001 --write > "$tmp/metrics" 2> "$tmp/warn"
grep -q 'Incomplete AES metric skipped' "$tmp/warn"
test "$(grep -c 'OCR deepseek' docs/records/US-001.md)" = 1
echo 'Local review tests passed'
