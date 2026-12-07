#!/usr/bin/env bash
# 2.6.2: a short wait in RED, and test helpers shared instead of copied.
set -uo pipefail
wt=$1
cd "$wt" || exit 0
cfg=""
for c in tests/acceptance/playwright.config.*; do if [[ -f "$c" ]]; then cfg=$c; break; fi; done
if [[ -n "$cfg" ]] && ! grep -q AES_EXPECT_TIMEOUT "$cfg"; then
  echo "todo|$cfg does not read AES_EXPECT_TIMEOUT: the RED of every qa/ PR waits the whole assertion timeout per test (05 §2.2)|QA, in the next item or a CH: expect: { timeout: Number(process.env.AES_EXPECT_TIMEOUT ?? <current>) }"
fi
# Helpers declared at the top level of more than one test file of the same suite (05 §3.2). From now on the
# guard fails a new one; the ones already there are moved once, in a struct: CH.
dups=$(git ls-files | grep -E '(^|/)(tests?|specs?|__tests__)/|[._-](test|spec)s?\.' | grep -E '\.(ts|tsx|js|mjs|rs|py)$' | while IFS= read -r f; do
  suite=$(cut -d/ -f1-2 <<< "$f")
  sed -nE 's/^(export[[:space:]]+|pub[[:space:]]+)?(async[[:space:]]+)?(function|fn|def|struct)[[:space:]]+([A-Za-z_][A-Za-z0-9_]*).*/\4/p; s/^(export[[:space:]]+)?const[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*(async[[:space:]]*)?(\(|function).*/\2/p' "$f" \
    | grep -vx main | sort -u | sed "s#^#$suite #"
done | sort | uniq -d | awk '{ n[$1]++ } END { for (s in n) printf "%s: %d, ", s, n[s] }')
if [[ -n "$dups" ]]; then
  echo "todo|test helpers repeated across files (${dups%, }): the guard now fails a new copy, so the next qa/ or task PR that needs one moves it (05 §3.2)|a struct: CH that moves them to each suite's shared module (Playwright: tests/acceptance/support/), with QA for tests/acceptance/"
fi
echo "ok|AES 2.6.2: short RED wait (AES_EXPECT_TIMEOUT) and shared test helpers"
