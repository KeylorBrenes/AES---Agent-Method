#!/usr/bin/env bash
# AES — A sandbox for the project's CI (aes.yml and the scripts it runs), against a simulated GitHub (tests/flow/sim.py)
# and a fake Open Code Review. Each scenario builds a throwaway project from the reference profile, opens a task's PR
# and runs the CI steps as aes.yml runs them. No network, no model, no tokens: it takes seconds.
#
# Two kinds of scenario:
#   scenario  what AES does today and must keep doing (it must pass);
#   pending   a fix that is proposed and not made yet (it must fail, and it says which check still fails). Write
#             it first; the PR that makes the fix turns it into `scenario`. A pending one that passes fails the
#             suite, so nobody forgets to move it.
#
# The fake OCR: a fake `npm` first on PATH "installs" a stub ocr.js that writes a canned review.json and appends one
# line per call to $SIM/ocr-calls, so a scenario can assert whether the model was called. FAKE_OCR picks the review
# (clean | critical | failed | empty) and FAKE_OCR_RC its exit code.
#
# Each run of ocr-review.sh gets a fresh RUNNER_TEMP, as each CI run gets a fresh runner: what survives between runs
# is only the simulated GitHub (the PR's comments and labels) and $SIM/ocr-cache, exported as AES_OCR_CACHE (what an
# actions/cache step would restore). A cache that lives only in RUNNER_TEMP would pass locally and miss in CI.
#
# Usage: bash tests/ci/run.sh [scenario-name-filter]
#        KEEP=1 bash tests/ci/run.sh <filter>   keeps each scenario's world and prints where (to look around by hand)
set -uo pipefail
AES=$(cd "$(dirname "$0")/../.." && pwd)
PROFILE=$AES/profiles/reference/claude-code-subagents
SIMPY=$AES/tests/flow/sim.py
WORKFLOW=$PROFILE/.github/workflows/aes.yml
filter=${1:-}
pass=0; failed=0; xfail=0; failures=()

# ---------- the world ----------
setup() {
  SIM=$(mktemp -d); export GHSIM=$SIM
  mkdir -p "$SIM/bin" "$SIM/ocr-cache"; ln -s "$SIMPY" "$SIM/bin/gh"; chmod +x "$SIMPY"
  echo '{"next":1,"next_id":1000,"prs":{},"statuses":{},"checks":{},"log":[]}' > "$SIM/state.json"
  : > "$SIM/ocr-calls"
  fake_ocr
  git init -q --bare -b dev "$SIM/origin.git"
  local seed=$SIM/seed
  git init -q -b dev "$seed"
  mkdir -p "$seed/.claude" "$seed/specs/US-001" "$seed/src"
  cp "$PROFILE/.claude/aes.env" "$seed/.claude/aes.env"; cp -R "$PROFILE/.claude/scripts" "$seed/.claude/scripts"
  printf '# US-001\n\nAs a user I want a so that b.\n' > "$seed/specs/US-001/US-001.md"
  printf '# TASK-001\n\nGoal: change src/a.txt.\n' > "$seed/specs/US-001/TASK-001.md"
  seq 1 20 | sed 's/^/a /' > "$seed/src/a.txt"; seq 1 20 | sed 's/^/b /' > "$seed/src/b.txt"
  git -C "$seed" add -A && git -C "$seed" -c user.name=t -c user.email=t@t commit -qm "seed"
  git -C "$seed" push -q "$SIM/origin.git" dev 2>/dev/null
  git clone -q "$SIM/origin.git" "$SIM/simwork"; git clone -q "$SIM/origin.git" "$SIM/dev"
  for d in simwork dev; do git -C "$SIM/$d" config user.name t; git -C "$SIM/$d" config user.email t@t; done
  export PATH="$SIM/bin:$PATH"
  LOGMARK=0; CALLMARK=0
}
teardown() {
  if [[ ${KEEP:-0} == 1 ]]; then echo "    (kept: $SIM)"; else rm -rf "$SIM"; fi
}
sim() { python3 "$SIMPY" "$@"; }

