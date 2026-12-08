#!/usr/bin/env bash
# 2.7.3: no test waits for real time (05 §2.7). The guard rejects new ones; the old ones are listed.
set -uo pipefail
cd "${1:-.}" || exit 0
hits=$(git ls-files | grep -E '(^|/)(tests?|specs?|__tests__)/|[._-](test|spec)s?\.' | grep -vE '\.verify$|(^|/)(fixtures|support|common|helpers)/' \
  | xargs grep -lE "waitForTimeout\(|thread::sleep\(|tokio::time::sleep\(|time\.sleep\(|Thread\.sleep\(|[\"']\+?-?[0-9]*\.[0-9]+ *seconds?[\"']" 2>/dev/null | head -n 8 | tr '\n' ' ')
# Rust keeps unit tests inside the source files (#[cfg(test)]): sub-second offsets from "now" there.
hits+=$(git ls-files '*.rs' | xargs grep -lE "[\"']\+?-?[0-9]*\.[0-9]+ *seconds?[\"']" 2>/dev/null | grep -vF -e "$hits" | head -n 4 | tr '\n' ' ')
if [[ -n "$hits" ]]; then
  echo "todo|tests that wait for real time (05 §2.7), already there: $hits|a defect or chore that passes the clock as a parameter (the guard only rejects new ones)"
fi
echo "ok|AES 2.7.3: the guard rejects new tests that wait for real time"
