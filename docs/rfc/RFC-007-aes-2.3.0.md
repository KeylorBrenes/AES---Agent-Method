# RFC-007 — AES 2.3.0: integrating without turning `dev` red, and the harness US-002 exposed

**Status:** Accepted (2026-11-29).
**Base:** AES 2.2.0
**Expected change type:** MINOR. Projects upgrade with `install-aes.sh --upgrade`. Two changes may stop a project that worked before, on purpose: `aes-doctor.sh` now fails when a mandatory section of the profile is missing, and a `qa/` PR fails if it turns red the regression of an accepted item.

## Evidence: US-002 in aes-todo

US-002 (log in) took about **3 h 25 min** against US-001's 3 h 50 min, at about the same cost (20.43 USD of Claude, 92 % of it the orchestrator on Opus; 0.16 USD of OpenCode). The code was the smallest part:
- TASK-001 had one FAIL cycle, whose error was in the design note;
- TASK-002 passed the first time;
- the verifier's diff coverage (2.2) reached 100 % in both, and the manual test found what nobody had specified.

Most of the time went into integration. **7 of the 10 CI runs failed, none because of the code** (retrospective P1–P14, FL-008…FL-020). One decision explains most of it:
1. D-05 made QA change two regression tests of the accepted US-001, in the story's PR, to expect US-002's screen.
2. Once that PR was merged, `dev` was red.
3. That caused a circular block: TASK-001 could not pass CI without TASK-002, and TASK-002's PR only opened after TASK-001 was merged.
4. The way out was integrating both tasks together, which ran into a guard that accepted only one surface and a budget that counted Rust's inline unit tests as production (504 lines where there were about 235).
5. Finally, the protection of `dev` blocked even a specification PR.

The owner described it as "confusing and critical" and asked for this iteration before the next story.

## Block 1 — integrating without `dev` red

- **P1 (03 §8).** A story's PR does not turn red the regression of an accepted item.
  - When a story replaces an accepted behaviour, the old assertion is rewritten neutral: the invariant that still holds, after a positive anchor.
  - The new behaviour is tested in the new story's suite.
  - CI runs the regression of accepted items on `qa/<ID>` and fails if it turns red. The rule is in QA's contract, the design note and `aes-cycle`.
  - This removes the cause of US-002's circular block, not only its symptom.
- **P2 (04 §5). Integration groups, as an exception.**
  - A branch `task/<ID>/TASK-001+TASK-002` takes the union of the surfaces and of the criteria, and the sum of the budgets.
  - The guard requires the tasks to be linked by `Depends on:`.
  - `aes-graph.mjs` warns before `Ready` about the two splits that lead there: a contract dependency on a task whose criteria are not `none`, and one criterion in two tasks.
  - It is an exception: the owner proposed "dynamic branches" (D-09). We keep its cheap part, but a group is a finding and not the normal path, because integrating tasks together by default brings back the unreviewable PRs of US-001.
- **P5. `aes:budget-approved` survives a small fix.** A new commit keeps the label if it adds at most 10 % of the budget in production (`--keep-budget`, the same mechanism `aes:deps-approved` already had).

## Block 2 — budgets and the size of a PR (04 §3)

- **P4.**
  - Production no longer counts blank lines or comment-only lines.
  - Tests include those in the code's own file (`AES_INLINE_TESTS_RE`, Rust's `#[cfg(test)]` by default).
  - On TASK-001 of US-002 the count goes from 504 to 242, close to the orchestrator's 235.
- **Test budget** per task (`**Test budget:** N`).
  - It only warns: a limit on tests would push towards writing fewer, and their volume is mostly decided by the note.
  - The owner asked for it, after seeing budgets broken "because of the tests".
- **Review limit** for the whole PR (`AES_REVIEW_LIMIT`, 800 lines): above it, a warning. Production stays the only hard limit.

## Block 3 — the harness on Windows and in parallel

- **P3. Worktrees** (`aes-wt.sh`).
  - `open` never returns a folder that is not a real worktree.
  - A leftover folder from a half-finished removal (FL-019: `git -C` on it fell back to the main checkout on `dev`) is pruned and removed. If Windows refuses, it is moved aside, or the script stops.
  - `close` removes the folder even when `git worktree remove` fails with "Invalid argument".
- **P10. Dependencies in a new worktree.** `open --deps`, used by `aes-oc.sh` and the subagents' worktree hook, runs `npm ci --prefer-offline` in each folder with a tracked `package-lock.json`, or the project's `AES_WT_DEPS`.
- **P9. The servers lock in the commands themselves.** `run-verify.sh` takes it by itself locally, and the profile tells the project to put it in the acceptance package's `test` script. US-002's collision on port 5080 came from a run without it.
- **P13. A hook stops the orchestrator from `cd`-ing into a worktree.**
- **P8. Semgrep at a fixed version for every role and CI** (`aes-semgrep.sh`, `AES_SEMGREP_VERSION`), installed by `aes-doctor.sh` in `.aes/tools/`. Before, the local SAST depended on who ran the task.

## Block 4 — gates that fail instead of warning

- **P6.** `aes-doctor.sh` fails if a mandatory section of the profile is missing. It finds them by their standard reference, so it works in either language. `aes-cycle` treats it as a gate.
- **P7.** When the note asks for `aes-security-review`, the programmer's report carries a "Security review" section. In OpenCode, `aes-oc.sh` resumes the session once to do it, then fails the gate.
- **P14.** The second review leaves a comment on the PR also when it does not run, with the reason.
- `aes-note.sh failure` requires its four fields. With three, the orchestrator's controls had ended up under "Detected by" in thirteen entries.
- **P11, P12.**
  - A stored value is compared with the normalization it was stored with: a design-note rule, a programmer rule and a `CLAUDE.md` convention.
  - An absence is asserted after a positive anchor (05 §2.6).

## Block 5 — experiments, integrated and off

The owner proposed, before US-002, several agents splitting a story's work and several orchestrators on independent items, "like a company". Both go in now, so they are ready, but **off**: they are tried only after blocks 1–4 have worked in a normal story, because more parallelism on top of a red `dev` multiplies the blockage. CH-001 already ran beside US-002 without a plan, and could not close while `dev` was red.

- **Several QA agents** (`AES_PARALLEL_QA=N`): one per group of criteria, each with its own test files, on local branches merged into `qa/<ID>`.
- **Several orchestrators** (`AES_PARALLEL_ITEMS=1`, 04 §11):
  - `aes-items.mjs` lists the items whose requirements are accepted and that nobody has (a branch or a reservation), and reserves one.
  - Rules for what independent items still share:
    - close documents only at close, after bringing in `dev`;
    - migrations with a timestamp version, with a new guard check that fails on a repeated version;
    - project-wide decisions as ADR proposals;
    - `dev` green as a precondition.

On cost, the owner is right: separate items are separate contexts, so the work costs about the same, and each agent adds its fixed start. What has to be measured is coordination: conflicts, contradictory decisions and the owner's queue.

## Not adopted

- Making integration groups the normal path (D-09 as proposed). See block 1.
- A hard limit on tests.
- Disabling the protection of `dev` for the owner. Bypassing it would have hidden P1; the fix is not turning `dev` red.

## Measurement

The next normal story in aes-todo, against US-001 and US-002:
- wall-clock;
- CI runs that failed for something other than the code;
- the owner's interventions;
- the budget approvals needed.

Then, and only then, the two experiments.
