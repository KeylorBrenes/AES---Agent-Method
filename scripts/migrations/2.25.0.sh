#!/usr/bin/env bash
# 2.25.0: ci/stack.sh must have stack_task (the tests a task's change can break, run by the role's gate). A Rust
# workspace gets it here; for another stack the update stops, because without it every later CI would fail.
set -uo pipefail
cd "$1" || exit 0
[[ -f ci/stack.sh ]] || exit 0
# The merge of the seeds may have just brought AES's example, which is for a web/ folder. Without one it would validate
# everything on every task: it is not this project's.
if sed -n '/^stack_task() {/,/^}/p' ci/stack.sh | grep -qF "'^web/'" && [[ ! -d web ]]; then
  awk '/^# What a task.s change can break, for the end of/ { skip = 1 } !skip { print } skip && /^}/ { skip = 0 }' ci/stack.sh > ci/stack.sh.new
  cat ci/stack.sh.new > ci/stack.sh; rm -f ci/stack.sh.new
fi
if bash ci/stack.sh functions 2>/dev/null | grep -qx stack_task; then echo "ok|ci/stack.sh already has stack_task"; exit 0; fi
line=$(grep -nE "^# -+ end of the project's declaration|^files_of\(\)|^case " ci/stack.sh | head -n1 | cut -d: -f1)
if [[ -f Cargo.toml && -n "$line" && " $(bash ci/stack.sh declared 2>/dev/null | sed -n 's/^ecosystems: *//p') " == *" cargo "* ]]; then
  { head -n "$((line - 1))" ci/stack.sh
    cat <<'EOF'

# What a task's change can break: its crates and every crate that depends on them (ci/aes-crates.sh). The role's gate
# runs it when the programmer ends; CI runs everything. $1 is the task's base.
stack_task() {
  local crates
  crates=$(bash ci/aes-crates.sh "$1") || return 1
  if [[ "$crates" == all ]]; then stack_validate; return; fi
  if declare -F stack_quick >/dev/null; then stack_quick || return 1; fi
  [[ -n "$crates" ]] || return 0
  # shellcheck disable=SC2086  # several -p <crate>
  cargo clippy $crates --all-targets --locked -- -D warnings || return 1
  # shellcheck disable=SC2086
  cargo test $crates --locked || return 1
}

EOF
    tail -n "+$line" ci/stack.sh; } > ci/stack.sh.new && cat ci/stack.sh.new > ci/stack.sh; rm -f ci/stack.sh.new
  if bash ci/stack.sh functions 2>/dev/null | grep -qx stack_task; then
    echo "ok|stack_task added to ci/stack.sh: a task's gate tests its crates and those that depend on them"
  else echo "fail|stack_task could not be added to ci/stack.sh|add it by hand (skills/aes-stack/SKILL.md, stack_task)"; fi
else
  echo "fail|ci/stack.sh has no stack_task, which 2.25.0 requires: every CI after the update would fail|add it first in the project, in a spec/ PR (recipes per stack: skills/aes-stack/references/ecosystems.md, 'stack_task'), and update again"
fi
