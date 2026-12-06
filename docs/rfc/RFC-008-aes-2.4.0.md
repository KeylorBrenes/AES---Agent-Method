# RFC-008 — AES 2.4.0: ceremony in proportion to risk

**Status:** Accepted (2026-12-05).
**Base:** AES 2.3.1
**Expected change type:** MINOR. Projects upgrade with `install-aes.sh --upgrade`; the workflow seed changes and there are two new seeds (`ci/audit.sh`, `.github/workflows/aes-audit.yml`).

## Evidence: CH-002 in aes-todo

A registry advisory (`cross-spawn`, `minimatch`, both dev dependencies of eslint) turned red `npm audit` in CI. That blocked PR #41, which only changed five lines of documentation. The fix was six lines of `package-lock.json`, and it took **about an hour** of the owner's time:
- 45 min of the item itself;
- the rest unblocking #41 and the close.

Where it went (retrospective of CH-002, P1–P6):

| | |
|---|---|
| Artifacts | a story of 41 lines, a task of 52, an acceptance plan of **201** and a check of **122** lines for two version numbers |
| Roles | QA (returned once), the mechanic, the verifier: **9.5 min**, re-running the full regression, `validate.sh` and a manual API test, all already run by CI on the same commit |
| Owner | three decisions and two merges (the item, the close) |
| Harness | Write denied in `.claude/worktrees/` by the desktop app; the mechanic's gate compared against `origin/dev`; the verifier could not read CI; OpenCode's metrics counted commands as model time |
| Cost | Claude 5.74 USD (Opus 76 %), OpenCode 0.06 USD |

The models were not the bottleneck: DeepSeek generated 250–410 tokens/s. The owner's complaint: "not 2 minutes, but an hour is excessive for something so small".

## Changes

1. **T0 maintenance lane (04 §10).**
   - A change with no behaviour (dependency updates within the declared ranges, configuration, documentation) is **one PR**: `chore/<ID>-<slug>` into `dev`, carrying its backlog row already `Accepted`.
   - The description is the specification, CI is the check and the merge is the acceptance.
   - No story file, QA, `.verify`, verifier or close PR.
   - CI recognises the branch (kind `maintenance`), runs build, tests and regression, and warns if it changes code.
   - The target is minutes.
2. **The dependency audit blocks only what it should (07 §5).**
   - It blocks when the PR changes manifests or lockfiles, in a release and on pushes. On any other PR it warns.
   - A weekly audit of `dev` (`aes-audit.yml`) opens an issue, so advisories arrive as a T0 item, not in the middle of other work.
   - `ci/audit.sh` is the project's seed, like `validate.sh`.
3. **Proportionality in T1.**
   - A chore's or a defect's check is a few lines and checks only what must stay true, because it goes into the regression suite.
   - There is no acceptance plan without new acceptance tests.
   - A T1 without failures closes with its metrics row.
4. **The verifier does not repeat CI (06 §9).**
   - CI's result on **the same commit** is evidence, read by the verifier itself. A hook exception lets it run read-only `gh run view|list`, `gh pr view|checks|diff`.
   - It still re-runs the task's criteria checks and does the manual test when there is behaviour; a change with no behaviour needs none.
   - This saves minutes in every task, not only in maintenance.
5. **Harness.**
   - Worktrees move to `.aes/worktrees/`; old ones are still found and closed.
   - `aes-base.sh` returns the branch a task was opened from (recorded by `aes-wt.sh`), so the gates compare against it.
   - `aes-metrics.mjs` subtracts tool time from OpenCode's model time.
   - The mechanic validates only its area; the gate runs the full validation once.
   - A hole closed: `bash .claude/scripts/agent-gh.sh` was not blocked for subagents (its path did not match the pattern).
6. **The orchestrator's model per track.** T0/T1 may run on the standard model (a recommendation in the profile). There is no design to decide there, and the orchestrator on Opus was three quarters of CH-002's cost.

## Not adopted

- **Skipping CI for T0.** CI is the check that replaces everything else: it stays complete, regression included, because a dependency update can break behaviour.
- **Accepting the programmer's validations.** The verifier still checks evidence independent of the programmer: CI's, which runs from the protected branch's scripts.

## Measurement

The next advisory or configuration change in aes-todo as T0: time from the start to the merge (target: under 15 minutes) and the owner's interventions (target: one, the merge). Also the verifier's minutes per task in the next story, compared with US-002's.
