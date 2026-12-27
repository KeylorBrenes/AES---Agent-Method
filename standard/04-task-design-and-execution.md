# 04 — Task design and execution

## 1. Purpose of a task

A task turns part of an approved user story or enabler into a concrete, checkable change. It is not an open instruction such as "finish the module" or "improve the code".

## 2. Mandatory fields

Every task ready to run MUST specify:

- ID and a result-oriented title;
- the related user story/enabler;
- goal and expected result;
- included scope and relevant exclusions;
- dependencies and contracts it must respect;
- track (02 §8);
- **change surface**: file globs the task may modify;
- constraints and permissions;
- **exact validation commands** (not descriptions such as "run the relevant tests");
- **affected regression tests** (test map), when they can be generated or inferred;
- **criteria it turns green**: the criterion (or defect) IDs this task satisfies. The task's CI runs only those plus the regression suite; the **last** task of the story runs the whole story (05 §12). A single-layer task (§3) declares `none` and turns green the technical tests its design note lists;
- **production budget**, a limit (02 §6), and an estimate for tests;
- **commit plan**: the order of the commits, one per criterion or per piece of the design note, each with its tests, so that each can be reviewed on its own;
- **model level** (06 §12.1): standard by default, or a higher level with its reason;
- **design note** (10 §5) in T2/T3: pieces, responsibilities, pattern (or absence of a pattern) and what is not done;
- if the task introduces a **state** (error, loading, editing), the transitions that create it and those that clear it;
- completion condition.

The change surface is not a suggestion: CI compares the diff against it (05 §10). A file modified outside the surface is a `FAIL` unless there is a recorded approval. The surface is published on the protected branch **before** the task is delegated, so the programmer cannot widen it.

### Why exact commands and not process instructions

The TDAD study (Alonso, Yovine and Braberman, arXiv:2603.17973; master's thesis, Universidad ORT Uruguay) measured that adding generic TDD instructions to an agent's guidance increased its regression rate from 6.08% to 9.94%, while giving it a map of which tests each file affects reduced it to 1.82%. The study used an open model (Qwen3-Coder 30B) and only Python, so AES does not adopt the figure but the principle: **concrete structural information instead of generic procedures**.

## 3. Size and divisibility

A task is small enough if an agent can understand its goal, implement it, inspect the diff and run its validation without having to accept several independent results as one indivisible block.

A story has **at most 3 tasks**. If it does not fit, the story is too large and is split (02 §3.1, §10), instead of making larger tasks.

Tasks are split **by criteria** by default (vertical slices that turn criteria green). When a criterion does not fit in the production budget end to end, it is split **by layer**: the earlier tasks (for example, the server) turn green the technical tests their design note lists, with `none` in their criteria file, and the task that completes the slice turns the criterion green. Without that option, a criterion with an interface forced server and web into a single task: in aes-todo, US-001's first task reached 2075 lines (FL-007).

The production budget is a limit (02 §6). The orchestrator estimates it **per piece** of the design note, both ends of a new function included (server and web) and the test cases the note requires; if the sum goes over the limit, the task is split before `Ready`, not justified afterwards.

How lines are counted (2.3): production is the lines added outside tests, dependency files, documentation and generated code, **without** blank lines or comment-only lines. Tests include the ones that live in the code's own file (Rust's `#[cfg(test)]` modules, by convention in the same file): in aes-todo, counting them as production gave 504 lines where there were about 235, and the owner had to approve the budget three times.

Each task also has a **test budget**: an estimate of the lines of the cases its note requires. Going over it only **warns**: a limit on tests would push towards writing fewer of them, and their volume is mostly decided by the note. What the owner has to read is the whole PR, so above a **review limit** (production plus tests, 800 lines by default, in the profile) CI also warns. Both warnings are signals for splitting the next item better, not reasons to stop this one.

A role does not wait for an approval it cannot obtain: a missing label (dependencies, markers, budget) is a **pending approval**, not `BLOCKED`. The programmer whose necessary code exceeds the budget finishes the task and reports the figures and where the task could be split; past twice the budget with work left, it stops and reports. The orchestrator asks the human for every label the PR needs at once, or splits the task. CI stays red until one of the two happens. A dependency the item's approved file declares is not asked for (2.26.0). In Akashic_finance (US-003), a programmer stopped at 394 lines over a budget of 300 because its contract called this `BLOCKED`, while the guard only had the label pending.

