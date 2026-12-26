# 09 — Continuous improvement of the harness

## 1. Goal

Turn the agents' observed failures into permanent controls, so that the same mistake does not depend on someone remembering it or on repeating an instruction in every session.

Anthropic recommends building skills **after** evaluating: running the agent on representative tasks, observing where it fails and closing those gaps incrementally. Simon Willison describes the same principle as the "compound step": each project ends with a retrospective that improves the instructions of the following runs. AES formalizes both.

## 2. Agent failure log

Each project MUST keep a log of agent failures. Since 2.10.0 each item's failures go in its own record, `docs/records/<ID>.md`, as `FL-<ID>-N` entries, written at its close. A shared file conflicted when two items closed at once, and two closes took the same number. `docs/agent-failure-log.md` (template in `templates/agent-failure-log.md`) keeps the entries from before, and the scripts read both.

A failure is recorded when an agent:

- implements functionality nobody asked for or leaves its change surface;
- tries to weaken, skip or modify tests;
- claims results it did not run;
- enters fix loops or triggers the circuit breaker (04 §9);
- invents APIs, structures or requirements;
- introduces unjustified complexity, dependencies or abstractions;
- repeats a project-convention mistake.

Each entry describes the symptom, how it was detected, the probable cause, the **pattern** and the control that was added. The pattern (2.26.0) is a short name that every failure with the same cause shares, in any item. Without it the second case looks like a first one: in Akashic Finance, 62 of 68 failures had no cause written and nobody could tell which ones repeated. Judgements about the model are not recorded, only observable facts.

**A correction becomes code before it becomes a rule (2.6).** Every control declares its layer, and the orchestrator chooses the highest one that fits. This is the only ladder in AES:
1. **architecture or types** (`[arch]`, `[type]`), which make the mistake impossible to write;
2. **lint** (`[lint]`), a rule whose error message tells the agent the root fix;
3. **script, hook or permission** (`[script]`, `[hook]`): a check in CI, in the role's gate or in the harness. CI comes before a hook, and a hook before a permission (06 §9);
4. **test** (`[test]`), including property-based tests (05 §3.1);
5. **text** (`[prose: why]`): a skill or a template section first, a line in the instructions last. The agent can ignore it, or lose it when its context is compacted.

**The second time, text is not enough (2.26.0).** When a pattern happens again, its control MUST be on levels 1 to 4, or the human accepts the text explicitly. The scripts check it at the close.

**The backlog is the project's (2.18.1).** A control whose fix lives in the project (its lint, adapter, profile or tests) can become a backlog chore. A control whose fix lives in the methodology (AES's scripts, hooks, workflows, contracts, skills or this standard) is marked `[aes]` in the item's record. It goes to AES's repository and never to the project's backlog: a project chore cannot change files the next AES update overwrites, and it would mix the methodology's work with the product's.

Prose is accepted only with the reason no deterministic control fits. An instruction is copied, forgotten or over-applied by the next agent; a check is not. The retrospective reports which share of its controls were deterministic. In aes-todo before 2.6, two lessons of US-002 (comparing with the same normalization, migration versions) ended up as lines of instructions; only the second also became a check.

## 3. Compound retrospective

When each T2/T3 story and each stabilization batch closes, and at least once per group of T0/T1 work, the orchestrator MUST:

1. review the new entries in the log;
2. give each failure its cause and its pattern (a failure repeated twice is a pattern, in one item or in two);
3. **attribute each FAIL cycle** to its origin before proposing anything: a code defect, a gap in the specification or design note, or the harness/environment. "The model is too weak" is a conclusion the records must support, not the first hypothesis;
4. propose **one control per pattern**, the highest reasonable one of the ladder in §2;
5. present the proposal to the human owner, who approves or rejects it (06 §8). Merging the change that applies it is the approval;
6. when it is applied, record where, **and that it was seen failing on the original mistake**: a check that never failed proves nothing. After that, record the later item that verified it.

**A control is followed up without touching the old record (2.26.0).** What happens to it later (applied, verified, rejected) is a row in the record of the item where it happened, so two closes never edit the same file. The scripts join the rows, count the items closed since without the pattern, and say when it came back.

**One decision at a time.** The report lists only what waits for the human: a pattern that repeats without a check, a control that was never applied, one that did not work, and a hook rule that refused the same thing in three items or more. Hooks count their refusals by themselves, with the rule and the role and never the command. A rule that refuses every item the same thing is badly explained or badly set.

**A control that is no longer needed is removed** in the change that makes its mistake impossible.

