#!/usr/bin/env bash
# AES — Portability tests (2.21.0): what belongs to the machine, on the system this runs on (CI: Linux and
# Windows). Each check builds a small project from the reference profile in a temporary folder.
#
#   1. aes-machine.sh: the platform, the user's cache, the app's key found from the other system's path;
#   2. aes-doctor.sh --only machine [--fix]: line endings, node_modules of another platform, worktrees by
#      relative paths (the folder moved, as when another system mounts it elsewhere);
#   3. Codex as the orchestrator: AGENTS.md and .agents/skills installed; codex-guard guards the orchestrator;
#   4. aes-claude.sh runs a role headless (a fake claude) and passes its gate.
#
# Usage: bash tests/portability/run.sh
set -uo pipefail
AES=$(cd "$(dirname "$0")/../.." && pwd)
PROFILE=$AES/profiles/reference/claude-code-subagents
pass=0; failed=0
ok() { echo "  ✓ $*"; pass=$((pass + 1)); }
no() { echo "  ✗ $*"; failed=$((failed + 1)); }
check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else no "$d"; fi; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_CACHE_HOME="$tmp/home/.cache" XDG_CONFIG_HOME="$tmp/home/.config" LOCALAPPDATA="$tmp/home/AppData/Local"
mkdir -p "$HOME"
git config --global user.name ci; git config --global user.email ci@example.com; git config --global init.defaultBranch dev

new_project() {  # new_project <dir>: AES installed by install-aes.sh, committed on dev
  git init -q "$1"
  bash "$AES/scripts/install-aes.sh" "$1" >/dev/null 2>&1 || { echo "install-aes.sh failed"; return 1; }
  printf 'node_modules/\n.aes/\ntarget/\n.claude/settings.local.json\n' >> "$1/.gitignore"
  printf 'a\nb\n' > "$1/a.txt"
  git -C "$1" add -A && git -C "$1" commit -qm init
}

echo "Platform"
# shellcheck disable=SC1091
source "$PROFILE/.claude/scripts/aes-machine.sh"
plat=$(aes_platform); echo "  · $plat, cache $(aes_cache_dir)"
case "${RUNNER_OS:-}" in
  Windows) check "Windows is recognised" test "$(aes_os)" = windows ;;
  Linux) check "Linux is recognised" test "$(aes_os)" = linux ;;
  macOS) check "macOS is recognised" test "$(aes_os)" = darwin ;;
esac
check "the tools go to the user's cache, per platform" bash -c "[[ '$(aes_tools_dir)' == *'/tools/$plat' && '$(aes_tools_dir)' != *'/.aes/'* ]]"
mkdir -p "$HOME/.aes"; echo key > "$HOME/.aes/aes-agent.pem"
check "the key from the other system's path is found in ~/.aes" test "$(aes_app_key 'C:/Users/someone/.aes/aes-agent.pem')" = "$HOME/.aes/aes-agent.pem"
# shellcheck disable=SC2088  # the literal ~ is what settings.local.json holds
check "~ in the key's path works" test "$(aes_app_key '~/.aes/aes-agent.pem')" = "$HOME/.aes/aes-agent.pem"
mkdir -p "$XDG_CONFIG_HOME/aes"; printf 'AES_APP_ID=42\nAES_APP_PRIVATE_KEY="~/.aes/aes-agent.pem"\n' > "$XDG_CONFIG_HOME/aes/app.env"
check "app.env is read without sourcing it" test "$(aes_config_get AES_APP_ID)" = 42

echo "A new project"
p="$tmp/proj"; new_project "$p" || exit 1
check "AGENTS.md installed" grep -q CLAUDE.md "$p/AGENTS.md"
check "AES's skills in .agents/skills for Codex" test -f "$p/.agents/skills/aes-cycle/SKILL.md"
check "the same skills as .claude/skills" diff -r "$p/.claude/skills/aes-cycle" "$p/.agents/skills/aes-cycle"