**When the human keeps only the two ends of an item (00 §8, 2.26.0), an overrun is not asked for: it is reviewed.** The owner of two projects gave that approval every time, and each one cost a second run of CI and a wait. Instead, before it delivers, the programmer reads its own diff once for what can go, takes it out and records in a commit what went and why the rest is needed. CI counts the lines before and after by itself and refuses an overrun without that record, or one that grew after it. A smaller result is not required: requiring it would reward removing validation, error handling or tests, which is forbidden, and the verifier checks the record against the diff. Past twice the budget the orchestrator splits the task or says in the PR why not. The human sees the overruns at the demo.

The owner's approval of a budget overrun holds for the commits it saw and for a small fix on top (at most 10 % of the budget in new production); a larger change asks for it again.

Signals to split:

- more than one observable result with no necessary dependency;
- logic, interface, migration and deployment grouped only for convenience;
- several modules or contracts modified with no common reason;
- many acceptance conditions that can fail independently;
- high technical uncertainty;
- being unable to describe a focused test.

Do not split until the tasks become artificial, valueless or dependent on speculative details. Keep technical cohesion and an executable sequence.

## 4. Execution contract

The programmer receives a bounded context package: the approved story, the task, the related criteria, the relevant architecture/ADRs, API/data contracts and the project's conventions.

The programmer MUST:

1. **run the existing suite first** and record the baseline (tests that were already failing before touching anything), so as not to "fix" pre-existing failures or take credit for them;
2. inspect the relevant code before changing it;
3. briefly describe the approach when the change is not trivial;
4. implement only the task's scope, within its change surface;
5. add or adjust the technical tests it is allowed to, following RED/GREEN/REFACTOR where it applies (05 §3);
6. separate structural and behavioural commits (§8);
7. run the task's exact validation commands;
8. inspect its own diff to detect unrelated files or changes;
9. leave the environment as it found it: no server, process or data that the next role could take as its own (06 §10);
10. deliver a report with modified files, tests run, results, risks and decisions/assumptions.

The programmer MUST NOT:

- modify approved criteria or protected acceptance tests;
- alter CI, permissions, policies or agent configuration to make its task easier;
- hide, skip or silence failing tests;
- widen the scope with unrelated refactors, or make drive-by edits inside it: reworded comments, renames, reformatting or extra checks the task does not need. Every changed line traces to the task (2.13.0, after Karpathy's guidelines on LLM coding: "surgical changes");
- add dependencies without justification and the required approval;
- hand-edit code generated by tools (for example, migrations): it is regenerated;
- introduce a pattern, an abstraction or a piece the design note does not contemplate: if it thinks one is needed, it stops with `BLOCKED` and the design question;
- remove a guard marker it did not write (for example, a `#pragma` in generated code) so the control stops flagging it: it reports it;
- claim that something works without evidence of execution.

## 5. Dependencies and parallelism

Tasks may run in parallel only if their files, contracts and dependencies allow independent work. The orchestrator must identify write conflicts and define the integration.

Separate branches or worktrees SHOULD be used for concurrent agents. Two agents writing to the same files at the same time without explicit coordination is not allowed.

**The task graph.** Each task declares what it depends on, with three possible values:

- `none`: it can start at once;
- a task: it needs that task's code, so it starts after that task is merged;
- a task's **contract**: it only needs the interface the design note fixes (an API's shape, a type's signature). It starts at once, against the contract, and its PR opens once the dependency is merged and the branch is updated with the integration branch, because its CI needs both.

The orchestrator runs at the same time every task whose dependencies are met and whose change surfaces are disjoint, each in its own branch and checkout. Whether two surfaces can touch the same file is checked by a script, conservatively, not by judgement: if it cannot rule out an overlap, they do not run together. While the verifier checks one task, the programmer is already on the next one (**pipeline**): the waits of the cycle overlap instead of adding up. In aes-todo, US-001 spent most of its 3 h 50 min in serial waits (RFC-005).

Rules:

- **One task, one programmer.** A task is the smallest unit, with one surface: if its work can be shared out, it was two tasks, and the orchestrator splits it.
- **Two tasks of an item that share files are stacked, not queued** (2.25.0). When the first one's work is finished and only its CI, its verification and its merge are missing, the second one starts from it, on its own branch. The guard compares it with the first one until that merges, so its surface and its budget count only its own changes. Its PR declares the dependency, its CI cannot pass before the first one is merged, and it is verified after that. A task is not stacked on one with an open design question, and a stack has two levels at most: a parent that is redone redoes its children.
- **After each merge**, every other open task branch of the item is updated with the integration branch (a merge, not a rebase; automatic since 2.7, 07 §10) and its CI runs again. Its verification still holds if the update was clean and CI is green; a conflict or a red CI calls for a re-verification. A conflict also means the surfaces were not disjoint: it is a harness finding.
- **Shared machine resources** (ports, a database file, a build directory) are not isolated by worktrees. The commands that use them run under a lock that every checkout shares, so roles take turns for them instead of failing with a false `FAIL`; the end-of-role check does not blame a role for resources held under that lock.
- **Ports are not a shared resource** (2.7.1). Each run with servers gets its own: the defaults for the first, free ones for the others, which what starts a server and the acceptance tests read from the environment (`AES_PORT_<default>`), and its own temporary database. A shared database would not do, relational or not: each branch can bring migrations the other branch's server does not know. What stays shared is the machine (builds, browsers), so a limited number of runs go at once (two by default), and the lock keeps a single one while the project's tests still write their ports by hand. A browser does not separate cookies by port: two instances opened by hand in the same browser share their sessions.
- The parallelism is bounded by the human too: approving is the acceptance (07 §10), so more parallel PRs are a longer queue for the owner. The orchestrator presents them in the order the graph needs.
- One item per orchestrator session (§11) still holds: the parallelism is inside the item, not across items.

**Integration group (the exception).** When, despite the graph, a task's CI can only pass together with another task (it needs that task's code to turn its criteria or the regression green), both are integrated in one branch that merges the two, instead of widening a surface in a specification PR. Its checks take the union of the surfaces and of the criteria and the sum of the budgets; the tasks must be linked by a dependency, and each one is still verified on its own commits. It is an exception and a finding: a split whose CI cannot pass task by task was a wrong split. Before `Ready`, the graph script warns about the two common causes: a contract dependency on a task whose criteria are not `none`, and the same criterion in two tasks.

