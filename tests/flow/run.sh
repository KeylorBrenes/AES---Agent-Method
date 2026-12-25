#!/usr/bin/env bash
# AES — Tests of the flow of PRs (ci/aes-flow.sh) against a simulated GitHub (tests/flow/sim.py), 2.20.0.
#
# Each scenario starts a project from the reference profile in a bare repository, opens PRs, approves them, sets
# CI and runs the flow's commands as aes-flow.yml would on each event. `sim.py tick` is what GitHub does by
# itself (auto-merge). The assertions read the simulation's log: merges, approvals, labels, comments.
#
# Usage: bash tests/flow/run.sh [scenario-name-filter]
# Every scenario has its own folder, so they run in FLOW_JOBS groups at the same time (4 by default, 1: in order).
set -uo pipefail
jobs=${FLOW_JOBS:-4}
if [[ -z ${FLOW_GROUP:-} && $jobs -gt 1 ]]; then
  out=$(mktemp -d); trap 'rm -rf "$out"' EXIT; pids=(); bad=0
  for (( g=0; g<jobs; g++ )); do FLOW_GROUP=$g FLOW_JOBS=$jobs bash "$0" "$@" > "$out/$g" 2>&1 & pids+=($!); done
  for pid in "${pids[@]}"; do wait "$pid" || bad=1; done
  cat "$out"/*
  # The groups' own counts must add up to every scenario of the file: a group that died is not a pass.
  ran=$(sed -nE 's/^Flow scenarios: ([0-9]+) passed, ([0-9]+) failed\.$/\1 \2/p' "$out"/* | awk '{ n += $1 + $2 } END { print n + 0 }')
  all=$(grep -c '^scenario "' "$0"); [[ -n ${1:-} ]] && all=$ran
  echo; echo "All groups: $ran of $all scenarios ran."
  (( bad == 0 && ran == all && ran > 0 )); exit
fi
AES=$(cd "$(dirname "$0")/../.." && pwd)
PROFILE=$AES/profiles/reference/claude-code-subagents
SIMPY=$AES/tests/flow/sim.py
filter=${1:-}
pass=0; failed=0; failures=(); index=0

# ---------- the world ----------
setup() {
  SIM=$(mktemp -d); export GHSIM=$SIM
  mkdir -p "$SIM/bin"; ln -s "$SIMPY" "$SIM/bin/gh"; chmod +x "$SIMPY"
  echo '{"next":1,"next_id":1000,"prs":{},"statuses":{},"checks":{},"log":[]}' > "$SIM/state.json"
  git init -q --bare -b dev "$SIM/origin.git"
  local seed=$SIM/seed
  git init -q -b dev "$seed"
  mkdir -p "$seed/.claude" "$seed/docs/aes" "$seed/src" "$seed/.github/workflows"
  cp -r "$PROFILE/.claude/scripts" "$seed/.claude/scripts"
  cp "$PROFILE/.claude/aes.env" "$seed/.claude/aes.env"
  cp -r "$PROFILE/ci" "$seed/ci"
  printf 'AES 2.20.0\n' > "$seed/docs/aes/VERSION"
  printf 'name: aes\n' > "$seed/.github/workflows/aes.yml"
  printf '# Backlog\n\n| ID | Tipo | Título | Estado |\n|---|---|---|---|\n| US-001 | Story | a | Ready |\n' > "$seed/docs/backlog.md"
  printf '.aes/\n' > "$seed/.gitignore"
  for f in a b c d; do seq 1 20 | sed "s/^/$f /" > "$seed/src/$f.txt"; done
  printf '[dependencies]\nserde = "1"\n' > "$seed/Cargo.toml"; printf '# lock\nserde 1.0.0\n' > "$seed/Cargo.lock"
  git -C "$seed" add -A && git -C "$seed" -c user.name=t -c user.email=t@t commit -qm "seed"
  git -C "$seed" push -q "$SIM/origin.git" dev 2>/dev/null
  git clone -q "$SIM/origin.git" "$SIM/simwork"; git clone -q "$SIM/origin.git" "$SIM/dev"; git clone -q "$SIM/origin.git" "$SIM/ci"
  for d in simwork dev ci; do git -C "$SIM/$d" config user.name t; git -C "$SIM/$d" config user.email t@t; done
  export PATH="$SIM/bin:$PATH"
  TRAIN=0; T0=0; PLAN=0; APP=app; LOGMARK=0; LAST_DEV=$(git -C "$SIM/origin.git" rev-parse dev)
}
teardown() { rm -rf "$SIM"; }
sim() { python3 "$SIMPY" "$@"; }

# branch <name> [<file>=<content-op>]… : from dev; ops: "+text" appends a line, "=text" replaces, "@N:text" sets line N, "-" deletes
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
      -)  rm -f "$SIM/dev/$f" ;;
      *)  printf '%s\n' "$op" > "$SIM/dev/$f" ;;
    esac
  done
  git -C "$SIM/dev" add -A && git -C "$SIM/dev" commit -qm "change $name" && git -C "$SIM/dev" push -q -f origin "$name"
}
# bring dev into a branch (what aes-sync.sh does)
sync_branch() { git -C "$SIM/dev" fetch -q origin && git -C "$SIM/dev" checkout -q -f -B "$1" "origin/$1" && git -C "$SIM/dev" merge -q --no-edit origin/dev && git -C "$SIM/dev" push -q origin "$1"; }
open_pr() { sim open "$1" "${2:-dev}" "${3:-app}"; }
green() { sim ci "$1" success >/dev/null; }
pass_v() { sim pass "$1" >/dev/null; }

# flow <command…>: as aes-flow.yml runs it, on a fresh checkout of dev
flow() {
  ( cd "$SIM/ci" && git fetch -q origin '+refs/heads/*:refs/remotes/origin/*' --prune 2>/dev/null
    git worktree prune; git checkout -q -f --detach origin/dev; git clean -qfdx
    env GITHUB_REPOSITORY=test/repo GH_TOKEN=wf APP_TOKEN="$APP" GITHUB_ACTIONS=1 FLOW_RETRY_SLEEP=0 \
      TRAIN="$TRAIN" T0="$T0" PLAN="$PLAN" LANG_=en bash ci/aes-flow.sh "$@" ) > "$SIM/last.out" 2>&1
  cat "$SIM/last.out" >> "$SIM/all.out"
}
# what the workflow does on each event (the steps of aes-flow.yml that apply)
on_review() { flow approved review "$1"; [[ $TRAIN == 1 ]] && flow train-build; return 0; }
on_status() { # shellcheck disable=SC2046  # one PR number per word
  flow approved status $(GH_TOKEN=wf gh api "repos/test/repo/commits/$1/pulls" --jq '.[] | select(.state == "open") | .number'); [[ $TRAIN == 1 ]] && flow train-build; return 0; }
on_pr() {      # on_pr <N> <opened|synchronize>
  flow head "$1"
  local ref; ref=$(sim get ".prs[\"$1\"].head")
  [[ $ref == chore/* && $T0 == 1 ]] && flow t0 "$1"
  [[ $ref == spec/* && $PLAN == 1 ]] && flow plan "$1"
  [[ $ref == train/* && $TRAIN == 1 ]] && flow train-approve "$1"
  [[ ${2:-opened} != opened ]] && flow approved sync "$1"
  return 0
}
on_push_dev() { flow update dev; flow train-cleanup; [[ $TRAIN == 1 ]] && flow train-build; return 0; }
on_ci_done() { [[ $TRAIN == 1 ]] && flow train-build; return 0; }
tick() { sim tick; }
# settle: GitHub merges what it can, and each merge is a push to dev; until nothing moves (at most 8 rounds)
dev_tip() { git -C "$SIM/origin.git" rev-parse dev; }
settle() {   # each change of dev is a push event; until dev stops moving (at most 8 rounds)
  :
  for _ in 1 2 3 4 5 6 7 8; do
    tick
    [[ "$(dev_tip)" == "${LAST_DEV:-}" ]] && return 0
    LAST_DEV=$(dev_tip); on_push_dev
  done
}

# ---------- assertions ----------
mark() { LOGMARK=$(sim get '.log | length'); }
since() { sim get ".log[$LOGMARK:][]"; }
ok() { :; }
check() {  # check <description> <command…>
  local d=$1; shift
  if "$@"; then return 0; fi
  echo "    ✗ $d"; CASE_FAIL=1
  echo "      log since mark:"; since | sed 's/^/        /'
  echo "      last flow output:"; sed 's/^/        /' "$SIM/last.out" | tail -n 25
}
has() { since | grep -qE "$1"; }
hasnt() { ! since | grep -qE "$1"; }
state_is() { [[ "$(sim get "$1")" == "$2" ]]; }
merged() { state_is ".prs[\"$1\"].merged" true; }
open() { state_is ".prs[\"$1\"].state" open; }
labeled() { sim get ".prs[\"$1\"].labels[]" | grep -qx "$2"; }
not_labeled() { ! labeled "$@"; }
comments() { sim get "[.prs[\"$1\"].comments[] | select(.body | test(\"$2\"))] | length"; }

scenario() {  # scenario <name> <function>
  [[ -n $filter && $1 != *$filter* ]] && return 0
  index=$((index + 1)); (( index % jobs == ${FLOW_GROUP:-0} )) || return 0
  CASE_FAIL=0; setup
  echo "• $1"
  "$2"
  if (( CASE_FAIL )); then failed=$((failed + 1)); failures+=("$1"); else pass=$((pass + 1)); fi
  teardown
}

# ==================================================================== scenarios
s_approve_merges() {
  branch spec/US-001 "src/a.txt=+x"; n=$(open_pr spec/US-001); on_pr "$n"
  check "not a task: aes/verifier success" has "STATUS .* aes/verifier=success"
  mark; sim approve "$n"; on_review "$n"
  check "auto-merge on (CI still running)" has "AUTO-ON #$n by aes-agent"
  green spec/US-001; settle; check "merged by auto-merge" merged "$n"
}
s_clean_status_merges_now() {
  branch spec/US-002 "src/a.txt=+x"; n=$(open_pr spec/US-002); on_pr "$n"; green spec/US-002; sim approve "$n"
  # everything already green: GitHub refuses "auto" → the flow merges now
  mark; on_review "$n"
  check "merged now on clean status" merged "$n"
}
s_task_waits_for_pass() {
  branch task/US-001/TASK-001 "src/a.txt=+x"; n=$(open_pr task/US-001/TASK-001); on_pr "$n"
  check "task: aes/verifier pending" has "aes/verifier=pending"
  green task/US-001/TASK-001; sim approve "$n"; mark; on_review "$n"
  check "no merge without PASS" hasnt "AUTO-ON|MERGED"
  check "one comment: waiting for PASS" [ "$(comments "$n" "verifier's PASS")" = 1 ]
  on_review "$n"; flow sweep
  check "the comment is not repeated" [ "$(comments "$n" "verifier's PASS")" = 1 ]
  pass_v task/US-001/TASK-001; mark; on_status "$(git -C "$SIM/origin.git" rev-parse task/US-001/TASK-001)"
  settle; check "PASS → merged" merged "$n"
}
s_pass_holds_after_dev_came_in() {
  branch task/US-001/TASK-001 "src/a.txt=+x"; n=$(open_pr task/US-001/TASK-001); on_pr "$n"
  green task/US-001/TASK-001; pass_v task/US-001/TASK-001
  branch spec/OTHER "src/d.txt=+y"; m=$(open_pr spec/OTHER); on_pr "$m"; green spec/OTHER; sim approve "$m"; on_review "$m"; settle
  sync_branch task/US-001/TASK-001; mark; on_pr "$n" synchronize
  check "the PASS of the earlier commit holds (only dev came in)" has "aes/verifier=success"
  green task/US-001/TASK-001; sim approve "$n"; on_review "$n"; settle
  check "merged" merged "$n"
}
s_new_commit_needs_new_pass() {
  branch task/US-001/TASK-001 "src/a.txt=+x"; n=$(open_pr task/US-001/TASK-001); on_pr "$n"; pass_v task/US-001/TASK-001
  branch task/US-001/TASK-001 "src/a.txt=+more"; mark; on_pr "$n" synchronize
  check "a new own change: pending again" has "aes/verifier=pending"
  green task/US-001/TASK-001; sim approve "$n"; on_review "$n"; settle
  check "not merged without a new PASS" open "$n"
}
s_no_app_comments_once() {
  APP=""; branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); on_pr "$n"; green spec/A; sim approve "$n"
  on_review "$n"; flow sweep; flow sweep
  check "one comment without the app" [ "$(comments "$n" "agents' app")" = 1 ]
  check "not merged" open "$n"
  APP=app; mark; flow sweep; settle
  check "the sweep merges it once the app is there" merged "$n"
}
s_lost_event_sweep() {
  branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); on_pr "$n"; green spec/A; sim approve "$n"
  # the review event never reached the workflow
  mark; flow sweep; settle
  check "the sweep merged it" merged "$n"
}
s_merge_retry_out_of_date() {
  branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); on_pr "$n"; sim approve "$n"
  sim fail merge "GraphQL: Head branch is out of date"
  mark; on_review "$n"
  check "retried after 'out of date'" has "AUTO-ON #$n"
}
s_merge_error_comment_then_sweep() {
  branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); on_pr "$n"; sim approve "$n"
  sim fail merge "GraphQL: Resource not accessible by integration"
  on_review "$n"
  check "said it could not" [ "$(comments "$n" "could not be turned on")" = 1 ]
  mark; flow sweep
  check "the sweep turned it on later" has "AUTO-ON #$n"
}
s_sweep_idempotent() {
  branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); on_pr "$n"; sim approve "$n"; on_review "$n"
  branch spec/B "src/b.txt=+x"; m=$(open_pr spec/B); on_pr "$m"
  mark; flow sweep; flow sweep
  check "nothing new on a settled state" hasnt "AUTO|APPROVE|COMMENT|LABEL|MERGED|STATUS"
}
s_stacked_updated_when_parent_merges() {   # 2.25.0: its "Dependencies merged first" was red, and only a new commit runs it again
  branch spec/A "src/a.txt=@3:a three A"; a=$(open_pr spec/A); on_pr "$a"
  git -C "$SIM/dev" push -q origin origin/spec/A:refs/heads/spec/B
  branch spec/B "src/d.txt=+d"; b=$(open_pr spec/B); GH_TOKEN=app gh pr edit "$b" --body "Second part.

Depends on: #$a"; on_pr "$b"
  mark; flow update dev; check "B waits for A: left alone" hasnt "UPDATE-BRANCH #$b"
  green spec/A; sim approve "$a"; mark; on_review "$a"; settle
  check "A merged" merged "$a"
  check "B, stacked on A: updated, so its CI runs" has "UPDATE-BRANCH #$b"
  branch spec/C "src/c.txt=+c"; c=$(open_pr spec/C); on_pr "$c"; green spec/C; sim approve "$c"; mark; on_review "$c"; settle
  check "C merged" merged "$c"
  check "only once: a later disjoint merge leaves B alone" hasnt "UPDATE-BRANCH #$b"
}
s_update_overlap_and_conflict() {
  branch spec/A "src/a.txt=@3:a three A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@10:a ten B"; b=$(open_pr spec/B); on_pr "$b"
  branch spec/C "src/a.txt=@3:a three C"; c=$(open_pr spec/C); on_pr "$c"
  branch spec/D "src/d.txt=+d"; d=$(open_pr spec/D); on_pr "$d"
  green spec/A; sim approve "$a"; mark; on_review "$a"; settle
  check "A merged" merged "$a"
  check "B overlaps: updated" has "UPDATE-BRANCH #$b"
  check "C conflicts: marked" labeled "$c" aes:conflict
  check "D disjoint: left alone" hasnt "UPDATE-BRANCH #$d"
  branch spec/C "src/a.txt=@3:a three A"; mark; flow update dev
  check "conflict gone: label removed" has "LABEL- #$c aes:conflict"
}
s_update_workflow_refused() {
  branch spec/A "src/a.txt=@3:x"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@10:y"; b=$(open_pr spec/B); on_pr "$b"
  green spec/A; sim approve "$a"; on_review "$a"; tick
  sim fail update x; mark; flow update dev
  check "told to use Update branch, once" [ "$(comments "$b" "Update branch")" = 1 ]
  sim fail update x; flow update dev
  check "not repeated for the same dev" [ "$(comments "$b" "Update branch")" = 1 ]
}
# ---- T0
s_t0_docs_approved() {
  T0=1; branch chore/readme "docs/notes.md=hello"; n=$(open_pr chore/readme); green chore/readme
  mark; on_pr "$n"; settle
  check "the flow approved it" has "APPROVE #$n by github-actions"
  check "merged" merged "$n"
}
s_t0_lockfile_ok_manifest_not() {
  T0=1; branch chore/lock "Cargo.lock=+serde 1.0.1"; n=$(open_pr chore/lock); green chore/lock; on_pr "$n"; settle
  check "lockfile only: merged" merged "$n"
  branch chore/dep "Cargo.toml=+tempfile = \"3\""; m=$(open_pr chore/dep); green chore/dep; mark; on_pr "$m"; settle
  check "a manifest: the human" open "$m"
  check "says why" [ "$(comments "$m" "manifest: Cargo.toml")" = 1 ]
}
s_t0_code_not() {
  T0=1; branch chore/x "src/a.txt=+code"; n=$(open_pr chore/x); green chore/x; mark; on_pr "$n"; settle
  check "code: not approved" hasnt "APPROVE #$n"
  check "code: open" open "$n"
}
s_t0_protected_not() {
  T0=1; branch chore/x ".claude/aes.env=+X=1"; n=$(open_pr chore/x); green chore/x; on_pr "$n"; settle
  check "protected path: open" open "$n"
}
s_t0_later_commit_dismisses() {
  T0=1; branch chore/x "docs/n.md=a"; n=$(open_pr chore/x); on_pr "$n"
  check "approved at first" state_is "[.prs[\"$n\"].reviews[] | select(.state == \"APPROVED\")] | length" 1
  branch chore/x "src/b.txt=+code"; mark; on_pr "$n" synchronize
  check "approval dismissed" has "DISMISS #$n"
  green chore/x; settle; check "not merged" open "$n"
}
s_t0_aes_update() {
  T0=1; branch chore/aes-2.21.0 "docs/aes/VERSION=AES 2.21.0" ".claude/scripts/new.sh=#x" "ci/new.sh=#y"; n=$(open_pr chore/aes-2.21.0)
  green chore/aes-2.21.0; on_pr "$n"; settle
  check "an AES update touches protected paths: the human (aes-update.sh approves it with their gh)" open "$n"
  check "says why" [ "$(comments "$n" "protected path")" = 1 ]
}
s_t0_human_label() {
  T0=1; branch chore/x "docs/n.md=a"; n=$(open_pr chore/x); sim set _ 0
  python3 - "$SIM" "$n" <<'PY'
import json,sys; p=sys.argv[1]+'/state.json'; s=json.load(open(p)); s['prs'][sys.argv[2]]['labels'].append('aes:human'); json.dump(s,open(p,'w'))
PY
  green chore/x; on_pr "$n"; settle; check "aes:human: open" open "$n"
}
s_t0_off() {
  T0=0; branch chore/x "docs/n.md=a"; n=$(open_pr chore/x); green chore/x; mark; on_pr "$n"; flow sweep; settle
  check "off: no approval" hasnt "APPROVE"
}
s_t0_actions_cannot_approve() {
  T0=1; sim set actions_can_approve false; branch chore/x "docs/n.md=a"; n=$(open_pr chore/x); green chore/x; on_pr "$n"
  check "a warning, still open" grep -q "could not approve" "$SIM/last.out"
}
# ---- technical amendment
s_plan() {
  PLAN=1; branch spec/US-001-plan "specs/US-001/plan.md=p" "specs/US-001/TASK-001.scope=src/**"; n=$(open_pr spec/US-001-plan); green spec/US-001-plan
  on_pr "$n"; settle; check "plan only: merged" merged "$n"
  branch spec/US-001-crit "specs/US-001/US-001.md=story"; m=$(open_pr spec/US-001-crit); green spec/US-001-crit; on_pr "$m"; settle
  check "the story: the human" open "$m"
}
# ---- train
s_train_alone_merges() {
  TRAIN=1; branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); on_pr "$n"; green spec/A; sim approve "$n"; mark; on_review "$n"; settle
  check "alone: merged without a train" merged "$n"; check "no label" hasnt "LABEL\\+ #$n aes:train"
}
s_train_disjoint_merge_alone() {
  TRAIN=1
  branch spec/A "src/a.txt=+x"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/b.txt=+y"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"            # waiting: CI not green yet
  sim approve "$b"; mark; on_review "$b"
  check "disjoint: no train" hasnt "aes:train"
  green spec/A; green spec/B; settle
  check "both merged" merged "$a"; check "both merged (B)" merged "$b"
}
s_train_overlap_boards_and_builds() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A" "docs/backlog.md=+| US-002 | Story | b | Draft |"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B" "docs/backlog.md=+| US-003 | Story | c | Draft |"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"
  check "A waits with auto-merge" state_is ".prs[\"$a\"].auto" true
  sim approve "$b"; mark; on_review "$b"
  check "A boarded" labeled "$a" aes:train; check "B boarded" labeled "$b" aes:train
  check "A's own auto-merge off" state_is ".prs[\"$a\"].auto" false
  check "no train yet: CI not green" hasnt "CREATE"
  green spec/A; green spec/B; mark; on_ci_done
  t=$(sim get '[.prs | to_entries[] | select(.value.head | startswith("train/")) | .key][0]')
  check "train PR created" [ "$t" != null ]
  on_pr "$t"; check "the flow approved the train (backlog resolved by itself)" has "APPROVE #$t by github-actions"
  green "$(sim get ".prs[\"$t\"].head")"; mark; flow sweep; settle
  check "train merged" merged "$t"; check "car A merged" merged "$a"; check "car B merged" merged "$b"
  check "labels cleaned" hasnt "x" ; check "A's label removed" has "LABEL- #$a aes:train"
}
s_train_conflict_sets_aside() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@3:B"; b=$(open_pr spec/B); on_pr "$b"
  branch spec/C "src/a.txt=@12:C"; c=$(open_pr spec/C); on_pr "$c"
  sim approve "$a"; on_review "$a"; sim approve "$c"; on_review "$c"; sim approve "$b"; on_review "$b"
  green spec/A; green spec/B; green spec/C; mark; on_ci_done
  check "a car set aside" has "LABEL- #($a|$b|$c) aes:train"
  check "told once with the file" [ "$(sim get '[.prs[] | .comments[] | select(.body | test("no tool resolves"))] | length')" = 1 ]
  t=$(sim get '[.prs | to_entries[] | select(.value.head | startswith("train/")) | .key][0]')
  check "the train left with the rest" [ "$t" != null ]
}
s_train_workflow_car() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B" ".github/workflows/x.yml=w"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"; mark; sim approve "$b"; on_review "$b"; green spec/A; green spec/B; on_ci_done
  check "workflow car set aside" has "LABEL- #$b aes:train"
  check "says to merge it yourself" [ "$(comments "$b" "merge it yourself")" = 1 ]
  settle
  check "A, alone, merged without a train" merged "$a"
  check "no train for one car" hasnt "CREATE"
}
s_train_open_waits_then_next() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"; sim approve "$b"; on_review "$b"; green spec/A; green spec/B; on_ci_done
  t=$(sim get '[.prs | to_entries[] | select(.value.head | startswith("train/")) | .key][0]')
  branch spec/C "src/a.txt=@10:C"; c=$(open_pr spec/C); on_pr "$c"; green spec/C; sim approve "$c"; mark; on_review "$c"
  check "C boards (a train is open)" labeled "$c" aes:train
  check "no second train while one is open" [ "$(sim get '[.prs[] | select(.head | startswith("train/"))] | length')" = 1 ]
  on_pr "$t"; green "$(sim get ".prs[\"$t\"].head")"; settle
  check "after landing, C (alone now) merged without a train" merged "$c"
}
s_train_red_and_drop() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"; sim approve "$b"; on_review "$b"; green spec/A; green spec/B; on_ci_done
  t=$(sim get '[.prs | to_entries[] | select(.value.head | startswith("train/")) | .key][0]')
  on_pr "$t"; sim ci "$(sim get ".prs[\"$t\"].head")" failure >/dev/null; flow train-red "$t"; flow train-red "$t"
  check "red told once" [ "$(comments "$t" "CI failed")" = 1 ]
  # drop B (a human or an orchestrator), with no local train state
  ( cd "$SIM/ci" && GITHUB_ACTIONS=1 GH_TOKEN=app bash .claude/scripts/aes-train.sh drop "$b" ) >> "$SIM/all.out" 2>&1
  check "train closed" state_is ".prs[\"$t\"].state" closed
  mark; flow sweep
  check "A, alone now, merged without a train" merged "$a"
  check "B stays off until a new commit" not_labeled "$b" aes:train
  check "B open" open "$b"
  branch spec/B "src/a.txt=@16:B fixed"; mark; on_pr "$b" synchronize; green spec/B; settle
  check "B, with a new commit and its approval kept, goes on by itself" merged "$b"
}
s_train_update_skips_cars_only() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/C "src/a.txt=@3:C"; c=$(open_pr spec/C); on_pr "$c"      # not approved: conflicts after A
  green spec/A; sim approve "$a"; on_review "$a"; mark; settle
  check "A merged alone" merged "$a"
  check "C (not on board) is marked as conflicting" labeled "$c" aes:conflict
}

s_queue_mode() {
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B"; b=$(open_pr spec/B); on_pr "$b"
  sim set merge_queue true
  mark
  ( cd "$SIM/ci" && git fetch -q origin; env GITHUB_REPOSITORY=test/repo GH_TOKEN=wf APP_TOKEN=app QUEUE=true FLOW_RETRY_SLEEP=0 bash ci/aes-flow.sh update dev ) > "$SIM/last.out" 2>&1
  sim approve "$a"; green spec/A; tick; LAST_DEV=""; settle
  check "with a merge queue the flow updates no branch" hasnt "UPDATE-BRANCH"
}
s_release_to_main() {
  git -C "$SIM/dev" fetch -q origin; git -C "$SIM/dev" push -q origin origin/dev:refs/heads/main
  branch spec/rel "src/a.txt=+r"; sync_branch spec/rel
  n=$(open_pr dev main); on_pr "$n"; green dev; TRAIN=1; sim approve "$n"; mark; on_review "$n"
  check "a release into main never boards" hasnt "aes:train"
  check "release merges" merged "$n"
}
s_train_extra_commit_human() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"; sim approve "$b"; on_review "$b"; green spec/A; green spec/B; on_ci_done
  t=$(sim get '[.prs | to_entries[] | select(.value.head | startswith("train/")) | .key][0]'); tb=$(sim get ".prs[\"$t\"].head")
  branch "$tb" "src/c.txt=+sneak"; mark; on_pr "$t" synchronize
  check "a commit that is not a car: the human" [ "$(comments "$t" "your approval")" = 1 ]
  check "not approved by the flow" hasnt "APPROVE #$t"
}
s_train_car_moved_human() {
  TRAIN=1
  branch spec/A "src/a.txt=@3:A"; a=$(open_pr spec/A); on_pr "$a"
  branch spec/B "src/a.txt=@15:B"; b=$(open_pr spec/B); on_pr "$b"
  sim approve "$a"; on_review "$a"; sim approve "$b"; on_review "$b"; green spec/A; green spec/B; on_ci_done
  t=$(sim get '[.prs | to_entries[] | select(.value.head | startswith("train/")) | .key][0]')
  branch spec/B "src/b.txt=+later"; mark; on_pr "$t"
  check "a car moved after the train was built: the human" [ "$(comments "$t" "moved after the train")" = 1 ]
}
s_train_task_needs_pass() {
  TRAIN=1
  branch task/US-001/TASK-001 "src/a.txt=@3:A"; a=$(open_pr task/US-001/TASK-001); on_pr "$a"
  branch spec/B "src/a.txt=@15:B"; b=$(open_pr spec/B); on_pr "$b"
  green task/US-001/TASK-001; sim approve "$a"; on_review "$a"
  check "a task without PASS does not wait with auto-merge" state_is ".prs[\"$a\"].auto" false
  sim approve "$b"; on_review "$b"; green spec/B; mark; on_ci_done
  pass_v task/US-001/TASK-001; on_status "$(git -C "$SIM/origin.git" rev-parse task/US-001/TASK-001)"; settle
  t=$(sim get '[.prs | to_entries[] | select((.value.head | startswith("train/")) and .value.state == "open") | .key][0]')
  if [[ $t != null ]]; then on_pr "$t"; green "$(sim get ".prs[\"$t\"].head")"; settle; fi
  check "the task merges once it has its PASS" merged "$a"
  check "B merged too" merged "$b"
}
s_draft_skipped() {
  branch spec/A "src/a.txt=+x"; n=$(open_pr spec/A); sim approve "$n"
  python3 - "$SIM" "$n" <<'PY'
import json,sys; p=sys.argv[1]+'/state.json'; s=json.load(open(p)); s['prs'][sys.argv[2]]['draft']=True; json.dump(s,open(p,'w'))
PY
  mark; flow sweep
  check "a draft is left alone by the sweep" hasnt "AUTO|MERGED"
}

scenario "approval → automatic merge" s_approve_merges
scenario "clean status → merged now" s_clean_status_merges_now
scenario "task waits for its PASS, one comment" s_task_waits_for_pass
scenario "PASS holds when only dev came in" s_pass_holds_after_dev_came_in
scenario "a new own commit needs a new PASS" s_new_commit_needs_new_pass
scenario "no app token: one comment, the sweep finishes later" s_no_app_comments_once
scenario "a lost review event: the sweep merges" s_lost_event_sweep
scenario "merge retried when the head moved" s_merge_retry_out_of_date
scenario "merge error: one comment, the sweep retries" s_merge_error_comment_then_sweep
scenario "the sweep changes nothing when all went well" s_sweep_idempotent
scenario "update: overlap updated, conflict marked, disjoint left" s_update_overlap_and_conflict
scenario "update: a PR stacked on the merged one" s_stacked_updated_when_parent_merges
scenario "update refused (workflows): told once" s_update_workflow_refused
scenario "T0 docs: approved by the flow and merged" s_t0_docs_approved
scenario "T0 lockfile yes, manifest no" s_t0_lockfile_ok_manifest_not
scenario "T0 with code: the human" s_t0_code_not
scenario "T0 on a protected path: the human" s_t0_protected_not
scenario "T0: a later commit with code takes the approval back" s_t0_later_commit_dismisses
scenario "T0: an AES update is the human's" s_t0_aes_update
scenario "T0: label aes:human" s_t0_human_label
scenario "T0 off: nothing" s_t0_off
scenario "T0: Actions may not approve → warning" s_t0_actions_cannot_approve
scenario "technical amendment" s_plan
scenario "train: alone merges" s_train_alone_merges
scenario "train: disjoint PRs merge alone" s_train_disjoint_merge_alone
scenario "train: overlapping PRs board, build, approve, land" s_train_overlap_boards_and_builds
scenario "train: a conflicting car set aside" s_train_conflict_sets_aside
scenario "train: a car with workflows set aside" s_train_workflow_car
scenario "train: one at a time, the next after landing" s_train_open_waits_then_next
scenario "train: red, drop, rebuilt" s_train_red_and_drop
scenario "train: PRs not on board are still marked" s_train_update_skips_cars_only
scenario "merge queue: no branch updates" s_queue_mode
scenario "release into main: never the train" s_release_to_main
scenario "train: a commit that is not a car → the human" s_train_extra_commit_human
scenario "train: a car moved after the build → the human" s_train_car_moved_human
scenario "train: a task car needs its PASS" s_train_task_needs_pass
scenario "sweep: drafts left alone" s_draft_skipped

echo
echo "Flow scenarios: $pass passed, $failed failed."
(( failed )) && printf '  ✗ %s\n' "${failures[@]}"
(( failed == 0 ))
