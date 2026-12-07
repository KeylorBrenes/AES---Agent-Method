# RFC-011 — AES 2.7.0: the flow of PRs without depending on anyone's memory

**Status:** Accepted (2026-12-07).
**Base:** AES 2.6.5.
**Expected change type:** MINOR. A rule of the standard changes: in app mode, the human's approval is the acceptance. Nothing stops working before `aes-flow-setup.sh` runs.

## Problem

The owner of aes-todo, working alone:

> «Usualmente a veces se me olvida hacer merge de algún PR… eso genera a veces un conflicto con la rama.»

Two things made it worse:

1. **Two clicks per PR.** Since 2.0 the human approves the PR (CODEOWNERS) and then merges it. The second click is the one that gets forgotten.
2. **Several orchestrators at once (2.6.5).** More open PRs means more chances that one goes stale or conflicts with what was merged in the meantime.

Until now, AES left three mechanical jobs to people:
- the orchestrator brought `dev` into the other open task PRs by hand (`aes-cycle` 3.8);
- nobody checked a PR that waited for another;
- the human found out about a conflict by opening the PR.

## How teams solve it

People decide and a machine does what is mechanical:
- **merge queues**: GitHub's, bors, Zuul, Mergify;
- **bots that keep branches up to date**;
- **review reminders**;
- **automatic merge after approval**.

GitHub offers a merge queue only to repositories owned by an organization; for private repositories, also only on Enterprise Cloud. aes-todo is a public repository owned by a user, so it cannot have one.

## Decision

1. **The approval is the acceptance.** A review "Approve" turns on automatic merge.
   - GitHub merges the PR when its required check is green and its branch is up to date.
   - In personal mode (no app; the human opens the PRs and cannot approve them), merging remains the acceptance.
2. **A task merges only with the verifier's PASS** (06 §8). Until 2.6, the order (CI green → verifier → report → the human merges) was kept by the human. Now that an approval merges by itself, an approval given early (while the verifier is still running, say) would merge a task nobody verified. So:
   - the orchestrator records the PASS on the commit the verifier checked, as the commit status `aes/verifier` (`aes-verified.sh`, with the agents' identity);
   - `aes-flow.yml` turns on automatic merge for a `task/` PR only when that status is `success` on its head, or on an earlier commit with the same own changes;
   - approved before the PASS, the task waits, and the `status` event of the PASS turns automatic merge on;
   - a FAIL is recorded too, and blocks it.

   Specification, QA, close and maintenance PRs have no verifier: their approval is enough.
3. **An approval holds for the changes it saw.** `ci/aes-own-diff.sh` compares the PR's own diff against its merge base, by patch id, before and after the new commits.
   - The same patch means only the target moved: the approval and the `aes:*` labels hold.
   - A different patch means the PR changed: they are dropped.

   GitHub's "dismiss stale approvals" is turned off. Since 2023 it also drops an approval when the merge base changes, which would ask the human to approve again after every update of the branch.
4. **Open PRs stay up to date.** On every push to `dev` or `main`, `aes-flow.yml`:
   - updates each open PR into that branch with GitHub's "Update branch";
   - finds conflicts with `git merge-tree` and marks the PR `aes:conflict`, with a comment that lists the files;
   - removes the label once the conflict is gone.
5. **The merge queue, detected and never doubled.** On every run, `aes-flow.yml` reads the branch's rules (`rules/branches/<branch>`).
   - **With a queue**, it does not update branches; approving joins the queue. `aes.yml` runs on `merge_group`, treated like a push to its target.
   - **Without one**, it updates the branches itself.

   `aes-flow-setup.sh` creates the queue only for an organization's repository, and says so when GitHub's plan refuses it. Moving a project to an organization is: transfer the repository, run `aes-flow-setup.sh` again. Since the workflows decide at run time, there is no setting to forget.
6. **Declared dependencies.** A PR with `Depends on: #N` (or `Depende de: #N`) in its description fails `aes` while #N is open.
   - The orchestrator writes the line for a task on its specification, or a close on its last task.
   - When #N merges, the dependent PR is updated, its CI runs again, and it merges if it was approved.
7. **The queue is visible.**
   - `aes-queue.mjs` lists the open PRs: conflicts, approvals, red CI, dependencies, then those already merging. It uses only the REST API.
   - The orchestrator shows it at the start of each session, since another item's PRs may be among them.
   - `aes-queue.yml` keeps the issue "AES · queue" up to date every weekday, and comments on it when a PR has waited a day, so that GitHub notifies the human.
8. **The app merges and updates.** What the workflows' `GITHUB_TOKEN` pushes or merges starts no other workflow, so `dev`'s CI would not run after a merge.
   - `aes-flow.yml` uses a token of the agents' app (`actions/create-github-app-token`), from the variable `AES_APP_ID` and the secret `AES_APP_PRIVATE_KEY`.
   - `aes-flow-setup.sh` asks before uploading the key.
   - The app still has no Workflows permission. When `dev` changed a workflow, the app cannot update a branch, and the PR gets a comment asking the human to use GitHub's "Update branch" button.

## Alternatives considered

- **Keep merging as the acceptance and only send reminders.** It lowers the risk without removing it, and the human still makes two clicks per PR.
- **Merge with `GITHUB_TOKEN`.** It would leave `dev` without CI after every merge, which is the hole 2.6.3 had just closed.
- **Keep GitHub's "dismiss stale approvals".** Every automatic update would ask for a second approval of nothing new.
- **Move every project to an organization to get the real merge queue.** Not every user wants that, and private repositories would also need Enterprise. AES detects the queue and uses it where it exists.

## Known limits

- **Earned T0 merge without approval (`AES_AUTOMERGE_T0`, 2.6)** still needs a ruleset that allows it, for example the app in the bypass list. Without that, a T0 also merges after approval. It is left as it is.
- **The app's key in CI.** `aes-flow-setup.sh` uploads the key of `.claude/settings.local.json`, the same one the human's computer uses, and the app is one per account. A leak from any repository would therefore affect every repository the app is installed on. The risk is bounded: the app has no Workflows permission, so no branch can change a workflow to read the secret; forks get no secrets; and the rulesets still require the human's approval and green CI. Pending: a `--key <file>` option to upload a key generated only for CI (an app can have several, each revoked on its own), the advice to install the app only on the repositories that use it, and a reminder to rotate that key.
- **`aes-flow-setup.sh` runs once per repository.** The 2.7.0 migration asks for it.

## Validation

Tested:
- `aes-own-diff.sh` in three cases: only the base moved (exit 0), a new change of the PR (1), a lost commit (1);
- `git merge-tree` lists the conflicted files;
- `aes-queue.mjs` on aes-todo's open PRs, through the REST API;
- `aes-flow-setup.sh --dry-run` on aes-todo: user-owned, so no queue, and the two approval rulesets changed;
- the update's `--check` from 2.6.5;
- ShellCheck at every severity on the workflows' scripts, and the YAML.

The first real run of `aes-flow.yml` and `aes-queue.yml` is aes-todo after the update.
