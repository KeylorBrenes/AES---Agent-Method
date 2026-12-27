#!/usr/bin/env bash
# AES — Confirmed RED is about the feature, not about the environment (ci/red-check.mjs, 05 §2.2). No network, no model.
#
# Usage: bash tests/ci/red.sh
# shellcheck disable=SC2015,SC2016,SC2059  # "test && ok || bad" (ok never fails); literal `…` and $… in what is checked; printf formats from the test
set -uo pipefail
check="$(cd "$(dirname "$0")/../.." && pwd)/profiles/reference/claude-code-subagents/ci/red-check.mjs"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; cd "$tmp" || exit 1
pass=0; failed=0
red() { # red <name> <exit code> <text, or !text> <message of each failed test…>
  local name=$1 want=$2 text=$3 out rc; shift 3
  node -e 'const m = process.argv.slice(1); console.log(JSON.stringify({ suites: [{ title: "s", specs: m.map((message, i) => ({ title: `AC-0${i + 1} x`, tags: [], tests: [{ status: "unexpected", results: [{ status: "failed", duration: 5, error: { message } }] }] })) }] }))' -- "$@" > r.json
  out=$(node "$check" r.json US-001 "${BOOTSTRAP:-0}" 2>&1); rc=$?
  if [[ $rc == "$want" ]] && { [[ "$text" == !* && "$out" != *"${text#!}"* ]] || [[ "$text" != !* && "$out" == *"$text"* ]]; }; then pass=$((pass + 1))
  else failed=$((failed + 1)); echo "  ✗ $name (exit $rc)"; printf '      %s\n' "${out//$'\n'/$'\n      '}"; fi
}
real=$'Error: expect(locator).toBeVisible() failed\n\nLocator: getByText("Nueva cuenta")'
real2=$'Error: expect(received).toBe(expected)\n\nExpected: 201\nReceived: 404'
binary='Error: Compila primero: cargo build --workspace (finanzas-server)'
red "a real RED" 0 "RED confirmed" "$real" "$real2"
red "the binaries are missing (Akashic_finance BUG-011)" 1 "This is not RED" "$binary" "$binary" "$binary"
BOOTSTRAP=1 red "the first enabler, with nothing to build yet" 0 "Bootstrap RED accepted" "$binary" "Error: spawn target/debug/app ENOENT"
BOOTSTRAP=1 red "its tests still have to fail for something" 0 "RED confirmed" "$real"
red "a program that does not exist" 1 "a program that does not exist" "Error: spawn target/debug/app ENOENT"
red "it is not on the first line" 1 "browser is not installed" $'browserType.launch: \nExecutable doesn\'t exist at /home/x/chrome'
red "a dependency" 1 "a dependency" "Error: Cannot find module 'pg'"
red "only one of them" 0 "AC-02 x\" fails because of the environment" "$real" "$binary"
red "an assertion that quotes such a message is a real failure" 0 "!environment" $'Error: expect(received).toContain(expected)\n\nExpected: "ok"\nReceived: "Cannot find module \'pg\'"'
red "a file the feature will create" 0 "RED confirmed" "Error: ENOENT: no such file or directory, open 'informe.csv'"
red "three criteria with one same line" 0 "one common cause" "$real" "$real" "$real"
red "two are not suspicious" 0 "!one common cause" "$real" "$real"
mkdir .claude; echo 'AES_RED_ENVIRONMENT="^Servicio caído"' > .claude/aes.env
red "the project's own sign" 1 "This is not RED" "Servicio caído en 5080"
echo
echo "Confirmed RED: $pass passed, $failed failed."
(( failed == 0 ))
