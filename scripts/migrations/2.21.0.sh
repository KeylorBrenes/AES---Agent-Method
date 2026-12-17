#!/usr/bin/env bash
# AES 2.21.0: what belongs to the machine leaves the project; Codex can be the orchestrator.
set -uo pipefail
wt=${1:?worktree}
echo "ok|AES 2.21.0: Semgrep and Open Code Review are installed once per machine and platform, outside the project (the old .aes/tools/ is no longer used: you can delete it)"
echo "ok|AES 2.21.0: on another machine, or the other system of a shared disk: bash .claude/scripts/aes-machine.sh setup (it changes no versioned file)"
echo "ok|AES 2.21.0: Codex can be the orchestrator (AGENTS.md, .agents/skills/, aes-claude.sh for the roles bound to Claude)"
# .gitattributes is created only where there is none; one without an eol rule for every text file is the person's.
seed="$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents/.gitattributes"
if [[ ! -f "$wt/.gitattributes" && -f "$seed" ]]; then
  cp "$seed" "$wt/.gitattributes"
  echo "ok|.gitattributes: every text file with LF on every system (bash scripts fail with CRLF)"
elif [[ -f "$wt/.gitattributes" ]] && ! grep -qE '^\*[[:space:]].*eol=lf' "$wt/.gitattributes"; then
  echo "todo|.gitattributes has no eol rule for every text file: on Windows, git may check scripts out with CRLF|add the line '* text=auto eol=lf' to .gitattributes"
fi
