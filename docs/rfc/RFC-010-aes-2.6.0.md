# RFC-010 — AES 2.6.0: controls that are code, evidence to look at, earned autonomy, and an updater

**Status:** Accepted (2026-12-06).
**Base:** AES 2.5.0
**Expected change type:** MINOR. Nothing an existing project does stops working. The new rules apply from the next design note, and automatic merge is off until the human turns it on.

## Problem

Two sources.

**The record of aes-todo.** Its failure log has 21 entries after US-001, US-002, CH-002 and the 2.x upgrades. Every proposed control is prose: a line in CLAUDE.md, a skill, the design note. The next agent copies it, forgets it or over-applies it, and some failures came back (D-05 left `dev` red twice). Meanwhile the Kelvin defect of US-002 (Unicode lowercase against ASCII storage) went through examples written by hand. A single property would have found it.

**A talk on running a large agent-built codebase**, which the owner shared. Its lessons that AES did not have yet:
1. Every correction becomes the most deterministic control that fits, preferably a lint rule whose message tells the agent the fix. A note in the instructions comes last.
2. The architecture's boundaries and the APIs the agents misuse go into the linter, not into a review checklist.
3. Agents justify shortcuts in comments ("workaround for now"), and those comments are copied as precedent.
4. The human's review moves from reading every line to looking at evidence: traces and screenshots of the feature working.
5. Property-based tests find what examples miss.
6. A map of features, in the user's words, gives every agent the same vocabulary.
7. Autonomy grows where the record earns it.

The owner accepted all seven, with one clarification on point 4: PRs stay short, because reading code is still worth it.

He also asked for an updater: *"like the doctor, step by step, showing progress; if a step fails, say why and, when it is predictable, the command that fixes it, like an ordinary app or skill updater."* Until now, upgrading meant running `install-aes.sh --upgrade` and comparing `.aes-new` files by hand. In aes-todo each upgrade took a T0 and half an hour of diffs.

## Decision

### 1. Control layers (09 §2)

Every control declares its layer, in this order of preference:
1. architecture or types;
2. lint;
3. script or hook;
4. test;
5. prose, accepted only with the reason no deterministic control fits.

`aes-note.sh failure` refuses a control without its tag. `aes-note.sh stats` reports the deterministic share; the close step reports it, so the retrospective sees the trend. The old entries count as "without a layer (before 2.6)".

### 2. Level 1 as lint rules (10 §7)

At inception, the orchestrator writes into the stack's linters:
- boundaries between layers, as forbidden imports;
- the APIs the project bans, with an error message that names the root fix.

The verifier stops checking by hand what the linter guarantees, and proposes a `[lint]` rule when it finds a mistake a rule could prevent. The `aes-stack` reference lists the tools per language (dependency-cruiser and ESLint's `no-restricted-imports`, clippy's `disallowed_methods`, import-linter, ArchUnit, Packwerk…).

### 3. Justification comments are markers

The guard's marker check now includes comments that justify a shortcut, in English and Spanish: "workaround", "hack", "for now", "temporary", "until we", "por ahora", "provisional", "parche" and similar. `AES_JUSTIFY_RE` extends the list per project. They need `aes:markers-approved` like a TODO: either the root fix is done, or the human accepts the debt knowingly.

### 4. Evidence to look at (05 §9)

On close and specification PRs, CI runs the item's acceptance tests with `--trace on` and the HTML reporter. It publishes:
- the artifact `aes-evidence-<ID>`, with traces, screenshots and the list of criteria;
- a sticky comment on the PR that links to it.

**It complements reading the code; it does not replace it.** The review limit (`AES_REVIEW_LIMIT`) and the small tasks stay.

### 5. Property-based tests (05 §3.1)

Every function that normalizes, validates, parses, serializes or compares has a property-based test besides its examples. The standard gives the properties to look for:
- round trip;
- equal values normalize the same way;
- what validation accepts, the next step accepts;
- no panic on any input.