fake_ocr() {
  cat > "$SIM/bin/npm" <<'EOF'
#!/usr/bin/env bash
# fake npm: only `npm install --prefix <dir> … @alibaba-group/open-code-review@<v>`; it installs the stub ocr.js
prefix=""; while (( $# )); do [[ $1 == --prefix ]] && { prefix=$2; shift; }; shift; done
[[ -n $prefix && ${FAKE_NPM_FAIL:-0} != 1 ]] || exit 1
d=$prefix/node_modules/@alibaba-group/open-code-review/bin; mkdir -p "$d"; cp "$GHSIM/ocr.js" "$d/ocr.js"
EOF
  chmod +x "$SIM/bin/npm"
  cat > "$SIM/ocr.js" <<'EOF'
// fake ocr: `ocr review --from <sha> --to HEAD --output <file> [--background-file <file>] …`
const fs = require('fs'), a = process.argv.slice(2);
const get = (k) => { const i = a.indexOf(k); return i < 0 ? '' : a[i + 1]; };
const bg = get('--background-file');
const bglen = bg ? [...fs.readFileSync(bg, 'utf8')].length : 0;
fs.appendFileSync(process.env.GHSIM + '/ocr-calls', `review from=${get('--from').slice(0, 7)} bg=${bglen}\n`);
const mode = process.env.FAKE_OCR || 'clean';
const run = { status: 'completed', llm: { provider: 'fake', model: 'fake' }, summary: { files_reviewed: 1 }, comments: [] };
if (mode === 'critical') run.comments = [{ severity: 'critical', category: 'security', path: 'src/a.txt', start_line: 1,
  content: 'The query is built from user input (SQL injection).' }];
if (mode === 'critical-build') run.comments = [{ severity: 'critical', category: 'correctness', path: 'src/a.txt', start_line: 1,
  content: 'This does not compile: E0716, a temporary value dropped while borrowed.' }];
if (mode === 'critical-both') run.comments = [
  { severity: 'critical', category: 'correctness', path: 'src/a.txt', start_line: 1, content: 'This code will not compile.' },
  { severity: 'critical', category: 'security', path: 'src/a.txt', start_line: 2, content: 'Secrets are logged in plain text.' }];
if (mode === 'failed') run.status = 'failed';
if (mode !== 'empty') fs.writeFileSync(get('--output'), JSON.stringify(run));
process.exit(Number(process.env.FAKE_OCR_RC || 0));
EOF
}

# branch <name> [<file>=<content-op>]…: from dev; ops: "+text" appends a line, "=text" replaces, "@N:text" sets line N
branch() {
  local name=$1 kv f op; shift
  git -C "$SIM/dev" fetch -q origin
  if git -C "$SIM/dev" rev-parse -q --verify "origin/$name" >/dev/null; then git -C "$SIM/dev" checkout -q -f -B "$name" "origin/$name"
  else git -C "$SIM/dev" checkout -q -f -B "$name" origin/dev; fi
  for kv in "$@"; do
    f=${kv%%=*}; op=${kv#*=}; mkdir -p "$(dirname "$SIM/dev/$f")"
    case $op in
      +*) printf '%s\n' "${op:1}" >> "$SIM/dev/$f" ;;
      @*) local ln=${op:1}; ln=${ln%%:*}; sed -i "${ln}s/.*/${op#*:}/" "$SIM/dev/$f" ;;
      *)  printf '%s\n' "$op" > "$SIM/dev/$f" ;;
    esac
  done
  git -C "$SIM/dev" add -A && git -C "$SIM/dev" commit -qm "change $name" && git -C "$SIM/dev" push -q -f origin "$name"
}
# bring dev into a branch (what aes-sync.sh does)
sync_branch() { git -C "$SIM/dev" fetch -q origin && git -C "$SIM/dev" checkout -q -f -B "$1" "origin/$1" && git -C "$SIM/dev" merge -q --no-edit origin/dev && git -C "$SIM/dev" push -q origin "$1"; }
# a task's PR: task/US-001/TASK-001 with a change to src/a.txt
task_pr() { branch task/US-001/TASK-001 "src/a.txt=@1:a changed"; PR=$(sim open task/US-001/TASK-001 dev app); }

