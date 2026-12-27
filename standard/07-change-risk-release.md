# 07 — Change, risk and release

## 1. Change control

New information can justify changing a story or a decision. The change is recorded; the goal is not silently rewritten.

A change of scope or criteria after `Ready` requires:

1. describing what changed and why;
2. identifying the impact on architecture, tasks, tests, estimate and dependencies;
3. updating the affected artifacts;
4. obtaining the corresponding approval;
5. running the DoR again for the affected part.

Editorial corrections without a semantic change do not require a full cycle.

## 2. Risk

Each story must identify its relevant risks. At least, evaluate whether it touches:

- authentication, authorization or trust boundaries;
- personal, financial or sensitive data;
- payments, billing or external providers;
- migrations, deletion or data integrity;
- APIs or contracts used by other systems;
- concurrency, performance or availability;
- deployment, recovery or continuity.

The profile may use `Low`, `Medium`, `High` and `Critical` levels, with defined controls. High/Critical items require a reinforced review and human approval according to the type of risk, and are treated as track T3 (02 §8): mandatory holdout tests and human review of the code in the risk areas.

## 3. Blockers and failures

When a validation fails, the orchestrator stops the affected gate from advancing, classifies the failure and assigns a bounded fix. Dependent work is not marked as done. Repeated failures on the same task trigger the circuit breaker (04 §9).

A blocker must include: what is missing, why it blocks, the available evidence, options and who can resolve it.

When a story is blocked because it needs something that is not in its scope (another story, a decision, a technical piece), the scope is **never widened silently**. The human owner chooses between:

1. **widening** the story through change control (§1), if what is missing is small and part of the same result;
2. marking it `Blocked` by the missing item, which moves ahead in the backlog;
3. **splitting** it, delivering now the part that does not depend on what is missing;
4. opening a **Spike** (01 §7), if what is missing is knowledge.

The choice is a decision recorded in the story (03 §8).

## 4. Integration

Every change must be integrated through the project's mechanism (pull request, merge request or equivalent). Review:

- the scope of the diff;
- conflicts and compatibility;
- tests and CI;
- migrations and rollback where they apply;
- configuration and secrets;
- the necessary documentation and observability.

Changes must not be merged just because an agent finished its task.

A task is not merged without the verifier's `PASS`, even if CI is green (06 §8). A task's PR is merged with a **merge commit**, so its commit plan (04 §2) reaches `dev` as it was reviewed: one commit per criterion or piece, which `git log` and `git bisect` can still tell apart. Specification and close PRs, which are documentation, can be squashed. Before adding commits to a PR's branch, check that the PR is still open: pushing to a branch that was already merged and deleted recreates it with work nobody will review.

## 5. Release

Releasing follows the project profile and the release process (§8), and must consider, where they apply:

- version and change notes;
- migrations and a recovery plan;
- configuration per environment;
- monitoring and alerts;
- a rollback or mitigation strategy;
- human approval for high-risk changes.

Accepting a user story does not automatically authorize deploying to production.

**Dependency audit (2.4).** The project's audit runs on every PR, but it **blocks** only when the PR changes dependency manifests or lockfiles, and in every release. On any other PR its failure is a warning: a new advisory in the registry is not caused by that PR, and in aes-todo blocking it stopped a documentation PR and turned a six-line lockfile update into an hour of work. Nothing vulnerable reaches `main` (the release blocks), and a scheduled audit of the integration branch (weekly by default) opens an issue, so advisories are found before they reach a PR. Its fix is a T0 maintenance item (04 §10). The same holds for the integration branch's own CI after each merge (2.6.3): there the audit warns, and it runs **last**, so it never hides a regression. In aes-todo, a new advisory turned `dev` red on five merges in a row and stopped its CI before the acceptance tests, which hid whether the regression still held.

## 6. Defects

Defects are recorded with a severity and managed with the stabilization gate (02 §9): a Critical defect stops everything; a High or Medium one prevents starting the next story; Minor ones accumulate only up to the profile's limit. Defects are fixed in stabilization batches, in their own session, without being mixed with new functionality.

## 7. Branches: `main` and `dev`

Every AES project MUST have two permanent, protected branches:

| Branch | Contains | Receives |
|---|---|---|
| `main` | What has been released: stable, verified and accepted as product | Only releases from `dev` (§8) and hotfixes (§9) |
| `dev` | What has been integrated: accepted stories, batches and finished tasks, not yet released | Each item's work branches (specification, tests, tasks, close) and back-merges from `main` (§9) |

Rules:

