#!/usr/bin/env bash
set -euo pipefail
profile=$PWD/profiles/reference/claude-code-subagents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git init -qb dev "$tmp/project"
cd "$tmp/project"
git config user.name Test
git config user.email test@example.org
cp -r "$profile/.claude" "$profile/AGENTS.md" .
echo .aes/ >.gitignore
echo AES_WT_DEPS=none >.claude/aes.env
git add .; git commit -qm base
git branch qa/ST-001
git update-ref refs/remotes/origin/dev HEAD
s=.claude/scripts
export AES_SESSION_ID=worker
for _ in 1 2; do
  bash "$s/aes-wt.sh" delegate qa/ST-001
  wt=$(echo '{"session_id":"worker"}' | bash .claude/hooks/worktree-create.sh)
  jq -n --arg cwd "$wt" '{session_id:"worker",agent_type:"verifier",$cwd}' | bash .claude/hooks/subagent-gate.sh
  test ! -d "$wt"
  test "$(python3 "$s/aes-lease.py" list)" = '{}'
done
unset AES_SESSION_ID
export CODEX_HOME="$tmp/codex" PATH="$tmp/bin:$PATH"
mkdir -p "$CODEX_HOME/sessions/2026/12/22" "$tmp/bin"
cat > "$tmp/bin/codex" <<'EOF'
#!/usr/bin/env bash
set -eu
case "$*" in
  'login status'|'--version') exit 0 ;;
  'exec --help') echo '--json --sandbox --cd --add-dir --output-last-message --dangerously-bypass-hook-trust --trust'; exit 0 ;;
esac
[[ "$*" == *'--model model-test'* && "$*" == *'model_reasoning_effort=medium'* ]]
mode=first; [[ "$*" == *' resume demo '* ]] && mode=resume
echo "$mode" >> "$CODEX_HOME/calls"
# A resumed session starts with no network and nothing it may write, unless it is told again, before "resume" (2.26.2)
all="$* "; flags="${all%% resume demo *} "
[[ "$flags" == *'--sandbox workspace-write '* && "$flags" == *'network_access=true '* ]]
# Codex leaves a worktree's own git directory read-only unless it is named (2.26.1): no commit, and no Semgrep baseline
[[ "$flags" == *"--add-dir $(git rev-parse --absolute-git-dir) "* ]]
[[ "$flags" == *"--add-dir $(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/.aes/locks "* ]]
while [[ $1 != --output-last-message ]]; do shift; done
echo '{"type":"thread.started","thread_id":"demo"}'
echo '{"type":"turn_context","payload":{"model":"model-test"}}' >> "$CODEX_HOME/sessions/2026/12/22/run-demo.jsonl"
sleep 0.2
if [[ $mode == resume ]]; then
  if [[ $CASE == failure ]]; then exit 1; fi
  if [[ $CASE == twice ]]; then
    echo 'BLOCKED' > "$2"
    echo '{"type":"turn.completed","usage":{}}'
    exit 0
  fi
  echo 'Status: PASS' > "$2"
  echo changed > qa-result
else
  grep -q 'Delegated AES roles' AGENTS.md
  echo "Status: BLOCKED $CASE" > "$2"
fi
echo '{"type":"turn.completed","usage":{"input_tokens":7}}'
EOF
chmod +x "$tmp/bin/codex"
for CASE in 'permission denied' failure twice empty; do
  export CASE
  rm -f "$CODEX_HOME/calls" "$CODEX_HOME"/sessions/*/*/*/run-demo.jsonl
  rc=0
  bash "$s/aes-codex.sh" run qa qa/ST-001 --model model-test --effort medium > "$tmp/log" 2>&1 || rc=$?
  case "$CASE" in
    'permission denied') test "$rc" = 3 && test "$(wc -l < "$CODEX_HOME/calls")" = 1 || exit 1 ;;
    failure) test "$rc" = 4 ;;
    twice) test "$rc" = 3; test "$(wc -l < "$CODEX_HOME/calls")" = 2; grep -q 'Second empty' "$tmp/log" ;;
    empty) test "$rc" = 0 || { cat "$tmp/log"; exit 1; }; grep -q 'model-test→model-test' .aes/costs.csv ;;
  esac
done
git remote add origin git@example.invalid:project.git
python3 "$s/aes-preflight.py" --install
test "$(git config --local core.sshCommand)" = 'ssh -o ServerAliveInterval=30'
git config core.sshCommand custom
python3 "$s/aes-preflight.py" --install
test "$(git config --local core.sshCommand)" = custom
echo 'ST-001 checks passed'