# ocr [VAR=value…] [--key]: one CI run of the "Second review" step of aes.yml, on a fresh runner and a fresh checkout of the head
ocr() {
  local runner a vars=() args=(); runner=$(mktemp -d "$SIM/runner.XXXX")
  for a in "$@"; do if [[ $a == *=* ]]; then vars+=("$a"); else args+=("$a"); fi; done
  git clone -q "$SIM/origin.git" "$runner/repo"
  git -C "$runner/repo" checkout -q --detach "origin/task/US-001/TASK-001"
  ( cd "$runner/repo" && env AES_BASE=origin/dev ITEM=US-001 TASK=TASK-001 RUNNER_TEMP="$runner" \
      AES_OCR_CACHE="$SIM/ocr-cache" OCR_LLM_TOKEN=t OCR_LLM_MODEL=m OCR_LLM_URL=http://fake OCR_LLM_PROTOCOL=openai \
      GH_TOKEN=wf REPO=test/repo PR="$PR" DISMISSED=0 AES_LANG=en GITHUB_STEP_SUMMARY= "${vars[@]}" \
      bash "$PROFILE/ci/ocr-review.sh" "${args[@]}" ) > "$SIM/last.out" 2>&1
  RC=$?
  cat "$SIM/last.out" >> "$SIM/all.out"
}