- The rule is the same for small and large projects. There is no "`main` only" variant, and no *feature flags* as a substitute: a flag is conditional code an agent can write wrongly, and checking that something stays off requires reading the code. Git provides the isolation.
- `dev` MUST always be green, with the same CI and the same protection as `main`. It is the base of all new work.
- Work branches are **short-lived**: they start from `dev` (or from `main`, for a hotfix) and disappear when merged. There are no permanent feature or bug branches: a long-lived branch drifts and brings back the conflicts that were meant to be avoided.
- An epic of many stories is built on `dev` and reaches `main` when the human owner releases it. `main` never receives half-finished functionality.
- The stabilization gate (02 §9) is evaluated on `dev` to start stories, and on the release candidate to release.

## 8. Release (`dev` → `main`)

A release is a PR from `dev` to `main`. It is a human gate of its own, distinct from accepting each story: accepting a story says it meets its criteria; releasing says the whole can be used as a product.

Before opening it:

- the release notes are prepared (template `templates/release.md`): which items ship, which known defects remain and how to roll back;
- the stabilization gate is open on `dev`;
- `main` is contained in `dev` (§9): every previous hotfix is already back in `dev`.

The release PR:

- runs the full regression suite of `dev`;
- MUST fail if `main` has commits that `dev` does not (in git: `main` is not an ancestor of `dev`). That way a hotfix that did not return to `dev` cannot be lost or reintroduce the defect;
- is merged with a **merge commit**, not a *squash*. With a squash, `main`'s commits stop existing in `dev`, the previous check always fails and every release brings conflicts. Squash is reserved for work branches;
- is approved and merged by the human owner. There is no minimum period of use: the owner uses `dev` as much as they consider necessary, and their approval of the PR is the evidence that they did.

After merging it:

- the included items become `Released`;
- `main` is back-merged into `dev` (§9), because the release commit only exists in `main`;
- the version is marked according to the profile (for example, with a tag).

## 9. Hotfix and back-merge

A **hotfix** fixes a defect in something already in `main`, without going through what is under construction in `dev`.

- The human owner decides the route of each defect in something released, whatever its severity: **hotfix** (ships now, from `main`) or **`dev`** (ships with the next release). The decision is recorded in the defect (03 §8). The orchestrator proposes; hotfix is usual for Critical or High, but it is not a rule.
- A hotfix is a T1 item (04 §10) whose work branches start from `main` and are merged into `main`. Only defects (`BUG-NNN`) can take this route: no functionality reaches `main` without going through `dev`.
- Its reproduction check joins `main`'s regression suite when it closes, like any item's.

The **back-merge** brings `main` into `dev`. It MUST be done right after every merge into `main` (hotfix or release):

- it is a PR from `main` to `dev`, merged with a **merge commit**, so that `dev` has exactly the same commits. No *cherry-pick* or second PR with the same fix: they create different commits with the same change and conflicts in the next release;
- if there are conflicts, they are resolved in that PR, with `dev`'s regression suite as evidence;
- the hotfix's reproduction check reaches `dev` with the back-merge: if `dev` did not have the fix, its own CI would turn red.

## 10. The flow of PRs: approval, merge and the queue (2.7)

A team does not rely on anyone remembering to click "Merge", to update a branch or to notice a conflict: a machine does what is mechanical and the person decides. AES does the same.

