#!/usr/bin/env bash
# AES — Updates one or more projects to a version of AES, step by step, like an app's updater (2.6).
#
# Each project, in order: requirements, the project, the target version, what changes (CHANGELOG),
# a branch and worktree, the installation, obsolete files, the adapted seeds (three-way merge with the
# version the project had), the version migrations, the checks, the commits, the labels and the PR. Each
# step prints ✓, ⚠ (needs a person; it says what and how) or ✗ (it stops; it says why and the command
# that fixes it). Nothing is done in the project's checkout: everything happens in a worktree, and the
# result is ONE T0 PR (04 §10) the human reviews and merges.
#
# Usage:
#   ./scripts/aes-update.sh [options] <project-folder>...     from a copy of AES
#   bash .claude/scripts/aes-update.sh [options]              from a project (it downloads AES)
# Options:
#   --to <version>   target version (2.6.0 or v2.6.0); by default, the latest published
#   --check          shows the plan and the result, and changes nothing (the worktree is discarded)
#   --no-pr          commits on the branch but neither pushes nor opens the PR
#   --force          goes on past the steps that need a person (they are listed in the PR)
#   --no-agent       never asks Claude Code to apply AES's change to a seed the project rewrote (translated)
#   --aes <folder>   uses that copy of AES as the target (to test an unpublished version)
#   --repo <url>     AES's repository (AES_REPO_URL; by default, KeylorBrenes/AES---Agent-Method)
# Credentials: your git and gh sessions. The PR is opened with the agents' identity (agent-gh.sh) when
# the project has it, so that you can approve it; the workflows' commit is yours (the app has no
# Workflows permission). Exit: 0 every project updated (or up to date), 1 some failed, 2 usage.
set -uo pipefail

repo_url=${AES_REPO_URL:-https://github.com/KeylorBrenes/AES---Agent-Method.git}
to=""; check=0; no_pr=0; force=0; agent=${AES_UPDATE_AGENT:-1}; aes_dir=""; projects=()
while (( $# )); do
  case "$1" in
    --to) to=${2#v}; shift ;;
    --check) check=1 ;;
    --no-pr) no_pr=1 ;;
    --force) force=1 ;;
    --no-agent) agent=0 ;;
    --aes) aes_dir=$(cd "${2:?}" && pwd); shift ;;
    --repo) repo_url=$2; shift ;;
    -h|--help) sed -n '2,26p' "$0"; exit 0 ;;
    -*) echo "Unknown option: $1" >&2; exit 2 ;;
    *) projects+=("$1") ;;
  esac
  shift
