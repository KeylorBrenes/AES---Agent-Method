#!/usr/bin/env bash
# 2.7.0: the flow of PRs (07 §10). The workflows come with the update; the repository's settings, the
# rulesets and the app's key in CI are yours to set, once.
set -uo pipefail
wt=$1
cd "$wt" || exit 0
echo "todo|turn on the flow of PRs on GitHub: your approval merges by itself, open PRs up to date, the merge queue if the repository is an organization's (07 §10)|after merging this PR, in the project: bash .claude/scripts/aes-flow-setup.sh"
echo "ok|aes-flow.yml and aes-queue.yml: they act once aes-flow-setup.sh has run (without the app in CI they only mark conflicts and say what to do)"