echo "This machine (aes-doctor.sh --only machine)"
cd "$p" || exit 1
git worktree add -q .aes/worktrees/x -b x 2>/dev/null
printf 'a\r\nb\r\n' > a.txt
other=linux; [[ "$(aes_os)" == linux ]] && other=win32
mkdir -p "web/node_modules/@esbuild/$other-x64"
printf '{"name":"w","version":"1.0.0"}' > web/package.json
printf '{"name":"w","version":"1.0.0","lockfileVersion":3,"packages":{"":{"name":"w","version":"1.0.0"}}}' > web/package-lock.json
git add web/package.json web/package-lock.json && git commit -qm web
out=$(bash .claude/scripts/aes-doctor.sh --only machine 2>&1)
check "line endings: seen" grep -q "differ only in line endings" <<< "$out"
check "node_modules of another platform: seen" grep -q "installed by another system" <<< "$out"
out=$(bash .claude/scripts/aes-doctor.sh --only machine --fix 2>&1); printf '    %s\n' "${out//$'\n'/$'\n    '}"
check "line endings: restored" test -z "$(git status --porcelain -- a.txt)"
check "node_modules: reinstalled for this platform" test ! -d "web/node_modules/@esbuild/$other-x64"
gv=$(git --version | sed -nE 's/^git version ([0-9]+)\.([0-9]+).*/\1\2/p')
if (( gv >= 248 )); then
  check "worktrees linked by relative paths" grep -q '^gitdir: \.\.' .aes/worktrees/x/.git
  cd "$tmp" || exit 1; mv proj moved; cd moved || exit 1
  check "the folder moved (another system's mount): the worktree still works" git -C .aes/worktrees/x status
  p="$tmp/moved"
else
  echo "  · git $(git --version | cut -d' ' -f3): relative worktrees need 2.48 (skipped)"
fi
check "no versioned file changed" test -z "$(git status --porcelain --untracked-files=no)"

echo "Codex as the orchestrator: its hooks"
patch_json() { printf '{"tool_name":"apply_patch","cwd":"%s","tool_input":{"command":"*** Begin Patch\\n*** Add File: %s\\n+x\\n*** End Patch"}}' "$p" "$1"; }
check "it cannot write code" bash -c "! printf '%s' '$(patch_json src/x.rs)' | bash .claude/hooks/codex-guard.sh"
if printf '%s' "$(patch_json src/x.rs)" | bash .claude/hooks/codex-guard.sh >/dev/null 2>&1; then
  echo "    cwd $p · root $(git rev-parse --show-toplevel)$(command -v cygpath >/dev/null && echo " · long $(cygpath -m -l "$p")")"
fi
check "it can write documentation" bash -c "printf '%s' '$(patch_json docs/x.md)' | bash .claude/hooks/codex-guard.sh"
check "it cannot cd into a worktree" bash -c "! printf '%s' '{\"tool_name\":\"exec_command\",\"cwd\":\"$p\",\"tool_input\":{\"cmd\":\"cd .aes/worktrees/x && ls\"}}' | bash .claude/hooks/codex-guard.sh"

echo "aes-claude.sh (a role headless, with a fake claude)"
mkdir -p "$tmp/bin"
cat > "$tmp/bin/claude" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  --help) echo "--print --agent --model --effort --output-format --permission-mode --resume --allowedTools"; exit 0 ;;
  --version) echo "0.0.0 (fake)"; exit 0 ;;
esac
echo "$AES_ROLE" > "$HOME/role-seen"
echo doc > notes.md && git add notes.md && git commit -qm "docs: notes"
printf '{"type":"result","is_error":false,"session_id":"s1","num_turns":2,"result":"**Proposed status:** READY","usage":{"input_tokens":1,"output_tokens":1},"total_cost_usd":0}\n'
EOF
chmod +x "$tmp/bin/claude"
check "preflight hook installed" python3 .claude/scripts/aes-preflight.py --check-hook
git clone -q --bare . "$tmp/origin.git" && git remote add origin "$tmp/origin.git" && git fetch -q origin
out=$(PATH="$tmp/bin:$PATH" bash .claude/scripts/aes-claude.sh run mechanic chore/CH-001-notes -- "notes" 2>&1); rc=$?
check "it ran and passed its gate" test "$rc" = 0
check "the role saw AES_ROLE" test "$(cat "$HOME/role-seen" 2>/dev/null)" = mechanic
check "its commit is on the branch" git log --oneline -1 chore/CH-001-notes
[[ $rc == 0 ]] || echo "$out" | tail -n 15 | sed 's/^/    /'

echo
echo "Portability ($(aes_platform)): $pass passed, $failed failed."
(( failed == 0 ))