done
(( ${#projects[@]} )) || { echo "Usage: $0 [--to X.Y.Z] [--check] [--no-pr] [--force] <project>..." >&2; exit 2; }
cache=${XDG_CACHE_HOME:-$HOME/.cache}/aes
ref_rel=profiles/reference/claude-code-subagents

# ---------- Output ----------
if [[ -t 1 ]]; then G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; B=$'\e[1m'; D=$'\e[2m'; Z=$'\e[0m'; else G=""; Y=""; R=""; B=""; D=""; Z=""; fi
TOTAL=14; n=0
step() { n=$((n + 1)); printf '%s[%2d/%d]%s %s\n' "$B" "$n" "$TOTAL" "$Z" "$1"; }
ok()   { printf '       %s✓%s %s\n' "$G" "$Z" "$1"; }
info() { printf '       %s·%s %s\n' "$D" "$Z" "$1"; }
warn() { printf '       %s⚠%s %s\n' "$Y" "$Z" "$1"; todo+=("$1"); }
fix()  { printf '         %sfix:%s %s\n' "$D" "$Z" "$1"; }
die()  { printf '       %s✗%s %s\n' "$R" "$Z" "$1"; [[ -n "${2:-}" ]] && fix "$2"; return 1; }

# ---------- AES sources ----------
latest_tag() { git ls-remote --tags --refs "$repo_url" 'v*' 2>/dev/null | sed 's#.*refs/tags/v##' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n1; }
fetch_tag() {  # fetch_tag <version> → prints the folder
  local v=$1 d="$cache/v$1" want have
  # The cache is reused only while the tag still points to the same commit (2.6.4): a tag moved after a
  # mistake (aes-todo: v2.6.3 first pointed to 2.6.2's commit) left the old copy in the cache.
  want=$(git ls-remote "$repo_url" "refs/tags/v$v^{}" 2>/dev/null | cut -f1)
  [[ -n "$want" ]] || want=$(git ls-remote "$repo_url" "refs/tags/v$v" 2>/dev/null | cut -f1)
  have=$(git -C "$d" rev-parse HEAD 2>/dev/null || true)
  if [[ ! -f "$d/scripts/install-aes.sh" || ( -n "$want" && "$want" != "$have" ) ]]; then
    rm -rf "$d"; mkdir -p "$cache"
    git clone -q --depth 1 --branch "v$v" "$repo_url" "$d" 2>/dev/null || { rm -rf "$d"; return 1; }
  fi
  printf '%s' "$d"
}
aes_version_of() { sed -nE 's/^\*\*Versi(o|ó)n:\*\* *([0-9.]+).*/\2/p' "$1/README.md" | head -n1; }
vgt() { [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n1)" == "$1" && "$1" != "$2" ]]; }
# The files an AES tree owns ("owned <rel>") and its seeds ("seed <rel> <source>").
list_owned() {
  local a=$1
  if grep -q -- '--list-owned' "$a/scripts/install-aes.sh"; then bash "$a/scripts/install-aes.sh" --list-owned 2>/dev/null; return; fi
  # Before 2.6: the same conventions, read from the tree.
  local r="$a/$ref_rel" f
  for d in .claude/hooks .claude/scripts .opencode/plugin; do
    [[ -d "$r/$d" ]] && (cd "$r" && find "$d" -type f | sed 's/^/owned /')
  done
  for d in "$r"/.claude/skills/*/; do (cd "$r" && find ".claude/skills/$(basename "$d")" -type f | sed 's/^/owned /'); done
  for f in $(sed -nE 's/^for f in (.*); do$/\1/p' "$a/scripts/install-aes.sh" | grep -E '\.(sh|mjs|tsv)( |$)' | head -n1); do echo "owned ci/$f"; done
  (cd "$a" && find templates -type f | sed 's#^#owned docs/aes/#')
  [[ -d "$r/.claude/agents" ]] && (cd "$r" && find .claude/agents -type f) | while read -r f; do echo "seed $f $r/$f"; done
  for f in $(sed -nE 's/^for f in (\.claude\/settings\.json.*); do$/\1/p' "$a/scripts/install-aes.sh" | head -n1); do
    echo "seed $f $r/$f"
  done
}

# ---------- A settings file (KEY=value): the project's values stay, AES's new keys are added ----------
# For .claude/aes.env, where the project translates or edits the comments and a line merge conflicts:
# each variable of AES's version that the project does not mention (set or commented) is appended with its
# comment block. Prints nothing; writes <out>.
env_merge() {  # env_merge <ours> <theirs> <out>
  node - "$1" "$2" "$3" <<'JS'
const fs = require('fs'); const [ours, theirs, out] = process.argv.slice(2);
const o = fs.readFileSync(ours, 'utf8').replace(/\r/g, ''); const t = fs.readFileSync(theirs, 'utf8').replace(/\r/g, '').split('\n');
// The same setting under its other language's name (AES_BIND_<ROLE>_ALTO is AES_BIND_<ROLE>_HIGH) is known too.
const canon = (k) => k.replace(/_ALTO$/, '_HIGH').replace(/_(MAXIMO|MAXIMUM)$/, '_MAX').replace(/_ESTANDAR$/, '_STANDARD');
const known = new Set([...o.matchAll(/^#?\s*([A-Z][A-Z0-9_]+)=/gm)].map((m) => canon(m[1])));
const add = []; let block = [];
for (const l of t) {
  const m = l.match(/^\s*([A-Z][A-Z0-9_]+)=/);
  if (m && !known.has(canon(m[1]))) { add.push(...block, l, ''); known.add(canon(m[1])); block = []; continue; }
  if (/^#/.test(l)) block.push(l); else block = [];
}
fs.writeFileSync(out, add.length ? o.replace(/\n*$/, '\n\n') + '# ---- Added by aes-update.sh (new in this version of AES) ----\n' + add.join('\n').replace(/\n+$/, '\n') : o);
JS
}

# ---------- A seed the project rewrote (translated, say) ----------
# The version line ("AES 2.5.0") changes in every release and in any language: it is bumped in the project's
# copy and in the base, so it neither conflicts nor needs a person.
bump_version() {  # bump_version <ours> <base> <theirs>  (uses $cur and $target_v)
  grep -q "AES ${cur//./\\.}\b" "$2" && grep -q "AES ${target_v//./\\.}\b" "$3" || return 0
  sed -i -E "s/AES ${cur//./\\.}([^0-9.]|$)/AES ${target_v}\1/g" "$1" "$2"
}

# A line merge cannot carry AES's change into a seed the project translated or rewrote. With Claude Code on
# the PATH, an agent applies that change in the file's own language and words. It works in a temporary
# folder that holds only the file and the diff (not the project: no hooks, no other files), with Read and
# Edit only, and its result is accepted only if it has no conflict markers and its line count moved as the
# diff says (±2). Otherwise the file is left to a person, with the diff.
agent_apply() {  # agent_apply <file: replaced on success> <diff> <rel> <lang>
  local d f exp got before prompt tmo=()
  command -v claude >/dev/null || return 1
  command -v timeout >/dev/null && tmo=(timeout "${AES_UPDATE_AGENT_TIMEOUT:-300}")
  d=$(mktemp -d); f="$d/$(basename "$3")"
  tr -d '\r' < "$1" > "$f"; cp "$2" "$d/aes-change.diff"
  before=$(wc -l < "$f")
  exp=$(awk 'NR > 2 && /^\+/ { a++ } NR > 2 && /^-/ { r++ } END { print a - r }' "$2")
  prompt="You update one file of a software project to a new version of its engineering method (AES).
- aes-change.diff is the change AES made to ITS original of this file, between two versions. It is in English.
- $(basename "$3") is the PROJECT's copy of that file. The project adapted it, and it may be translated (the project's language is '$4').
Apply to $(basename "$3") the same change, in the file's own language, terminology and style:
- keep every line the project added or changed; do not reword anything the diff does not touch;
- translate what the diff adds into the file's language, keeping code, commands, paths and identifiers as they are;
- if a part of the change is already there, skip it; add no comments or notes of your own.
Edit only $(basename "$3"). Do not create other files. When you are done, reply with one line: done."
  if ! (cd "$d" && "${tmo[@]}" claude -p "$prompt" --allowedTools "Read,Edit" --permission-mode acceptEdits --max-turns 12 \
        ${AES_UPDATE_MODEL:+--model "$AES_UPDATE_MODEL"} > "$d/.agent.log" 2>&1); then rm -rf "$d"; return 1; fi
  tr -d '\r' < "$f" > "$d/.result"
  got=$(( $(wc -l < "$d/.result") - before ))
  if cmp -s <(tr -d '\r' < "$1") "$d/.result" || grep -qE '^(<<<<<<<|=======|>>>>>>>)' "$d/.result" \
     || (( got - exp > 2 || exp - got > 2 )); then rm -rf "$d"; return 1; fi
  cp "$d/.result" "$1"; rm -rf "$d"; return 0
}

# ---------- Backlog: a T0 row (04 §10) ----------
add_backlog_row() {  # add_backlog_row <worktree> <version> <lang> → prints the ID, or nothing
  node - "$1/docs/backlog.md" "$2" "$3" <<'JS' 2>/dev/null
const fs = require('fs'); const [file, ver, lang] = process.argv.slice(2);
if (!fs.existsSync(file)) process.exit(0);
const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
const norm = (h) => h.trim().replace(/[`*]/g, '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const cells = (l) => l.split('|').slice(1, -1).map((c) => c.trim());
let max = 0; for (const m of lines.join('\n').matchAll(/\bCH-(\d+)\b/g)) max = Math.max(max, +m[1]);
for (let i = 0; i < lines.length - 1; i++) {
  if (!lines[i].trim().startsWith('|') || !/^\s*\|?\s*:?-{3,}/.test(lines[i + 1])) continue;
  const h = cells(lines[i]).map(norm);
  if (!h.includes('id') || !h.some((x) => ['estado', 'status', 'state'].includes(x))) continue;
  let end = i + 2; while (end < lines.length && lines[end].trim().startsWith('|')) end++;
  const id = `CH-${String(max + 1).padStart(3, '0')}`;
  const es = lang === 'es';
  // The row follows the project's own rows: the spelling of "accepted" they use, the release of the last chore.
  const rows = lines.slice(i + 2, end).map(cells);
  const col = (...names) => h.findIndex((x) => names.includes(x));
  const st = col('estado', 'status', 'state'), rel = col('release'), ty = col('tipo', 'type');
  const count = {}; for (const r of rows) { const v = r[st] || ''; if (/^(accepted|aceptad[ao])$/i.test(v)) count[v] = (count[v] || 0) + 1; }
  const accepted = Object.keys(count).sort((a, b) => count[b] - count[a])[0] || (es ? 'Aceptada' : 'Accepted');
  const lastChore = [...rows].reverse().find((r) => /^chore$/i.test(r[ty] || '') || /^CH-/.test(r[0] || ''));
  const release = rel >= 0 && lastChore ? lastChore[rel] : '—';
  const val = (k) => ({
    id, tipo: 'Chore', type: 'Chore', carril: 'T0', track: 'T0',
    titulo: `Para seguir al día con el método, necesitamos actualizar AES a ${ver} con \`aes-update.sh\``,
    title: `To keep up with the method, we need to update AES to ${ver} with \`aes-update.sh\``,
    puntos: '1', points: '1', prioridad: 'P2', priority: 'P2', release,
    estado: accepted, status: accepted, state: accepted,
  })[k] ?? '—';
  lines.splice(end, 0, '| ' + h.map(val).join(' | ') + ' |');
  fs.writeFileSync(file, lines.join('\n')); console.log(id); process.exit(0);
}
JS
}

# ---------- One project ----------
update_one() {
  local proj=$1 cur new_dir old_dir target_v base branch wt id lang out pending=() hits=()
  todo=(); n=0
  printf '\n%s== %s ==%s\n' "$B" "$proj" "$Z"

  step "Requirements"
  local miss=()
  for t in git node; do command -v "$t" >/dev/null || miss+=("$t"); done
  (( ${#miss[@]} )) && { die "missing: ${miss[*]}" "install them and run again"; return 1; }
  (( BASH_VERSINFO[0] >= 4 )) || { die "bash ${BASH_VERSION} (4 or newer is needed)" "on macOS: brew install bash"; return 1; }
  if (( ! no_pr && ! check )); then
    if ! { command -v gh >/dev/null && gh auth status >/dev/null 2>&1; }; then
      die "gh is not installed or has no session (needed for the PR)" "gh auth login   (or run with --no-pr)"; return 1
    fi
  fi
  ok "git, node, bash ${BASH_VERSINFO[0]}$( (( no_pr || check )) || echo ', gh with a session')"
  if (( agent )) && command -v claude >/dev/null; then info "Claude Code found: it applies AES's change to a seed you translated or rewrote (--no-agent: never)"
  elif (( agent )); then info "without Claude Code on the PATH: a seed you translated or rewrote is left to you, with AES's change as a diff"; fi

  step "The project"
  [[ -d "$proj" ]] || { die "the folder does not exist"; return 1; }
  proj=$(cd "$proj" && git rev-parse --show-toplevel 2>/dev/null) || { die "not a git repository"; return 1; }
  [[ -f "$proj/docs/aes/VERSION" ]] || { die "AES is not installed (no docs/aes/VERSION)" "./scripts/install-aes.sh $proj  (a first installation, not an update)"; return 1; }
  cur=$(sed -nE 's/^AES ([0-9.]+).*/\1/p' "$proj/docs/aes/VERSION")
  git -C "$proj" remote get-url origin >/dev/null 2>&1 || { die "no 'origin' remote"; return 1; }
  git -C "$proj" fetch -q origin 2>/dev/null || { die "git fetch origin failed" "check the network and your git session"; return 1; }
  base=origin/dev; git -C "$proj" rev-parse -q --verify "$base" >/dev/null || base=origin/main
  lang=$(sed -nE 's/^AES_LANG="?(en|es).*/\1/p' "$proj/.claude/aes.env" 2>/dev/null | head -n1); lang=${lang:-en}
  ok "AES $cur, base $base, language $lang"

  step "Target version"
  if [[ -n "$aes_dir" ]]; then new_dir=$aes_dir; target_v=$(aes_version_of "$aes_dir")
  else
    target_v=${to:-$(latest_tag)}
    [[ -n "$target_v" ]] || { die "the latest version of AES could not be read from $repo_url" "check the network, or use --aes <copy of AES>"; return 1; }
    new_dir=$(fetch_tag "$target_v") || { die "v$target_v could not be downloaded from $repo_url" "check that the tag exists: git ls-remote --tags $repo_url"; return 1; }
    # The tag must hold that version (2.6.4): v2.6.3 was once created on 2.6.2's commit, and the update
    # installed 2.6.2 again under a 2.6.3 PR.
    local tagged; tagged=$(aes_version_of "$new_dir")
    if [[ "$tagged" != "$target_v" ]]; then
      die "the tag v$target_v holds AES $tagged, not $target_v: it was created before the release's merge" \
          "in AES's repository: bash scripts/release-aes.sh $target_v --retag   (then run this again)"; return 1
    fi
  fi
  if [[ "$cur" == "$target_v" ]]; then ok "already on $target_v: nothing to do"; n=$TOTAL; return 0; fi
  vgt "$target_v" "$cur" || { die "the target $target_v is older than the installed $cur" "--to <a newer version>"; return 1; }
  old_dir=$(fetch_tag "$cur" 2>/dev/null) || old_dir=""
  ok "$cur → $target_v$([[ -z "$old_dir" ]] && echo " (v$cur not available: adapted seeds will not be merged automatically)")"

  step "What changes (CHANGELOG)"
  notes=$(awk -v cur="$cur" '
    /^## \[[0-9.]+\]/ { v = $2; gsub(/[\[\]]/, "", v); on = (v != cur); if (v == cur) exit }
    on' "$new_dir/CHANGELOG.md")
  grep -E '^## \[' <<< "$notes" | while read -r l; do info "${l#\#\# }"; done
  upgrading=$(awk '/^### Upgrading/ { on = 1; next } /^##/ { on = 0 } on' <<< "$notes" | sed '/^$/d')
  ok "$(grep -cE '^## \[' <<< "$notes") version(s); their \"Upgrading\" notes go to the PR"

  step "Branch and worktree"
  if (( check )); then id="CH-XXX"; else id=""; fi
  wt="$proj/.aes/worktrees/aes-update-$target_v"
  [[ -d "$wt" ]] && { git -C "$proj" worktree remove --force "$wt" 2>/dev/null; rm -rf "$wt"; git -C "$proj" worktree prune; }
  git -C "$proj" branch -D "aes-update-$target_v" >/dev/null 2>&1
  git -C "$proj" worktree add -q -b "aes-update-$target_v" "$wt" "$base" 2>/dev/null || { die "the worktree could not be created at $wt" "git -C $proj worktree prune"; return 1; }
  if (( ! check )); then
    id=$(add_backlog_row "$wt" "$target_v" "$lang")
    if [[ -n "$id" ]]; then ok "backlog row $id (T0, accepted with the merge)"
    else warn "the T0 row could not be added to docs/backlog.md: add it by hand in the PR (04 §10)"; fi
  fi
  branch="chore/${id:+$id-}aes-$target_v"
  # A branch left by an earlier run is this updater's own (2.6.4): with no open PR it is removed and the
  # update starts over; with an open PR, that PR is the update in progress.
  if git -C "$proj" ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1; then
    local open_pr=""
    command -v gh >/dev/null && open_pr=$(cd "$proj" && gh pr list --head "$branch" --state open --json url --jq '.[0].url' 2>/dev/null)
    if [[ -n "$open_pr" ]]; then
      die "the update is already open: $open_pr" "review and merge it, or close it and run this again"; return 1
    elif command -v gh >/dev/null && (( ! check )); then
      if git -C "$proj" push -q origin --delete "$branch" 2>/dev/null; then
        info "the branch $branch, left by an earlier run without an open PR, was deleted"
      else
        die "the branch $branch exists on origin and could not be deleted" "git push origin --delete $branch"; return 1
      fi
    elif (( ! check )); then
      die "the branch $branch already exists on origin" "if its PR is closed: git push origin --delete $branch"; return 1
    fi
  fi
  if git -C "$proj" show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$proj" branch -q -D "$branch" 2>/dev/null \
      || { die "the local branch $branch is checked out somewhere" "git -C $proj worktree list   (close that worktree)"; return 1; }
  fi
  git -C "$wt" branch -q -m "$branch" || { die "the branch could not be named $branch" "git -C $proj branch -D $branch"; return 1; }
  ok "$branch from $base, in .aes/worktrees/"

  step "Installation of AES $target_v"
  out=$(bash "$new_dir/scripts/install-aes.sh" "$wt" --upgrade 2>&1) || { die "install-aes.sh failed"; printf '%s\n' "$out" | tail -n 15 | sed 's/^/         /'; return 1; }
  mapfile -t pending < <(sed -nE 's/^  REVIEW by hand and delete afterwards: //p' <<< "$out")
  mapfile -t hits < <(awk '/^  CHECKS that read what this upgrade changes/ { on = 1; next } on && /^    / { sub(/^    /, ""); print; next } on { on = 0 }' <<< "$out")
  ok "$(sed -nE 's/^Installed[^:]*: *//p; s/^(AES [0-9.]+ .*)$/\1/p' <<< "$out" | head -n1)${pending:+, ${#pending[@]} adapted seed(s) to merge}"

  step "Obsolete files"
  if [[ -n "$old_dir" ]]; then
    local gone=() rel
    mapfile -t gone < <(comm -23 <(list_owned "$old_dir" | sed -n 's/^owned //p' | sort -u) <(list_owned "$new_dir" | sed -n 's/^owned //p' | sort -u))
    local removed=0
    for rel in "${gone[@]}"; do
      [[ -f "$wt/$rel" ]] || continue
      local src="$old_dir/$ref_rel/$rel"; [[ -f "$src" ]] || src="$old_dir/${rel#docs/aes/}"
      if [[ -f "$src" ]] && cmp -s <(tr -d '\r' < "$src") <(tr -d '\r' < "$wt/$rel"); then git -C "$wt" rm -q "$rel" && removed=$((removed + 1))
      else warn "$rel is no longer part of AES but the project changed it: decide whether to keep it"; fi
    done
    ok "$removed file(s) that AES $target_v no longer has, removed"
  else info "skipped: without v$cur, what AES removed cannot be known"; fi

  step "Adapted seeds (three-way merge)"
  local merged=0 manual=() by_agent=() p rel basef upd="$proj/.aes/update/$target_v"
  diffs=()
  rm -rf "$upd"; mkdir -p "$upd"
  for p in "${pending[@]}"; do
    rel=${p%.aes-new}; basef=""
    [[ -n "$old_dir" ]] && basef=$(list_owned "$old_dir" | awk -v r="$rel" '$1 == "seed" && $2 == r { print $3 }')
    if [[ -n "$basef" && -f "$basef" ]]; then
      local tmp tb tt; tmp=$(mktemp); tb=$(mktemp); tt=$(mktemp)
      tr -d '\r' < "$wt/$rel" > "$tmp"; tr -d '\r' < "$basef" > "$tb"; tr -d '\r' < "$wt/$p" > "$tt"
      bump_version "$tmp" "$tb" "$tt"; cp "$tmp" "$tmp.ours"
      if git merge-file -q "$tmp" "$tb" "$tt" 2>/dev/null || { [[ "$rel" == *.env ]] && env_merge "$wt/$rel" "$tt" "$tmp"; }; then
        cp "$tmp" "$wt/$rel"; rm -f "$wt/$p" "$tmp" "$tmp.ours" "$tb" "$tt"; merged=$((merged + 1)); continue
      fi
      # Not mergeable by lines (translated or rewritten): AES's own change, to apply in the project's words.
      mv "$tmp.ours" "$tmp"
      mkdir -p "$(dirname "$upd/$rel")"
      diff -u --label "a/$rel (AES $cur)" --label "b/$rel (AES $target_v)" "$tb" "$tt" > "$upd/$rel.aes-diff"
      diffs+=("$rel")
      if (( agent && ! check )) && agent_apply "$tmp" "$upd/$rel.aes-diff" "$rel" "$lang"; then
        cp "$tmp" "$wt/$rel"; rm -f "$wt/$p" "$tmp" "$tb" "$tt"; by_agent+=("$rel"); continue
      fi
      cp "$tmp" "$wt/$rel"  # at least the version line
      rm -f "$tmp" "$tb" "$tt"
    fi
    mkdir -p "$(dirname "$upd/$p")"; mv "$wt/$p" "$upd/$p"
    manual+=("$rel")
  done
  ok "$merged merged automatically (your changes and AES's together)"
  for rel in "${by_agent[@]}"; do
    warn "$rel: you translated or rewrote it, so Claude Code applied AES's change in its language: review it in the PR"
    fix "the change it applied: .aes/update/$target_v/$rel.aes-diff (also in the PR's description)"
  done
  for rel in "${manual[@]}"; do
    if [[ -f "$upd/$rel.aes-diff" ]]; then
      if (( check && agent )) && command -v claude >/dev/null; then
        info "$rel: you translated or rewrote it; Claude Code will apply AES's change in its language (not run in --check)"
        info "  the change: .aes/update/$target_v/$rel.aes-diff"; todo+=("$rel: review the change Claude Code applies")
      else
        warn "$rel: you translated or rewrote it, so AES's change must be applied in its words, in the PR's branch"
        fix "cat .aes/update/$target_v/$rel.aes-diff   (only what AES changed; also in the PR's description)"
      fi
    else
      warn "$rel: your changes and AES's touch the same lines; merge them by hand in the PR's branch"
      fix "git diff --no-index $rel .aes/update/$target_v/$rel.aes-new"
    fi
  done

  step "Version migrations"
  local m mv any=0
  for m in "$new_dir"/scripts/migrations/*.sh; do
    [[ -f "$m" ]] || continue
    mv=$(basename "$m" .sh)
    if ! vgt "$mv" "$cur" || vgt "$mv" "$target_v"; then continue; fi
    any=1
    while IFS='|' read -r kind msg cmd; do
      case "$kind" in
        ok) ok "$mv: $msg" ;;
        todo) warn "$mv: $msg"; [[ -n "$cmd" ]] && fix "$cmd" ;;
        fail) die "$mv: $msg" "$cmd"; (( force )) || return 1 ;;
        *) [[ -n "$kind" ]] && info "$mv: $kind${msg:+ $msg}" ;;
      esac
    done < <(AES_LANG="$lang" bash "$m" "$wt" "$cur" "$target_v" 2>&1)
  done
  (( any )) || ok "none between $cur and $target_v"

  step "Checks"
  local bad=0 f
  while IFS= read -r f; do bash -n "$wt/$f" 2>/dev/null || { warn "syntax error in $f"; bad=1; }; done < <(cd "$wt" && git ls-files -co --exclude-standard -- '.claude/*.sh' 'ci/*.sh')
  while IFS= read -r f; do node --check "$wt/$f" 2>/dev/null || { warn "syntax error in $f"; bad=1; }; done < <(cd "$wt" && git ls-files -co --exclude-standard -- '.claude/*.mjs' 'ci/*.mjs')
  if [[ -f "$wt/ci/stack-check.sh" ]]; then
    local sc; sc=$(cd "$wt" && bash ci/stack-check.sh 2>&1) || {
      while IFS= read -r l; do warn "stack: ${l#::error::AES stack: }"; done < <(grep '^::error::' <<< "$sc")
      fix "the aes-stack skill (in the PR's branch, before merging)"; bad=1; }
  fi
  # Run them on the updated tree (2.12.1): a .verify that reads what changed turned dev red after the
  # update was merged (aes-todo US-007 P6, EN-001.verify after 2.12.0). Better to see it in the update's PR.
  for f in "${hits[@]}"; do
    [[ -f "$wt/$f" ]] || continue
    if (cd "$wt" && AES_VERIFY_TIMEOUT=${AES_VERIFY_TIMEOUT:-180} bash ci/run-verify.sh green HEAD "$f" >/dev/null 2>&1); then
      ok "$f passes on the updated tree"
    else
      warn "$f fails on the updated tree (it reads what this update changes): fix it before merging, in a spec/ PR with # aes: no-red merged to dev first"; bad=1
    fi
  done
  (( bad )) || ok "scripts parse$([[ -f "$wt/ci/stack-check.sh" ]] && echo ', stack contract OK')"

  # The automatic part of the aes-harness checklist (2.8.1), with the new version's checks: each gap is a
  # point for a person in the PR, so an upgrade never leaves a known lesson unnoticed.
  step "Harness (aes-harness)"
  if [[ -f "$wt/.claude/scripts/aes-harness.sh" ]]; then
    local g ng=0
    while IFS= read -r g; do
      [[ -n "$g" ]] || continue; ng=$((ng + 1)); warn "harness ${g#gap }"
    done < <(cd "$wt" && bash .claude/scripts/aes-harness.sh --gaps 2>/dev/null)
    if (( ng )); then fix "a chore per gap (several in one if they touch the same files): ask the orchestrator for the aes-harness skill in audit mode"
    else ok "no gap in the checks a program can make"; fi
  else info "no aes-harness.sh in this version"; fi

  step "Commits"
  # Mode-only changes (the executable bit on Windows checkouts) are not part of the update.
  git -c core.fileMode=false -c core.safecrlf=false -C "$wt" add -A
  git -C "$wt" reset -q -- .github/workflows 2>/dev/null
  if git -C "$wt" diff --cached --quiet; then info "no changes outside the workflows"
  else git -C "$wt" commit -q -m "chore${id:+($id)}: AES $target_v" && ok "chore${id:+($id)}: AES $target_v ($(git -C "$wt" show --stat --format= HEAD | tail -n1 | sed 's/^ *//'))"; fi
  git -c core.fileMode=false -c core.safecrlf=false -C "$wt" add -A .github/workflows 2>/dev/null
  if ! git -C "$wt" diff --cached --quiet; then
    git -C "$wt" commit -q -m "chore${id:+($id)}: AES $target_v — workflows" && ok "the workflows, in their own commit (your identity: the agents' app has no Workflows permission)"
  fi
  # Only the backlog row means AES's files did not change: the copy is not that version (2.6.4).
  if [[ "$(git -C "$wt" diff --name-only "$base"...HEAD | grep -cvx docs/backlog.md)" -eq 0 ]]; then
    die "the update changes nothing but the backlog row: the copy of AES is not $target_v" "check the tag (git ls-remote --tags $repo_url) or the --aes folder"
    git -C "$proj" worktree remove --force "$wt"; git -C "$proj" branch -q -D "$branch" 2>/dev/null; return 1
  fi
  if (( check )); then
    info "--check: nothing is kept. What it would change:"; git -C "$wt" diff --stat "$base"...HEAD | tail -n 25 | sed 's/^/         /'
    git -C "$proj" worktree remove --force "$wt"; git -C "$proj" branch -q -D "$branch" 2>/dev/null
    n=$TOTAL; summary+=("$proj|check|$cur → $target_v, ${#todo[@]} point(s) for a person"); return 0
  fi

  step "Labels"
  if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
    local slug lab label_re c=0
    slug=$(git -C "$proj" remote get-url origin | sed -E 's#(\.git)?$##; s#.*github\.com[:/]##')
    # setup-repo.sh's lines: run gh label create aes:<name> -R "$repo" <args> --force ($repo is literal text).
    # shellcheck disable=SC2016
    label_re='s/^run gh label create (aes:[^ ]+) +-R "\$repo" (.*) --force$/\1 \2/p'
    while IFS= read -r lab; do
      eval "set -- $lab"
      gh label create "$1" -R "$slug" --color "$3" --description "$5" --force >/dev/null 2>&1 && c=$((c + 1))
    done < <(sed -nE "$label_re" "$new_dir/scripts/setup-repo.sh")
    ok "$c aes:* label(s) present"
  else info "without a gh session: labels not checked (setup-repo.sh creates them)"; fi

  step "Pull request"
  if (( no_pr )); then ok "--no-pr: branch $branch committed in $wt"; summary+=("$proj|ok|$cur → $target_v on $branch (no PR)"); return 0; fi
  git -C "$wt" push -q -u origin "$branch" 2>/dev/null || { die "git push failed" "git -C $wt push -u origin $branch"; return 1; }
  local body; body=$(mktemp)
  {
    if [[ $lang == es ]]; then
      echo "AES $cur → $target_v, preparado por \`aes-update.sh\`. **T0** (AES 04 §10): la CI es la verificación y tu merge es la aceptación."
      echo; echo "### Qué cambia"
    else
      echo "AES $cur → $target_v, prepared by \`aes-update.sh\`. **T0** (AES 04 §10): CI is the check and your merge is the acceptance."
      echo; echo "### What changes"
    fi
    grep -E '^## \[' <<< "$notes" | sed 's/^## /- /'
    if (( ${#todo[@]} )); then
      echo; if [[ $lang == es ]]; then echo "### Requiere a una persona antes del merge"; else echo "### Needs a person before merging"; fi
      printf -- '- [ ] %s\n' "${todo[@]}"
    fi
    for rel in "${diffs[@]}"; do
      echo; echo "<details><summary>$([[ $lang == es ]] && echo "Lo que AES cambió en" || echo "What AES changed in") <code>$rel</code></summary>"; echo
      echo '```diff'; cat "$upd/$rel.aes-diff"; echo '```'; echo; echo "</details>"
    done
    if [[ -n "$upgrading" ]]; then
      echo; if [[ $lang == es ]]; then echo "### Notas de actualización de estas versiones (en inglés, del CHANGELOG)"; else echo "### Upgrading notes of these versions"; fi
      echo "$upgrading"
    fi
    echo
    if [[ $lang == es ]]; then echo "Merge con **merge commit** (07 §4): mantiene separados la actualización y el commit de los workflows."
    else echo "Merge with a **merge commit** (07 §4): it keeps the update and the workflows' commit apart."; fi
  } > "$body"
  local url=""
  # From the main checkout: the app's credentials are in its .claude/settings.local.json, which is not in git
  # (so not in the worktree).
  if [[ -f "$proj/.claude/scripts/agent-gh.sh" ]] && url=$(cd "$proj" && bash .claude/scripts/agent-gh.sh pr create --base "${base#origin/}" --head "$branch" --title "chore${id:+($id)}: AES $target_v" --body-file "$body" 2>/dev/null); then
    ok "PR opened with the agents' identity: $url"
  elif url=$(cd "$wt" && gh pr create --base "${base#origin/}" --head "$branch" --title "chore${id:+($id)}: AES $target_v" --body-file "$body" 2>/dev/null); then
    warn "PR opened with YOUR identity (the agents' app is not configured): GitHub will not let you approve it; another approver or the administrator's bypass is needed"
    ok "$url"
  else rm -f "$body"; die "the PR could not be opened" "gh pr create --base ${base#origin/} --head $branch"; return 1; fi
  rm -f "$body"
  git -C "$proj" worktree remove --force "$wt" 2>/dev/null; git -C "$proj" worktree prune
  summary+=("$proj|ok|$cur → $target_v: $url${todo:+ (${#todo[@]} point(s) for a person)}")
  return 0
}

summary=(); status=0
for p in "${projects[@]}"; do
  if ! update_one "$p"; then status=1; summary+=("$p|fail|stopped at step $n of $TOTAL (see above)"); fi
done

printf '\n%sSummary%s\n' "$B" "$Z"
for s in "${summary[@]}"; do
  IFS='|' read -r p st msg <<< "$s"
  case "$st" in ok) printf '  %s✓%s %s — %s\n' "$G" "$Z" "$p" "$msg" ;; check) printf '  %s·%s %s — %s\n' "$D" "$Z" "$p" "$msg" ;; *) printf '  %s✗%s %s — %s\n' "$R" "$Z" "$p" "$msg" ;; esac
done
exit $status