## 6. Blockers

If the agent discovers a dependency, a contradiction or a necessary change outside the scope, it must stop that part, explain the blocker and propose options. It must not resolve it by unilaterally widening the task.

A **denied action** (by a permission, a hook or a harness classifier, with no allowed way offered) is also a blocker. A refusal that names the allowed way is a correction: the agent does that and goes on (06 §6.1). The agent ends with `BLOCKED` and states the exact action it needs **from the human owner**. It does not try it another way or ask another agent to do it: that is a workaround by delegation (06 §6.1).

## 7. Closing a task

A task can move to review when:

- the expected result is implemented;
- the applicable tests were run;
- the diff is bounded and reviewed;
- no temporary changes or secrets remain;
- the execution report is complete.

Closing a task does not mean the user story is accepted.

## 8. Structural and behavioural commits

Based on *Tidy First* (Kent Beck).

- Each commit MUST be **structural** (reorganizes code without changing behaviour; all tests green before and after) **or behavioural** (changes behaviour). Never both.
- Mandatory prefixes: `struct:` for structural; `feat:`, `fix:` or `test:` for behavioural. The profile may map them to Conventional Commits.
- A structural change outside the task's surface is out of scope, even if it improves the code. It is proposed as a task of its own.

Effect: a `struct:` commit is reviewed by checking that the tests stay green; human and verifier attention concentrates on the behavioural ones.

## 9. Circuit breaker and context hygiene

- Each task MUST run in a **new session**. The context of a previous task is not reused.
- Count each attempt once using its evidence ID, including a local pre-push failure. The orchestrator classifies the root cause as `code`, `infrastructure`, `method`, `requirements`, `permissions`, `false-positive` or `approval`. Only confirmed implementation defects count as code FAILs. A planned human approval is a wait. Record other causes as incidents and send them to their owner.
- Stop after three code FAILs or five non-approval incidents across all causes, whichever comes first. A smaller time or cost budget in the profile takes precedence. Resume only on a documented owner decision for the recorded incident count. Classify the cause and decide:
  - badly specified or too large task → back to refinement;
  - incorrect acceptance test → change control with QA (05 §6);
  - design problem → architect or Spike;
  - model or harness limitation → reassign, raise the task's model level (06 §12.1) or escalate to the human owner.
- If the agent repeats the same failed approach twice in a row, the orchestrator SHOULD restart the context with a written summary of what was learned instead of compacting it: compaction keeps the wrong assumptions.
- The profile may lower the 3-cycle threshold; raising it requires a documented exception.

## 10. Short path for T0 and T1

T0 and T1 do not go through a story's cycle, but they are not improvised either. Their ceremony is proportional to their risk: in aes-todo, a six-line lockfile update (CH-002) went through a story's cycle with a 201-line acceptance plan, a 122-line check, QA, a mechanic, a verifier and a close PR, and took about an hour (2.4).

