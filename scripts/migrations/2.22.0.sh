#!/usr/bin/env bash
# AES 2.22.0: the second review in a job of its own, reused for the same diff; the cheap checks first.
set -uo pipefail
wt=${1:?worktree}
echo "ok|AES 2.22.0: aes.yml runs three jobs: checks, the second review at the same time, and aes (the required check, unchanged: no ruleset changes)"
echo "ok|AES 2.22.0: the second review is reused when the task's diff and context are the same (a label, an approval, a merge of dev), and a critical 'does not compile' never fails CI: the build decides"
echo "ok|AES 2.22.0: ci/validate.sh checks the stack contract first, and aes-ci.sh says red as soon as the job checks fails"
# aes.yml and ci/validate.sh are seeds: a project that adapted them gets the new version next to them.
for f in .github/workflows/aes.yml ci/validate.sh; do
  if [[ -f "$wt/$f.aes-new" ]]; then
    echo "todo|$f was adapted by the project: AES 2.22.0's is in $f.aes-new (aes.yml: the job aes is now checks, plus the jobs ocr and aes). Carry your changes into it and delete the .aes-new|diff $f $f.aes-new"
  fi
done