The retrospective is brief: patterns, one control per pattern and open decisions. The detail is already in the findings log and the failure log; copying it into the retrospective doubles the orchestrator's writing cost.

**How much to record (2.9.0).** Recording pays while the project and its harness are learning. In a stable build most notes say "it went well", and writing them costs model time and money that teach nobody anything. `AES_RECORD` in `.claude/aes.env` sets the amount:
- **`full`** (the default) records findings, failures and decisions during the cycle, and the retrospective and the metrics at every close.
- **`lean`** records by exception. It keeps only what went wrong (a FAIL cycle, a BLOCKED, a human intervention, CI over the budget) with its control, and the product's decisions. The retrospective and the metrics are written only for an item where one of those happened.

`aes-record.sh` suggests `lean` after ten closes in a row that add no failure, and `full` again when two of the last five closes add failures. The human changes the mode with that same script: it is a T0 that needs no agent.

## 4. Evaluating harness changes

Changes to persistent instructions, skills, hooks or permissions SHOULD be checked with at least one representative task before being considered good. An instruction that does not change the observed behaviour is removed: it takes up context without contributing.

## 5. Hygiene of the persistent instructions

- Periodically review `AGENTS.md`/`CLAUDE.md` and remove entries already covered by a harder control.
- Keep the file brief; if it grows, move procedures into skills and leave only the pointer.
- Do not accumulate contradictory rules: a new entry that contradicts another explicitly replaces it.

## 6. Process evidence and metrics

Besides the failure log, each project SHOULD keep a **process findings log**: since 2.10.0, the item's record `docs/records/<ID>.md`, beside its failures and its metrics row. Before that it was `docs/harness-findings.md` (template in `templates/harness-findings.md`), which keeps the project-wide parts: its hypotheses, and the findings of audits. It covers friction, confirmations that a control worked, control gaps and costs. It is the raw material of the retrospectives and of the change proposals to AES.

For each closed item (story, enabler, batch) a metrics row is recorded:

| Item | Start | End | Actual model per role | FAIL cycles | Human interventions | Control blocks | Cost | API time | Total time |
|---|---|---|---|---|---|---|---|---|---|

- **Actual model per role:** the one that ran, not the one the profile declares (06 §11).
- **Human interventions:** every time the human decided, approved, corrected or unblocked something.
- **Control blocks:** from hooks, permissions and harness classifiers, separately. A control that never blocks may be working or may be untested; a control that blocks a lot may be badly calibrated.
- **Cost:** the one the harness reports, per model. If only the human can look it up, the orchestrator asks for it at close.

The row is **computed by a script** from what the harness already records (run events, costs, CI runs), with what only the harness or the human knows passed in as data (Claude's cost, FAIL cycles, interventions). The orchestrator does not compute times or costs by hand: in aes-todo it spent three extra commits of the most expensive model on US-001's close breaking down times and costs per subagent.

## 7. Notes during the cycle

- Findings, failures and decisions are noted **at the moment**, with the real time a command gives, not a time written by the agent. In the AES sandbox, the orchestrator wrote estimated times, some ahead of the clock.
- Notes in progress live outside version control (for example, `.aes/`) and are consolidated into the versioned logs when the item closes. That way they do not slip into task PRs, where the guard would reject them for being outside the surface.
- Creating, consolidating and clearing the notes is done by a script, not a role: transcribing rows into the versioned logs is mechanical, and if a role cannot write to that folder, consolidation must not depend on it being able to. Only the decisions stay for the orchestrator, who numbers them in the item.
- A note is never its own PR in the middle of a cycle: it waits for the close.

## 8. The project's own skills (2.26.0)

A rule becomes a control (§2). A **procedure** the project needs again, and someone had to work out, becomes a skill of the project: how to regenerate a file, prepare a kind of data, drive an awkward screen. Otherwise each new session, which starts without the previous one's conversation, works it out again.

- It is written from the commands that were run and worked, with when to use it, the steps, what never to do and the proof that it went well. A fixed step that repeats is a script, and the skill only calls it.
- **It is tried whole before anyone relies on it**, by a role that did not take part in writing it and receives only the task and the skill. Each point where that role had to guess is a defect of the skill. If the skill changes, it is tried again.
- The human approves it by merging its PR (06 §4). An agent proposes skills; it never gives itself one.
- It lives in the project's repository, beside the AES core, whose updates do not touch it. The roles are told which ones exist and when each is used.
- It is deleted in the change that makes it unnecessary. One that names a file that is gone does not pass the check.
