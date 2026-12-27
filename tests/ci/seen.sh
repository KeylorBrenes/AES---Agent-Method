#!/usr/bin/env bash
# AES — The job "seen" of aes.yml (2.26.0): editing a PR's text or its labels does not test again a commit that is already
# green, and nothing else gets past it. The step runs as written in the workflow, against a "gh" that answers what
# GitHub would. No network.
#
# Usage: bash tests/ci/seen.sh
# shellcheck disable=SC2015  # "test && ok || bad" (ok never fails)
set -uo pipefail
aes=$(cd "$(dirname "$0")/../.." && pwd); wf=$aes/profiles/reference/claude-code-subagents/.github/workflows/aes.yml
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }

python3 - "$wf" "$tmp" <<'EOF' || { echo "the workflow does not have the parts this test reads" >&2; exit 1; }
import sys, yaml
jobs = yaml.safe_load(open(sys.argv[1]))['jobs']
step = lambda job, key, value: next(s for s in jobs[job]['steps'] if s.get(key) == value)['run']
open(sys.argv[2] + '/seen.sh', 'w').write(step('seen', 'id', 'seen'))
open(sys.argv[2] + '/report.sh', 'w').write(step('aes', 'name', 'Report checks'))
assert jobs['checks']['needs'] == ['seen'] and "needs.seen.outputs.green != 'true'" in jobs['checks']['if'] and '!cancelled()' in jobs['checks']['if']
assert jobs['aes']['needs'] == ['seen', 'checks'] and 'always()' in jobs['aes']['if']
assert 'synchronize' not in jobs['seen']['if'] and 'opened' not in jobs['seen']['if']
EOF
# The local copy of CI takes the job checks alone: one that needed "seen" would not start
python3 - "$aes" "$wf" <<'EOF' && ok || bad "aes-preflight.py keeps a need that its copy does not have"
import importlib.util, pathlib, sys
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location('preflight', sys.argv[1] + '/profiles/reference/claude-code-subagents/.claude/scripts/aes-preflight.py')
module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
jobs = module.workflow(pathlib.Path(sys.argv[2]), 'aes')['jobs']
sys.exit(not (list(jobs) == ['aes'] and 'needs' not in jobs['aes'] and 'if' not in jobs['aes'] and len(jobs['aes']['steps']) > 10))
EOF
mkdir "$tmp/bin"
cat > "$tmp/bin/gh" <<'EOF'
#!/usr/bin/env bash
[[ "$2" == *"head_sha=abc&"* && "$2" == *"event=pull_request"* && "$3" == --jq ]] || { echo "unexpected call: $*" >&2; exit 1; }
[[ -s "$RUNS" ]] || exit 1
jq -r "$4" "$RUNS"
EOF
chmod +x "$tmp/bin/gh"; export PATH="$tmp/bin:$PATH" RUNS=$tmp/runs.json

runs() {   # runs <id:pr:conclusion>…
  local r out=""
  for r in "$@"; do IFS=: read -r id pr c <<< "$r"; out+="${out:+,}{\"id\":$id,\"conclusion\":$([[ $c == null ]] && echo null || echo "\"$c\""),\"pull_requests\":$([[ $pr == - ]] && echo '[]' || echo "[{\"number\":$pr}]")}"; done
  printf '{"workflow_runs":[%s]}' "$out" > "$RUNS"
}
seen() {   # seen <what> <true|""> [VAR=value]…
  local name=$1 want=$2 out got; shift 2; : > "$tmp/out"
  out=$(env GITHUB_REPOSITORY=a/b GITHUB_RUN_ID=9 GITHUB_OUTPUT="$tmp/out" PR=5 SHA=abc ACTION=edited LABEL= REBASED= BODY= "$@" bash -e "$tmp/seen.sh" 2>&1) || bad "$name: the step fails" "$out"
  got=$(sed -n 's/^green=//p' "$tmp/out"); [[ "$got" == "$want" ]] && ok || bad "$name: green='$got', not '$want'" "$out"
}
runs 9:5:null 3:5:success
seen "the text was edited" true
seen "a label that decides nothing" true ACTION=labeled LABEL=aes:human
seen "a label that approves, on a green commit" true ACTION=labeled LABEL=aes:deps-approved
seen "a label that decides nothing, off" true ACTION=unlabeled LABEL=aes:conflict
for l in deps-approved markers-approved budget-approved review-dismissed verified; do seen "aes:$l off" "" ACTION=unlabeled LABEL=aes:$l; done
seen "another base" "" REBASED=main
seen "it depends on another PR" "" BODY=$'Text\n- **Depende de:** #12'
seen "it depends on another PR, in English" "" BODY='Depends on: #12'
seen "it depends on none" true BODY='- **Depende de:** ninguno'
seen "the word, in a sentence" true BODY='What it shows depends on: the file. See #12'
runs 9:5:null 3:5:success 4:5:failure; seen "a later run was red" ""
runs 9:5:null 3:5:failure 4:5:success; seen "a later run was green" true
runs 9:5:null 3:5:success 4:5:cancelled; seen "a later run was cancelled" ""
runs 9:5:null 3:5:success 4:5:null; seen "a later run has not ended" ""
runs 9:5:null 3:6:success; seen "green in another PR of the same commit" ""
runs 9:5:null 3:-:success; seen "a run that does not say its PR (a fork)" ""
runs 9:5:null; seen "the first run" ""
: > "$RUNS"; seen "GitHub does not answer" ""

report() { local out; out=$(env CHECKS="$2" SEEN="$3" bash -e "$tmp/report.sh" 2>&1); [[ $? == "$4" ]] && ok || bad "$1" "$out"; }
report "checks passed" success "" 0
report "already green" skipped true 0
report "checks failed" failure "" 1
report "checks skipped, and nobody said it was green" skipped "" 1
report "cancelled" cancelled "" 1
report "checks failed after a green" failure true 1

echo "Seen: $pass passed, $failed failed."; exit $(( failed > 0 ))