**T0 (maintenance): one PR.** A change with no behaviour: dependency updates within the declared ranges (security patches included), configuration, documentation, formatting or renames. The orchestrator (or the mechanic, by delegation) makes the change on a `chore/<ID>-<slug>` branch and opens **one** PR into `dev` that also carries the item's row in the backlog. The PR's description is the specification: what changes, why, and the evidence (for dependencies, the audit's output before and after). **CI is the check** and the owner's merge is the acceptance, so the PR is opened with the agents' identity, never with the owner's: GitHub does not let the author approve their own PR, and a T0 opened under the owner's name loses its only approval (aes-todo CH-003, 2.4.1). The owner's own session is used only for what the agents may not do, such as the commit that applies workflow changes. When it changes only documents, CI skips the build, the tests and the audit (05 §12). There is no story file, QA, `.verify`, acceptance plan, verifier or close PR; the backlog row is `Accepted` in the same PR, and the item leaves one line of metrics. **AES's own maintenance is not a project item** (2.19.2): updating AES (`aes-update.sh`) or changing how much it records (`aes-record.sh`) is a `chore/aes-…` PR with no backlog row, because the backlog is the project's (09 §2). If behaviour appears, or the change needs a decision, it moves up to T1. The target is minutes, not an hour. **Approved by the flow, when the human turns it on** (00 §8, 2.20.0): the flow itself approves a T0 whose diff shows no behaviour, with no production or test line, no manifest (a lockfile alone is fine), no protected path and no migration. Anything else, an AES update included (it changes the protected paths), stays with the human, and the flow says why.

| Step | T0 (maintenance) | T1 (defect, chore or stabilization batch) |
|---|---|---|
| Backlog item | Yes, in the same PR | Yes, with a severity if it is a defect (02 §9) and with the story of origin |
| Specification | The PR's description | A specification PR with the item, its criterion and the surface. Approving it is the human gate |
| Check | CI (and, for dependencies, the audit's output in the PR) | A protected acceptance test or a **verification command** (05 §12), with RED confirmed; or "no RED" declared and approved (02 §8) |
| QA | No | Only if the check is a new acceptance test |
| Tasks | The PR itself | The minimum, grouped by surface; each declares which defects it turns green |
| CI | Validations (the guard does not apply: there is no `.scope`) | Guard + validations + the item's check + regression |
| Verifier | No | Yes; CI's result on the same commit counts as evidence (06 §9) |
| Close | The merge | Status, check added to the regression suite, findings recorded |

Proportionality in T1 (2.4): a chore's or a defect's check is a few lines and checks **only what must stay true**, because at close it goes into the regression suite (a check that freezes the current state of the dependencies breaks the next legitimate change); there is no acceptance plan unless QA writes new acceptance tests; the retrospective is one table row unless something failed. The orchestrator of a T0 or a T1 does not need the most capable model: there is no design to decide, and in CH-002 the orchestrator on the most capable model was three quarters of the cost.

A T0 or T1 that, while being worked on, turns out to touch new behaviour or a T3 risk moves up a track (02 §8).

## 11. Orchestrator sessions

- The orchestrator works on **one story, enabler or batch per session**. Carrying the context of another item makes every turn more expensive and mixes decisions; in the AES sandbox, accumulated context was most of the cost of each story.
- **Several orchestrators (2.3; always available since 2.6.5).** A project MAY run several orchestrator sessions at once, each on one item, when the items do not depend on each other (their requirements are accepted). There is nothing to turn on: every session reserves its item, which costs nothing with one, and the human decides how many to open. They are sessions the human opens, not orchestrators launched by another: a master orchestrator would carry every item's context, and its sub-orchestrators could not delegate further. Each item is reserved so that two sessions do not take it, and keeps its own notes; what independent items still share is regulated: the backlog and the close documents change only at close and after bringing in the integration branch; migrations take a timestamp version (the guard fails on a repeated one); a decision that affects the whole project becomes an ADR proposal instead of being decided by one session; and a red integration branch stops all of them, which is why 03 §8 is a precondition. Within an item, splitting QA's criteria among several agents, each with its own files, is the same kind of experiment. Several orchestrators are measured (wall-clock, cost per role, conflicts, the owner's queue) in the retrospectives; several QA agents per story is still an experiment, off by default.
- Mechanical writing (consolidating notes, metrics tables) SHOULD be done by a script; what cannot be scripted, by a cheap role (the mechanic). The orchestrator does not do it (09 §6–7).
