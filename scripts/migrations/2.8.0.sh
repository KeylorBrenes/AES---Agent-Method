#!/usr/bin/env bash
# 2.8.0: the aes-harness checklist; ci/aes-comment-width.sh.
set -uo pipefail
echo "todo|run the aes-harness skill in audit mode: a table of what the project already does and one chore per gap (CI speed, local checks, flaky tests, collisions)|ask the orchestrator: \"run aes-harness in audit mode\""
echo "todo|if the project has a width for comments, call ci/aes-comment-width.sh from stack_validate in ci/stack.sh, so validate.sh catches it locally|a spec/ PR with the aes-stack skill"