# wait_ci [aes-ci.sh options]: the orchestrator waits for the PR's CI (.claude/scripts/aes-ci.sh), in a checkout whose
# origin looks like GitHub's (aes-ci.sh reads the repository from it; it never fetches here)
wait_ci() {
  [[ -d $SIM/orch ]] || { git clone -q "$SIM/origin.git" "$SIM/orch"; git -C "$SIM/orch" remote set-url origin https://github.com/test/repo.git; }
  ( cd "$SIM/orch" && env GITHUB_ACTIONS=1 GH_TOKEN=wf bash .claude/scripts/aes-ci.sh "$PR" --interval 0 "$@" ) > "$SIM/last.out" 2>&1
  RC=$?
}

# ---------- assertions ----------
mark() { LOGMARK=$(sim get '.log | length'); CALLMARK=$(wc -l < "$SIM/ocr-calls"); }
since() { sim get ".log[$LOGMARK:][]"; }
calls() { echo $(( $(wc -l < "$SIM/ocr-calls") - CALLMARK )); }    # calls to the model since the mark
check() {  # check <description> <command…>
  local d=$1; shift
  if "$@"; then return 0; fi
  CASE_FAIL=1
  if [[ ${QUIET:-0} == 1 ]]; then FIRST_FAIL=${FIRST_FAIL:-$d}; return 0; fi
  echo "    ✗ $d"
  echo "      model calls since mark: $(calls)"
  echo "      log since mark:"; since | sed 's/^/        /'
  [[ -f $SIM/last.out ]] && echo "      last ocr-review.sh output:" && sed 's/^/        /' "$SIM/last.out" | tail -n 15
}
rc_is() { [[ $RC == "$1" ]]; }
has() { grep -qE "$1" <<< "$(since)"; }
between() { (( $1 >= $2 && $1 <= $3 )); }
out_has() { grep -qE "$1" "$SIM/last.out"; }
ocr_comments() { sim get "[.prs[\"$PR\"].comments[] | select(.body | startswith(\"<!-- aes-ocr-review -->\"))] | length"; }
ocr_comment_has() { grep -qE "$1" <<< "$(sim get ".prs[\"$PR\"].comments[] | select(.body | startswith(\"<!-- aes-ocr-review -->\")) | .body")"; }
# wf <python expression over `w` (aes.yml, parsed) and `steps` (the step names of the job that builds and tests)>
wf() { python3 - "$WORKFLOW" "$1" <<'EOF'
import sys, yaml
w = yaml.safe_load(open(sys.argv[1]))
on = w.get("on", w.get(True))           # YAML 1.1 reads the key `on` as True
def job_of(prefix):
    return next((j for j, d in w["jobs"].items() for s in d.get("steps", []) if s.get("name", "").startswith(prefix)), None)
def job_steps(job):
    return [s.get("name", "") for s in w["jobs"][job].get("steps", [])] if job else []
def needs(job):
    n = w["jobs"][job].get("needs", [])
    return [n] if isinstance(n, str) else n
steps = job_steps(job_of("Build, lint and tests"))     # the job of the build and the tests
def idx(prefix):
    return next((i for i, s in enumerate(steps) if s.startswith(prefix)), -1)
sys.exit(0 if eval(sys.argv[2]) else 1)
EOF
}

scenario() {  # scenario <name> <function>
  [[ -n $filter && $1 != *$filter* ]] && return 0
  CASE_FAIL=0; setup
  echo "• $1"
  "$2"
  if (( CASE_FAIL )); then failed=$((failed + 1)); failures+=("$1"); else pass=$((pass + 1)); fi
  teardown
}
pending() {   # pending <name> <function>: a proposed fix, not made yet; it must still fail
  [[ -n $filter && $1 != *$filter* ]] && return 0
  CASE_FAIL=0; FIRST_FAIL=""; setup
  QUIET=1 "$2"
  # it says which check still fails, so a pending one that fails for another reason (a broken setup) shows
  if (( CASE_FAIL )); then echo "◦ pending: $1 — not yet: $FIRST_FAIL"; xfail=$((xfail + 1))
  else echo "• $1"; echo "    ✗ it passes now: move it from pending to scenario"; failed=$((failed + 1)); failures+=("$1 (pending that passes)"); fi
  teardown
}

# ==================================================================== ocr-review.sh, as it is
s_not_configured() {
  task_pr; mark; ocr OCR_LLM_TOKEN=
  check "exit 0" rc_is 0
  check "the model is not called" [ "$(calls)" = 0 ]
  check "no comment on the PR (a choice, not news)" [ "$(ocr_comments)" = 0 ]
}
s_clean() {
  task_pr; mark; ocr
  check "exit 0" rc_is 0
  check "the model is called once" [ "$(calls)" = 1 ]
  check "one comment with the summary" [ "$(ocr_comments)" = 1 ]
  check "the comment says no findings" ocr_comment_has "No findings"
}
s_comment_updated_not_repeated() {
  task_pr; ocr; branch task/US-001/TASK-001 "src/a.txt=+more"; mark; ocr
  check "still one comment" [ "$(ocr_comments)" = 1 ]
  check "the second run edits it" has EDIT-COMMENT
}
s_critical_fails() {
  task_pr; mark; ocr FAKE_OCR=critical
  check "exit 1" rc_is 1
  check "an error annotation" out_has '::error::Second review: 1 new critical'
  check "the finding is annotated on the file" out_has '::error file=src/a.txt,line=1,title=OCR critical'
}
s_critical_dismissed() {
  task_pr; mark; ocr FAKE_OCR=critical DISMISSED=1
  check "exit 0" rc_is 0
  check "a warning: dismissed by the human" out_has 'dismissed by the human'
}
s_failed_status_is_a_warning() {
  task_pr; mark; ocr FAKE_OCR=failed FAKE_OCR_RC=1
  check "exit 0 (the provider failed, not the code)" rc_is 0
  check "the PR says it did not run" ocr_comment_has "did not run"
}
s_no_result() {
  task_pr; mark; ocr FAKE_OCR=empty FAKE_OCR_RC=2
  check "exit 0" rc_is 0
  check "the PR says it did not run, with the code" ocr_comment_has "code 2"
}
s_install_fails() {
  task_pr; mark; ocr FAKE_NPM_FAIL=1
  check "exit 0" rc_is 0
  check "the model is not called" [ "$(calls)" = 0 ]
  check "the PR says it could not be installed" ocr_comment_has "could not be installed"
}
s_background_cut() {
  printf 'x%.0s' $(seq 1 9000) > "$SIM/big"
  branch dev "specs/US-001/TASK-001.md=$(cat "$SIM/big")"
  task_pr; mark; ocr
  local bg; bg=$(sed -nE 's/.* bg=([0-9]+).*/\1/p' "$SIM/ocr-calls" | tail -n1)
  check "the context fits OCR's 8000 characters (was ${bg:-none})" between "${bg:-0}" 1 8000
}
s_new_diff_reviews_again() {   # it holds today and must hold after any cache
  task_pr; ocr; branch task/US-001/TASK-001 "src/a.txt=+more"; mark; ocr
  check "a change to the diff calls the model again" [ "$(calls)" = 1 ]
}

# ==================================================================== aes.yml, as it is
s_wf_ocr_in_job() { check "the second review is a step of aes.yml" wf 'job_of("Second review") is not None'; }
s_wf_triggers() {
  check "native review requires explicit opt-in" wf '"vars.AES_OCR_REVIEW == " + chr(39) + "1" + chr(39) in w["jobs"]["ocr"]["if"]'
  check "a PR's labels re-run aes (aes:review-dismissed is read here)" wf '"labeled" in on["pull_request"]["types"]'
  check "a new run cancels the one in progress" wf 'w["concurrency"]["cancel-in-progress"] is True'
}

# A claim that the code does not build is the build's to decide, not the reviewer's (PR #64, run 6: a false E0716).
p_build_claim_does_not_block() {
  task_pr; mark; ocr FAKE_OCR=critical-build
  check "a critical 'does not compile' alone does not fail" rc_is 0
  check "it says the build decides" out_has 'the build decides'
}
p_build_claim_and_real_critical() {
  task_pr; mark; ocr FAKE_OCR=critical-both
  check "a real critical next to a build claim still fails" rc_is 1
  check "it counts one, not two" out_has '1 new critical'
}
# The required check stays "aes": a gate that waits for the checks and the second review, so the rulesets do not change.
p_wf_gate() {
  check "a job aes, the required check, needs the checks and the review" wf 'set(needs("aes")) >= {job_of("Build, lint and tests"), job_of("Second review")}'
  check "the gate runs even when one of them failed" wf '"always()" in str(w["jobs"]["aes"].get("if", ""))'
  check "the review job does not wait for the build" wf 'job_of("Build, lint and tests") not in needs(job_of("Second review"))'
}
# The cache in CI: restored before the review, saved after it even when it failed (a critical one is what gets dismissed).
p_wf_cache() {
  check "restored before the review" wf '0 <= next((i for i, s in enumerate(w["jobs"][job_of("Second review")]["steps"]) if "actions/cache/restore" in s.get("uses", "")), -1) < job_steps(job_of("Second review of the task")).index("Second review of the task (Open Code Review)")'
  check "saved even when the review step failed" wf 'any("actions/cache/save" in s.get("uses", "") and "always()" in str(s.get("if", "")) for s in w["jobs"][job_of("Second review")]["steps"])'
}
# A language the adapter does not declare (PR #64, run 1: sql) is known in seconds, not after the stack's setup.
p_wf_contract_before_setup() {
  check "the stack's declarations are checked before its setup" wf '0 <= idx("Stack declarations") < idx("Stack setup")'
}
p_local_validate_checks_contract() {
  check "ci/validate.sh runs the stack contract first" grep -q 'stack-check.sh' "$PROFILE/ci/validate.sh"
}

# A broken build is red when the checks end, not when the second review ends (aes-ci.sh, 2.22.0).
p_ci_wait_red_checks_now() {
  task_pr; sim ci task/US-001/TASK-001 failure checks >/dev/null; sim ci task/US-001/TASK-001 running "second review" >/dev/null
  sim ci task/US-001/TASK-001 running aes >/dev/null
  wait_ci --once
  check "red now (exit 1), with the review still running" rc_is 1
  check "it says the checks failed" out_has 'job checks failed'
}
s_ci_wait_running() {
  task_pr; sim ci task/US-001/TASK-001 success checks >/dev/null; sim ci task/US-001/TASK-001 running "second review" >/dev/null
  sim ci task/US-001/TASK-001 running aes >/dev/null
  wait_ci --once
  check "green checks, the review running: still running (exit 3)" rc_is 3
}
s_ci_wait_review_red() {
  task_pr; sim ci task/US-001/TASK-001 success checks >/dev/null; sim ci task/US-001/TASK-001 failure "second review" >/dev/null
  sim ci task/US-001/TASK-001 failure aes >/dev/null
  wait_ci --once
  check "a red review: red (exit 1)" rc_is 1
}

# The key is what the model would see: the context and a partial review count too.
s_context_change_reviews_again() {
  task_pr; ocr; branch dev "specs/US-001/TASK-001.md=+Out of scope: b."; sync_branch task/US-001/TASK-001
  mark; ocr
  check "the task's design note changed: the model is called again" [ "$(calls)" = 1 ]
}
s_partial_review_not_kept() {
  task_pr; ocr FAKE_OCR_RC=1; mark; ocr
  check "a review that ended with an error is not reused" [ "$(calls)" = 1 ]
}
s_key_mode() {
  task_pr; mark; ocr --key
  check "--key prints a key" grep -qE '^[0-9a-f]{40}$' "$SIM/last.out"
  check "--key does not call the model" [ "$(calls)" = 0 ]
  check "--key does not comment" [ "$(ocr_comments)" = 0 ]
  ocr --key OCR_LLM_TOKEN=
  check "--key without a token: nothing, exit 0" [ ! -s "$SIM/last.out" ]
}
# The gate's own script, as aes.yml has it, for each result of the two jobs.
gate() {  # gate <checks result> <review result>
  python3 -c 'import sys, yaml; print(yaml.safe_load(open(sys.argv[1]))["jobs"]["aes"]["steps"][0]["run"])' "$WORKFLOW" > "$SIM/gate.sh"
  CHECKS=$1 OCR=$2 bash "$SIM/gate.sh" > "$SIM/last.out" 2>&1
}
s_wf_gate_verdicts() {
  check "checks green, review green → green" gate success success
  check "checks green, no review (not a task) → green" gate success skipped
  check "checks red → red" eval '! gate failure success'
  check "review red → red" eval '! gate success failure'
  check "cancelled → red (a newer run replaces it)" eval '! gate cancelled skipped'
}

# The review job copies only some of ci/ (its own list, in aes.yml): with just those, the context must still say
# "task", or every review step is skipped and the job is green with no review at all.
s_wf_review_job_has_its_scripts() {
  task_pr
  local ci=$SIM/review-ci f
  mkdir -p "$ci"
  for f in $(python3 -c 'import sys, re, yaml
w = yaml.safe_load(open(sys.argv[1]))
run = next(s["run"] for s in w["jobs"]["ocr"]["steps"] if s.get("name", "").startswith("AES scripts"))
print(re.search(r"for f in ([^;]+);", run).group(1))' "$WORKFLOW"); do cp "$PROFILE/ci/$f" "$ci/$f"; done
  git clone -q "$SIM/origin.git" "$SIM/rj"; git -C "$SIM/rj" checkout -q --detach origin/task/US-001/TASK-001
  ( cd "$SIM/rj" && EVENT=pull_request HEAD_BRANCH=task/US-001/TASK-001 TARGET=dev BASE=origin/dev bash "$ci/aes-ctx.sh" ) > "$SIM/last.out" 2>&1
  check "with the job's scripts only, the context says kind=task" grep -qx 'kind=task' "$SIM/last.out"
  check "…and the item and the task" grep -qx 'task=TASK-001' "$SIM/last.out"
  for f in label-approver.sh ocr-review.sh ocr-report.mjs aes-own-diff.sh; do check "the job copies $f" [ -f "$ci/$f" ]; done
}

# ==================================================================== 2.22.0 (a project's PR #64: ~28 of its 39 min of CI were OCR)
# 1. OCR does not hold up the cheap checks: either in a job of its own, or after the stack contract and the build.
p_cheap_checks_first() {
  check "the stack contract and the build come before OCR, or OCR has its own job" \
    wf 'job_of("Second review") != job_of("Build, lint and tests") or (0 <= idx("Stack contract") < idx("Second review") and 0 <= idx("Build, lint and tests") < idx("Second review"))'
}
# 2. The same diff is not reviewed twice: a label, an approval, an edited description re-run CI on the same SHA.
p_same_sha_reuses_review() {
  task_pr; ocr; mark; ocr
  check "a second run on the same SHA does not call the model" [ "$(calls)" = 0 ]
  check "it still passes" rc_is 0
  check "still one comment" [ "$(ocr_comments)" = 1 ]
}
# 3. Dismissing a critical finding does not pay for the review again (PR #64, run 7: 7 minutes for a label).
p_dismiss_does_not_call_model() {
  task_pr; ocr FAKE_OCR=critical; mark; ocr FAKE_OCR=critical DISMISSED=1
  check "dismissed on the same diff: the model is not called" [ "$(calls)" = 0 ]
  check "exit 0" rc_is 0
}
# 4. dev merged into the branch without touching the task's files: the task's diff is the same, so is its review.
p_dev_merge_same_task_diff() {
  task_pr; ocr
  branch dev "src/b.txt=+from another task"; sync_branch task/US-001/TASK-001
  mark; ocr
  check "the task's diff did not change: the model is not called" [ "$(calls)" = 0 ]
}
# The cache must not swallow a critical finding: a cached critical still fails until it is dismissed.
p_cached_critical_still_fails() {
  task_pr; ocr FAKE_OCR=critical; mark; ocr FAKE_OCR=critical
  check "reused, not called again" [ "$(calls)" = 0 ]
  check "the cached critical still fails" rc_is 1
}

scenario "not configured: skipped, no comment" s_not_configured
scenario "clean review: one call, one comment" s_clean
scenario "the comment is updated, not repeated" s_comment_updated_not_repeated
scenario "a critical finding fails" s_critical_fails
scenario "a dismissed critical passes" s_critical_dismissed
scenario "the provider failed: a warning, the PR says so" s_failed_status_is_a_warning
scenario "no result: a warning with the code" s_no_result
scenario "OCR cannot be installed: a warning" s_install_fails
scenario "the context is cut at OCR's limit" s_background_cut
scenario "a change to the diff is reviewed again" s_new_diff_reviews_again
scenario "aes.yml: OCR is a step of the workflow" s_wf_ocr_in_job
scenario "aes.yml: labels re-run it, a new run cancels the old" s_wf_triggers
scenario "aes-ci.sh: the review still running is still running" s_ci_wait_running
scenario "aes-ci.sh: a red review is red" s_ci_wait_review_red
scenario "a change to the task's context is reviewed again" s_context_change_reviews_again
scenario "a partial review is not reused" s_partial_review_not_kept
scenario "ocr-review.sh --key" s_key_mode
scenario "aes.yml: the gate's verdicts" s_wf_gate_verdicts
scenario "aes.yml: the review job has the scripts it runs" s_wf_review_job_has_its_scripts

scenario "aes.yml: the cheap checks do not wait for OCR" p_cheap_checks_first
scenario "same SHA again (a label, an edit): the review is reused" p_same_sha_reuses_review
scenario "aes:review-dismissed does not call the model" p_dismiss_does_not_call_model
scenario "dev came in, the task's diff is the same: reused" p_dev_merge_same_task_diff
scenario "a reused critical still fails" p_cached_critical_still_fails
scenario "a 'does not compile' claim does not block: the build decides" p_build_claim_does_not_block
scenario "a real critical next to a build claim still fails" p_build_claim_and_real_critical
scenario "aes.yml: the gate aes waits for the checks and the review" p_wf_gate
scenario "aes.yml: the review's cache is restored and saved" p_wf_cache
scenario "aes.yml: the stack's declarations before its setup" p_wf_contract_before_setup
scenario "ci/validate.sh checks the stack contract" p_local_validate_checks_contract
scenario "aes-ci.sh: red checks are red now, the review need not end" p_ci_wait_red_checks_now

echo
echo "CI scenarios: $pass passed, $failed failed, $xfail pending (proposed, not made)."
(( failed )) && printf '  ✗ %s\n' "${failures[@]}"
(( failed == 0 ))
