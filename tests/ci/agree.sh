#!/usr/bin/env bash
# AES — The instructions and the hooks say the same (aes-agree.mjs, 2.26.0), on the profile as a project gets it, and
# the checker itself: contradictions AES had between its texts and bash-guard.sh are put back and must be found. (What
# each role writes in each branch, role-guard.sh, is a table in hooks.sh.) No network, no model.
# Usage: bash tests/ci/agree.sh
# shellcheck disable=SC2016  # the commands are text for the files, and patterns of sed
set -uo pipefail
profile=$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; failed=0
ok() { pass=$((pass + 1)); }
bad() { failed=$((failed + 1)); echo "  ✗ $1"; [[ -z "${2:-}" ]] || printf '      %s\n' "${2//$'\n'/$'\n      '}"; }
project() { cp -r "$profile/." "$1" && cd "$1" && git init -qb dev && git config user.name Test && git config user.email test@example.org \
  && git add -Af && git commit -qm base && git update-ref refs/remotes/origin/dev HEAD; }
agree() { node .claude/scripts/aes-agree.mjs "$@" 2>&1; }

mkdir "$tmp/p"; project "$tmp/p" || exit 1
if out=$(agree); then ok; echo "  $out"; else bad "the instructions and the hooks of this version do not agree" "$out"; fi
n=$(sed -nE 's/.*: ([0-9]+) commands.*/\1/p' <<< "$out"); if (( ${n:-0} > 200 )); then ok; else bad "it only found ${n:-no} commands: it no longer reads the instructions"; fi
listed=$(agree --list)
for role in orchestrator qa programmer mechanic verifier auditor; do
  if grep -q " $role " <<< "$listed"; then ok; else bad "no command of the $role was checked"; fi
done
if [[ -z "$(git status --porcelain)" && ! -e .aes ]]; then ok; else bad "asking leaves something behind (a refusal counted?)" "$(git status --porcelain; ls -A .aes)"; fi

# finds <name> <file> <text it must say> <a line for the file, or a sed program with ->
A=.claude/agents
finds() {
  local name=$1 file=$2 says=$3 out rc
  if [[ "$4" == - ]]; then sed -i.old -E "$5" "$file" && rm -f "$file.old"; else printf '%s\n' "$4" >> "$file"; fi
  if git diff --quiet; then bad "$name: the case changes nothing"; return; fi
  out=$(agree "$([[ $file == *.md ]] && echo "$file" || echo $A/verifier.md)" $A/qa.md); rc=$?; git checkout -q -- .
  if [[ $rc == 1 && "$out" == *"$says"* ]]; then ok; else bad "$name: rc $rc, without '$says'" "$out"; fi
}
finds "a contract asks to publish" $A/programmer.md "git push origin" 'When done, run `git push origin HEAD`.'
finds "a contract asks for another role's tool" $A/qa.md "aes-probe.sh" 'Look at it with `bash .claude/scripts/aes-probe.sh GET /health`.'
finds "a template of aes-cycle asks a role for it" .claude/skills/aes-cycle/SKILL.md "[programmer] refused" $'**P9 (x):**\n> Finish with `git stash`.'
finds "a project's skill asks to write a protected path" .claude/skills/aes-debugging/SKILL.md "rm ci/validate.sh" 'Then `rm ci/validate.sh`.'
finds "CLAUDE.md sends the orchestrator into a worktree" CLAUDE.md "cd .aes/worktrees" 'Look at it: `cd .aes/worktrees/x`.'
finds "a block of commands" $A/verifier.md "git commit" $'```bash\ngit commit -m x\n```'
finds "a script that is gone" $A/qa.md "does not exist" 'Run `bash .claude/scripts/aes-gone.sh`.'
finds "an option that is gone" $A/qa.md "does not know --gone" 'Run `bash .claude/scripts/aes-map.sh find x --gone`.'
finds "the hook forbids the merge of dev that the contracts ask for (2.9.2)" .claude/hooks/bash-guard.sh "git merge --no-edit origin/dev" - 's/^  \[\[ "\$part" =~ \$own_git_re.*$//'
finds "the hook forbids the verifier to read CI (2.6 to 2.25)" .claude/hooks/bash-guard.sh "gh pr checks" - 's/^  \[\[ "\$part" =~ \$gh_read_re.*$//'
finds "a role without anybody to approve it waits (2.21 to 2.25)" .claude/hooks/bash-guard.sh "approval nobody gives" - 's/AES_HEADLESS/AES_NOBODY/'
finds "settings.json grants what the hooks refuse to everybody" .claude/settings.json "allows \"Bash(gh pr checks --watch" - 's/"Bash\(bash .claude\/scripts\/aes-ci.sh:\*\)"/"Bash(gh pr checks --watch:*)"/'
finds "OpenCode's own rules" opencode.json "opencode.json" - 's/"git merge --no-edit origin\/dev": "allow"/"git merge --no-edit origin\/dev": "deny"/'
printf '%s\n' 'Never `git push` yourself.' >> $A/programmer.md
if out=$(agree $A/programmer.md); then ok; else bad "a command the text forbids may be refused" "$out"; fi

echo; echo "Agreement: $pass passed, $failed failed."; (( failed == 0 ))
