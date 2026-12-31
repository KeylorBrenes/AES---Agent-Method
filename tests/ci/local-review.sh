#!/usr/bin/env bash
# Exercise the installed entry points against real Git history, without provider credentials.
set -euo pipefail
ref=$(cd "$(dirname "$0")/../../profiles/reference/claude-code-subagents" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export AES_TOOLS_DIR="$tmp/tools" PATH="$tmp/bin:$PATH" CALLS="$tmp/calls" tmp
launcher="$AES_TOOLS_DIR/ocr-1.14.4/node_modules/@alibaba-group/open-code-review/bin"
mkdir -p "$launcher" "$tmp/bin" "$tmp/project/.claude/scripts"
cp "$ref"/.claude/scripts/{aes-ocr.sh,aes-base.sh,aes-machine.sh,aes-review.mjs,aes-verified.sh,aes-proof.mjs} "$tmp/project/.claude/scripts/"
cat > "$launcher/ocr.js" <<'JS'
const args = process.argv;
if (args.includes('preview')) {
  const from = args[args.indexOf('--from') + 1];
  const names = require('child_process').execFileSync('git',['diff','--name-only',from,args[args.indexOf('--to') + 1]],{encoding:'utf8'}).trim().split('\n');
  console.log(JSON.stringify({merge_base:from,reviewable_files:names.filter(n=>n && n!=='.env').map(path=>({path}))}));
} else console.log('fixture rules');
JS
cat > "$tmp/bin/opencode" <<'SH'
#!/usr/bin/env bash
set -eu
[[ "$*" == "run --model deepseek/deepseek-flash --format json" ]]
[[ "$OPENCODE_CONFIG_CONTENT" == *deny* ]]
cat >> "$CALLS"
echo call >> "$tmp/count"
sleep "${SLOW:-0}"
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
printf '%s\n' "- Result: **PASS**" "- **Not checked:** nothing" > "$tmp/report.md"
verify() { bash .claude/scripts/aes-verified.sh 1 --sha "$(git rev-parse HEAD)" --report "$tmp/report.md"; }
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
bash .claude/scripts/aes-verified.sh 1 --sha "$verified" --report "$tmp/report.md" > "$tmp/result"
if grep -q "Report published" "$tmp/result"; then exit 1; fi   # the same report is not posted twice
expect 1 bash .claude/scripts/aes-verified.sh 1 --sha "$verified"   # a PASS without its report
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

# A refuted finding stays refuted while the code its refutation quotes is there (2.25.0). Before, a review that
# started over (dev merged in) asked for the same refutation again (Akashic_finance US-003, 59176df199d99b48).
git config --unset aes.ocrModel
git switch -q dev; git switch -qc task/US-001/TASK-002
printf 'struct Account {\n  last4: Masked,\n}\n\nfn other() {}\n' > c.rs
printf 'impl Debug for Masked {\n  hidden\n}\n' > masked.rs
git add .; git commit -qm account
finding() { printf '{"findings":[{"path":"c.rs","symbol":"Account","category":"last4 in debug","severity":"%s","detail":"prints it"}],"resolved":[]}' "$1"; }
none='{"findings":[],"resolved":[]}'
REPLY=$(finding medium) expect 0 ocr review
grep -q '"recheck": true' "$tmp/output"
id=$(grep -o '"id": "[0-9a-f]*"' "$tmp/output" | cut -d'"' -f4)
expect 2 ocr refute "$id" "Masked hides it"                       # no evidence
expect 2 ocr refute "$id" "Masked hides it" masked.rs:1-3         # nothing of the file the finding is about
expect 2 ocr refute "$id" "Masked hides it" c.rs:40-41            # lines that do not exist
expect 2 ocr refute "$id" "" c.rs:1-3
expect 2 ocr refute 0000000000000000 "Masked hides it" c.rs:1-3
expect 0 ocr refute "$id" "Masked hides it" c.rs:1-3 masked.rs:1-3
: > "$CALLS"
expect 0 ocr status
grep -q "refuted $id c.rs Account: Masked hides it" "$tmp/output"
if grep -q '"recheck"' "$tmp/output"; then cat "$tmp/output"; exit 1; fi
sed -i '1i // moved down' c.rs; echo 'fn more() {}' >> c.rs; git commit -qam "unrelated change in the same file"
REPLY=$none expect 0 ocr review
grep -q "refuted $id" "$tmp/output"
grep -q 'Masked hides it' "$CALLS"                                # the model knows it, whatever name it would use
REPLY=$(finding medium) expect 0 ocr review --full
grep -q "refuted $id" "$tmp/output"
if grep -q '"recheck"' "$tmp/output"; then cat "$tmp/output"; exit 1; fi
REPLY=$(finding critical) expect 1 ocr review --full              # worse than what was refuted
grep -q '"recheck": true' "$tmp/output"
expect 2 ocr refute "$id" "Masked hides it" c.rs:1-3
grep -q 'human' "$tmp/output"                                     # a critical is not an agent's to clear
git switch -q dev; git switch -qc task/US-001/TASK-003 task/US-001/TASK-002
REPLY=$(finding high) expect 0 ocr review
expect 0 ocr refute "$id" "Masked hides it" c.rs:2-4 masked.rs:1-3
sed -i 's/hidden/shown/' masked.rs; git commit -qam "the evidence changes, the finding's file does not"
REPLY=$none expect 0 ocr review
grep -q '"recheck": true' "$tmp/output"
grep -q '"refutedBefore": "Masked hides it"' "$tmp/output"

# The orchestrator starts the review with the PR, from its own checkout, and the verifier collects it (2.26.0).
# Before, the verifier started it after CI and slept blindly for up to 4 minutes; a second call stopped with an error.
git switch -qc task/US-001/TASK-004 dev
echo unseen-marker > .env; echo 'new code' > d.js; git add .; git commit -qm four
git switch -q dev
: > "$tmp/count"; : > "$CALLS"
SLOW=3 REPLY=$(finding high | sed 's/c\.rs/d.js/') ocr review --branch task/US-001/TASK-004 > "$tmp/first" 2>&1 &
first=$!
for _ in {1..50}; do [[ -s $tmp/count ]] && break; sleep 0.1; done
git worktree add -q "$tmp/wt" task/US-001/TASK-004
( cd "$tmp/wt"; REPLY=fail expect 0 ocr review )                  # it would fail if it asked the model again
wait "$first"
grep -q 'waiting for it' "$tmp/output"
grep -q 'Saved review' "$tmp/output"
grep -q '"path": "d.js"' "$tmp/output"
[[ $(wc -l < "$tmp/count") == 1 ]]
grep -q '"unseen":\["\.env"\]' "$CALLS"                           # told that it changes, not what it says
if grep -q unseen-marker "$CALLS"; then exit 1; fi
[[ -z $(find .git/aes-reviews -name '*.lock') ]]
( cd "$tmp/wt"; expect 0 ocr status )
# A review killed halfway does not block the next one, with its pid or, from before 2.26.0, without it.
lock=$(grep -l '"branch": "task/US-001/TASK-004"' .git/aes-reviews/*.json).lock
sleep 0 & dead=$!; wait "$dead"
mkdir "$lock"; echo "$dead" > "$lock/pid"
( cd "$tmp/wt"; expect 0 ocr status )
mkdir "$lock"; touch -d '1 hour ago' "$lock"
( cd "$tmp/wt"; expect 0 ocr status )
mkdir "$lock"; echo "$$" > "$lock/pid"; touch -d '1 hour ago' "$lock"   # after a restart the pid is another program's
( cd "$tmp/wt"; expect 0 ocr status )
mkdir "$lock"; printf '%s\nelsewhere' "$dead" > "$lock/pid"   # from Codex's sandbox a live one looks dead (2.26.1)
( sleep 1; rm -r "$lock" ) &
( cd "$tmp/wt"; expect 0 ocr status ); wait
grep -q 'Another review of this branch is running' "$tmp/output"
# A branch that changes the review rules is reviewed with its own, in its worktree; and one that does not exist, no.
( cd "$tmp/wt"; mkdir .opencodereview; echo '{}' > .opencodereview/rule.json; git add .; git commit -qm rules )
expect 2 ocr review --branch task/US-001/TASK-004
grep -q 'its own worktree' "$tmp/output"
expect 2 ocr review --branch task/US-001/TASK-099
expect 2 ocr review --branch
echo 'Local review tests passed'