The design note names the property, the programmer writes it, the verifier checks it exists. Tools per language are in the `aes-stack` reference (proptest, fast-check, Hypothesis, FsCheck, jqwik, rapid…).

### 6. The feature map (03 §6)

`docs/feature-map.md`: what the user can do, in the user's words, with where it lives, the item that delivered it and its regression tests. Inception creates it, each close updates it, and QA starts from it.

### 7. Autonomy earned with evidence (00 §8)

`aes-trust.mjs` reads the history:
- merged T0 PRs;
- reverts;
- defects whose origin column names an item, counted once per item.

It computes the streak since the last revert or escaped defect. At or above `AES_AUTOMERGE_T0_MIN` (20 by default) it recommends turning on automatic merge. The human decides, with the repository variable `AES_AUTOMERGE_T0=1`.

With the variable on, CI runs `gh pr merge --auto` on green T0 PRs, and only on those. A revert or an escaped defect resets the streak. Turning it off is deleting the variable.

### 8. The updater

`scripts/aes-update.sh` runs from a copy of AES, on one or many projects. The project-side wrapper `.claude/scripts/aes-update.sh` downloads AES at the latest tag into `~/.cache/aes/` and runs it.

It never touches the project's checkout. It works in `.aes/worktrees/aes-update-<version>` and ends in one T0 PR with its backlog row, in thirteen steps:
1. requirements;
2. the project and its version;
3. the target version;
4. the CHANGELOG's upgrading notes;
5. branch and worktree;
6. installation;
7. files AES removed, deleted only if the project did not change them;
8. adapted seeds, by three-way merge against the seed of the project's version (`.env` files by key, so translated comments do not conflict); what it cannot merge goes to `.aes/update/<version>/` with the command to finish it;
9. version migrations (`scripts/migrations/<X.Y.Z>.sh`, a line protocol `ok|todo|fail`);
10. checks (`bash -n`, `node --check`, the stack contract, the `.verify` files that read what changed);
11. commits, with the workflows in their own commit under the human's identity, because the app has no Workflows permission;
12. labels;
13. the PR, via `agent-gh.sh` so the owner can approve it.

Each step prints ✓, ⚠ (a person must act, and how) or ✗ (why, and the command that fixes it). It can be run again. `--check` shows everything and keeps nothing.

## Alternatives considered

- **Automatic merge for T1 too.** Rejected for now. T1 changes behaviour, and its record in aes-todo is two items. The same mechanism can extend to T1 when its own data earns it.
- **Evidence instead of reading code.** Rejected by the owner: reading code is still worth it, and short PRs keep it possible.
- **An updater that edits the checkout in place.** Rejected. A worktree and a PR keep the upgrade reviewable and reversible, like any other change in AES.
- **Failing the guard on every comment containing "temporary".** Accepted with an approval label instead of a hard failure: a comment that really is temporary (a feature flag's planned removal, say) is a decision the human can make.

## Validation

- **Guard:** tested with a comment of each form in English and Spanish, and with `AES_JUSTIFY_RE`.
- **`aes-note.sh stats`:** run on aes-todo's log. Result: 21 entries, 0 deterministic.
- **`aes-trust.mjs`:** run with aes-todo's history.
- **`aes-update.sh`:** run from 2.5.0 to 2.6.0 on a copy of aes-todo (`--check` and `--no-pr`), through both the AES-side script and the project-side wrapper. Both adapted seeds were merged by themselves (`aes.env` by key, `aes.yml` cleanly, valid YAML), the CH row was added, and the migrations ran.
- **In simulation:** opening the PR and creating labels, the evidence steps and the automatic merge in a real workflow run. Their first real run is aes-todo's update.

## Upgrading

Once, from a copy of AES 2.6.0: `bash scripts/aes-update.sh <project>`. From then on, inside the project: `bash .claude/scripts/aes-update.sh`.