- **The human's approval is the acceptance.** A review "Approve" on a PR is the human's decision; it turns on automatic merge, and the platform merges the PR when its required check is green and its branch is up to date. Where the human cannot approve (personal mode, where the human opens the PRs), merging is still the acceptance, as before. The human may keep only the two ends of an item, its contract and its close, and leave what is between them to the flow (00 §8, 2.26.0). Whoever waits for a PR first asks who approves it.
- **A task merges only with the verifier's `PASS`** (06 §8), recorded on the commit it checked (the status `aes/verifier`). An approval given before it does not merge the task: it waits, and the `PASS` turns its automatic merge on. A new change of the task's own needs a new verification; bringing the target in does not. Since 2.7.2 `aes/verifier` is a **required check** of the integration and release branches, with no bypass: not even a merge by hand gets past it (in aes-todo, a task was merged by hand while the verifier was still working). Every PR that is not a task gets it as "not a task" automatically.
- **An approval holds for the changes it saw, not for the base.** Bringing the target branch into a PR changes nothing the human reviewed: the approval and the approval labels hold. A new change of the PR's own drops them. The check (`ci/aes-own-diff.sh`) accepts exactly what git makes when it merges the target alone, also when the target changed a line next to the PR's, or the same own diff against the merge base; CI tests the combination. A conflict solved by hand, or anything written inside the merge, is a new change. The platform's own rule, which drops an approval on every update of the branch, is off.
- **Open PRs are updated when it matters** (2.7.1). Whenever the target branch moves, an open PR whose own files overlap the files that reached it (or that both touch a shared file: migrations, lockfiles) gets the new commits and its CI runs again. A PR with disjoint files keeps its green CI and merges as it is: the platform's "up to date before merging" rule is off, because with N open PRs every merge restarted the others' CI one after another (10 PRs of 5 minutes: 45 minutes to merge them). What two disjoint PRs can still break together, the integration branch's own CI finds right after the merge, and a red `dev` stops everybody (03 §8). A PR that conflicts is marked (`aes:conflict`) with the files, and the orchestrator of its item resolves it in the item's worktree.
- **Dependencies between PRs are declared.** A PR that needs another one merged first says so in its description (`Depends on: #N`); CI does not let it merge before, even approved.
- **A merge queue, where the platform offers one, replaces the updating.** The queue checks each PR together with the ones ahead of it before merging. The tools detect it on each run from the branch's rules, and then do not update branches: never both. A repository that moves to where a queue is available (an organization's, on GitHub) only needs its setup run again.
- **The queue is visible.** The PRs that wait for the human, in the order to act on them (conflicts, approvals, red CI, dependencies, merging), are shown at the start of each orchestrator session and, once a day, in an issue that notifies the human when something has waited a day.
- **Nothing waits on a lost event** (2.20.0). The platform can drop or delay an event, and a token can fail once. Every hour, the flow looks at every open PR again and does what is still due: an approved PR without automatic merge, a head without `aes/verifier`, a train nobody built. When everything went well, it changes nothing. Its comments are posted once per commit, however often it runs.
- **The flow's rules come from the integration branch**, never from the PR they judge, and they are tested against a simulated platform (AES `tests/flow/`): approvals, the `PASS`, updates, conflicts, T0, the train, the sweep.
- **What merges and updates must start the CI.** On GitHub, what the workflows' own token pushes or merges does not start other workflows, so `dev`'s CI would not run after a merge: the agents' app does it (its key as a repository secret, with no permission over workflows).

In aes-todo, PRs waited for a forgotten merge and conflicted with what was merged in the meantime, and the PRs of two orchestrators at once only make that more likely.

### 10.1 The integration train (2.18.0, optional)

Several people working at once is the normal case, and keeping all but one idle so that their work does not collide wastes everybody's time. What costs time is integrating one PR at a time. Each merge leaves the other PRs behind. Bringing the target branch into a PR and running its CI again happens once per PR and per merge. Each conflict costs a separate resolution, and with agents, a separate session.

With the train, PRs are integrated in small batches:

- **Each PR is worked, checked and approved on its own branch**, as before: its own CI, the verifier for a task, and the human's approval. The approval no longer merges it. It **boards** the next train, and nobody brings the target branch into it while it waits.
- **A train is the target branch plus the ready PRs, merged in order on a branch of its own.** A PR is ready when it is approved, its CI is green, and, for a task, its `PASS` holds on its head. A conflict with one right answer resolves itself:
  - the backlog, row by row;
  - the lists every item appends to;
  - a conflict that has already been resolved once (it is recorded).

  The rest stops the train, and the files go to their owners, one session per owner for all of them. Each owner keeps what both approved PRs meant. If keeping both needs a design decision, the owner reports it to the human instead of choosing.
- **One PR and one CI per train.** The CI runs the acceptance that each PR's own CI asked for, plus the full regression of the result. Who approves the train:
  - only automatic resolutions: the flow approves it, and it merges when CI is green;
  - a resolution made by hand: the human approves it.

  When the train merges, each PR counts as merged.
- **With the two ends** (00 §8), a PR that carries the human's files (a contract, a close) does not board: it merges alone, so that the train never needs a second approval of theirs.
- **A red train:** the failing tests carry their item's tag, which names the PR. That PR leaves the train, the train is rebuilt without it, and the PR goes back to its owner.
- **The train forms when it saves work, and drives itself** (2.20.0). An approved PR that overlaps another approved PR waiting to merge boards with it; a PR that overlaps none merges alone, because a train of disjoint PRs saves nothing. The flow builds the train when its cars are ready, one at a time; a car that conflicts in what no tool resolves, or that the flow may not push, is set aside with the reason and goes on after a new commit, and a single remaining car just merges. Nobody has to remember to build it: before, boarded PRs waited until someone did (Akashic_finance SP-001).
- **Small and often:** 2 to 4 PRs per train, as soon as two are ready. A big train piles up conflicts nobody understands, which is the integration hell that continuous integration exists to avoid.

It needs no platform feature. Where a merge queue exists, the train does the same job and resolves conflicts too. Use one or the other, not both.

