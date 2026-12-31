# Changelog

Entries from 2.0.0 on are in English; earlier ones are kept in Spanish, as published.

## [2.26.2] — 2026-12-31

- Fixed: when the end-of-role gate failed, the role that Codex resumed had lost its permissions: no network, and none of the folders AES opens for it. It could not reach the test database (Akashic_salud EN-003: 8 tests failed with "Operation not permitted" and the task ended BLOCKED), nor download Semgrep's rules, nor, in CH-001, commit. Codex does not keep them with the session, so `aes-codex.sh` gives them again. 2.26.1 fixed only the first turn.

## [2.26.1] — 2026-12-31

- Fixed: in Codex's sandbox (`AES_CODEX_SANDBOX="workspace-write"`, the default) the security scan never ran, and four finished tasks of Akashic_salud ended BLOCKED for it while the orchestrator ran Semgrep outside. There were two causes. Semgrep writes its settings in `~/.semgrep` on every run, which the sandbox gives read-only: `aes-semgrep.sh` now takes a temporary folder when it cannot write there. And Codex keeps the git directory of the role's worktree read-only, where Semgrep needs to write to compare with the base, and any role to commit: `aes-codex.sh` now opens it. A project that opened it by hand (`$PWD/.git/worktrees/*` in `AES_CODEX_ADD_DIRS`) can take that out.
- Fixed: the same sandbox could not take the `servers` lock, so two roles ended BLOCKED at `run-verify.sh`, one of them without writing code, after trying for ever to remove a lock (Akashic_salud EN-012). `aes-codex.sh` now opens `.aes/locks`. That alone would have been worse: the sandbox shares the machine's ports but not its process numbers, so from inside every lock held outside looks abandoned, and the other way round. A lock now says where it was born and beats every 5 seconds, and from another place it is abandoned only when it stops. The hooks ask `aes-lock.sh held servers`. Where the locks cannot be written, it says so at once (code 73) and what to do.
- Fixed: for the same reason, a verifier in Codex would have taken a second review that was running outside for a dead one, and asked the model again.

## [2.26.0] — 2026-12-26

What the project learns stays learned, and "done" comes with its proof. Several ideas come from Lauren Tan's pstack (`cursor/plugins`, MIT), rewritten for AES's gates; the evidence comes from the 68 recorded failures of Akashic_finance, and the parts were tried on a copy of that project: real agents ran the understanding, the verification, the learning and one close, and the detection of the proof was checked on its 27 real tasks. The adversarial metric has only its own tests.

Learning from failures (09 §2–3).

- Each failure has a cause and a **pattern**, a name shared by every failure with the same cause. In Akashic_finance 62 of 68 had no cause, so nobody could see which ones repeated. New `aes-lessons.mjs`: `report`, `patterns`, `similar`, `known`, `check`.
- The second time a pattern happens, a text is not enough as its control. The pre-push and CI refuse a close whose failures lack the cause, the pattern or the control.
- `aes-note.sh control <FL-ID> applied|verified|rejected|approved`: what happened to a control later, without editing the old record.
- Hooks count what they refuse, by rule and item (never the command), and the metrics show it.
- 09 §2 has one ladder of controls instead of two.
- Fixed: `aes-note.sh consolidate` ended without a word if nobody had ever claimed an item.

The proof of each kind of change (05 §11).

- **`aes-verified.sh` records a PASS only with the verifier's report (`--report <file>`)**, publishes it on the PR, and refuses one without the proof its change asks for: screenshots looked at (`ui`), the stored record and the rows changed (`data`), the measurement (`speed`), the unchanged output (`same`), and what was not checked. New `aes-proof.mjs`; the task declares it in `Proof:` and the diff adds what it gives away.
- New `aes-measure.py`, before and after between two commits, and two playbooks of `aes-cycle`: `refactor.md` and `performance.md`.
- `red-check.mjs` refuses a RED where every test fails because something is not built, installed or running (Akashic_finance BUG-011).

Understanding before QA (03 §1.1).

- The orchestrator says back the goal, the problem, the limits and the smallest change that meets it, on top of its questions, and waits. `aes-bind.sh qa` refuses to start QA on a story without **Confirmed by**. A story whose tests already exist is not asked.

The feature map, alive (03 §6).

- A feature someone drove has a card, `docs/features/<slug>.md`, with how to get there, the commands that try it and its gotchas. `aes-features.mjs drive` runs them without a model: `clean`, `changed` or `blocked`. A step can use what an earlier one answered (`/api/accounts/{id}`), so a card does not depend on an empty database. The audit tries again the ones whose code changed. Cards are optional.

The project's own skills (09 §8).

- A procedure someone had to work out becomes a skill of the project, tried whole by a role that did not write it, and approved with the merge of its PR. New `aes-learn.mjs` and `references/learn.md`. An AES update never touches them.
- `aes-doctor.sh` warns about a plugin that brings its own workflow (such as superpowers). With one on, an orchestrator asked to remember a procedure used the plugin's skill and never opened AES's.
- The description of `aes-cycle` names the work that was not finding it.

The instructions and the hooks say the same (06 §6.1).

- `bash-guard.sh` judges each command that a line runs, not the shape of the line. New `commands.py` reads quotes, heredocs, `$(…)`, subshells, loops and variables. Replayed on 4048 different commands that real roles ran in Akashic_finance, Akashic_salud and a copy of the first: the previous version refused 90, this one refuses 12, and none that passed before. 34 of the false alarms were the verifier reading CI next to another command.
- Any role may now read CI and PRs, undo its own edit with `git checkout -- <file>`, unstage with `git reset` and list the worktrees. `git -C <path> push`, `git --no-pager push` and a push inside `$(…)` or `bash -c`, which went through, are refused.
- The orchestrator may use a variable whose value is on the line, and enter a folder in a subshell: `(cd "$dir" && …)`.
- New `aes-agree.mjs`: every command that the contracts, the skills, `CLAUDE.md` and the launchers ask for goes through the real hooks as the role that reads it, alone and inside a longer line. It runs in AES's CI, in the pre-push of a branch that changes instructions or hooks, in `aes-doctor.sh` and in `aes-update.sh`, with the project's adapted files.
- `aes-claude.sh`: Claude Code refused what the contracts ask to run (`aes-base.sh`, `aes-guard.sh`, `npm`…), because nobody was there to approve it: 62 times in the recorded sessions. The hook now approves the kind of command the contracts ask for (new `hooks/headless.py`: reading, git, AES's and the project's scripts, the stack's build and tests, writing in the repository or the temporary folder). Inline scripts, downloads, containers, credentials and the rest of the user's home stay refused, now by the hook, which says the part and another way to do it: a real verifier ended `BLOCKED` because Claude Code refused a shell function and gave none. What `permissions.allow` of the project's `settings.json` grants is approved too, and `AES_HEADLESS_ALLOW` in `.claude/aes.env` adds a project's own programs. With `AES_CLAUDE_PERMISSION_MODE` in `auto` or `bypassPermissions`, Claude Code decides, as before. The role's own tools can open and write the temporary folder: a real verifier ended `BLOCKED` because it could not look at the screenshot its contract asks for. Of 2136 commands that real roles ran, 1576 are approved; the rest are mostly inline Python edits and reads of a library's sources with `cd`, which have another way (the edit tool, a path).

You approve the contract and the close, and the flow the rest (00 §8, optional).

- New `AES_APPROVALS="ends"` in `.claude/aes.env`, off by default; `aes-approvals.sh ends` turns it on. In 145 PRs of two projects the owner returned none, and each task waited 36 minutes (Akashic_finance) or 68 (Akashic_salud) for a click, by the median.
- `aes-flow.sh` approves a task with the verifier's PASS on its commit, the report on its PR, its story and `.scope` in `dev` and no protected path. It turns T0 and technical amendments on too, but an amendment of an item with no approved contract, or that raises the item's budget more than 25 % over its contract (double, if only new tasks bring it) or changes a task's track or proof is the human's. The rules are read from `dev`, never from the PR.
- Still the human's: the contract and any later change of it, `ci/`, `.github/`, `.claude/`, `chore/` with code, `main`, and any PR labelled `aes:human`. `aes-flow.sh who <N>` says who approves one and why; the queue uses it.
- While `dev`'s CI is red the flow merges nothing on top of it, and goes on when it is green. `aes-flow.yml` now runs after `dev`'s own CI too.
- With the train, a PR with the human's files merges alone, so the train needs no second approval.
- **New dependencies** are declared in the item's file and approved with it: `aes-deps.mjs` compares them with the task's manifests and lockfiles, and no label is needed. Also in the `all` mode. 12 of 31 tasks had stopped for that label. Another version, another source, or a package nobody declared still asks for it.
- With `ends`, nobody is asked for a label over a budget or a package, and CI does not run a second time for it:
  - **Budget:** over the margin, the guard sends the programmer back before it ends to look once for what can go, without touching validation, security, error handling or tests, and to record it (`Budget-Review: TASK-NNN: …` in a commit). The guard counts the lines before and after, and asks again only if it grew more than 10 % of the budget. A smaller result is not required. The verifier's report must check it (`aes-proof.mjs`, kind `budget`).
  - **Packages:** new `aes-vet.mjs` looks up every version that comes in, the indirect ones and the declared ones too, in osv.dev and deps.dev: vulnerabilities, malicious, withdrawn or very recent releases (`AES_DEPS_MIN_DAYS`, 7), age, licence and source. Each refusal names the version that has nothing against it. No answer is not a yes. New skill `aes-dependencies`: what only the internet tells, in a table of the PR that the flow requires for a package the contract did not declare; the verifier says where it is used (kind `packages`).
  - `aes-flow.sh` puts `aes:budget-approved` and `aes:deps-approved` on as a record, with the workflow's token, which starts no CI. They still decide nothing unless a person of `AES_APPROVERS` puts them.
  - On the 12 tasks of the two projects that changed dependencies, 9 have nothing against them today; for the other 3 it names the version to take, or the package to update.
  - A task that turned out bigger can be split without the human: new tasks up to double the contract's total. The versions a T0's lockfile brings are looked up too.
- New `aes-demo.mjs <ID>`: what happened between the contract and the demo, in one page.
- **Changed for T3:** with `ends`, the human reads the sensitive code at the demo, before `Accepted`, not before each merge.
- `bash-guard.sh` refuses `gh pr review --approve` and `aes-approvals.sh ends|all` to agents: the human's `gh` session is on the same machine.
- In a public repository, only the reviews of who works on it count (and the flow's). A stranger's approval could put a task on the train.
- `gh-app-token.sh --help` printed the token; now it prints its help.
- Fixed: `aes-flow.sh` and three more scripts read a long answer through `grep -q`, which could take it for a "no" at random (a repeated comment, a PR boarded twice).

From a small GitHub repository made to try all this, with real agents, the app and the real rules (a story of three tasks in 28 minutes, with two approvals).

- **CI does not test again a commit that is already green** when only the PR's description or its labels change: new job `seen` of `aes.yml`. An orchestrator that corrected the description after the verifier's PASS started everything again, and the merge waited for it. Taking off a label that approves something, another base, a "Depends on: #N" or any doubt still run everything.
- **The second review runs while CI does.** `aes-ci.sh <n>` starts it on a task PR (`aes-ocr.sh review --branch <branch>`) and the verifier finds it done. Before, the verifier started it after CI and slept for it, up to 4 minutes at a time, also when it had already ended (median of a review: 169 s in Akashic_finance, 189 s in Akashic_salud). Two at once make one call to the model: the second waits and shows the same result.
- **CI keeps its own copies of its container images.** The public registries limit pulls by address and GitHub's runners share theirs, so a check failed for "Data limit exceeded" with nothing wrong in the change: 4 times in Akashic_salud on 2026-12-26 (`postgres` from Amazon), once in AES's own CI, and none in Akashic_finance since it made its copies (CH-019, 2026-12-22). `ci/aes-images.txt` lists the images; `aes-images.yml` copies them to the repository's ghcr.io when the list changes and every week; `aes.yml` takes the copy and, if there is none, the source, Google's mirror, Amazon or Docker Hub. The update writes the list with what the project uses, and `aes-doctor.sh` says what it lacks.
- The demo asks only for `Accepted` or `Rejected`: it no longer asks the human for `/cost`.
- Fixed: a second review killed halfway left a lock that stopped every later one of that branch.
- Fixed: the second review reported as "stale" or "missing" a lockfile that the PR did change, because it was not told about the files it does not see. It now gets their names.
- Fixed: a task lost its PASS and its approval when another one changed a line next to its own, although nobody had written anything new. `aes-own-diff.sh` now recognises git's own merge of `dev`. A conflict solved by hand, or anything written inside the merge, is still verified again.
- Fixed: `aes-ci.sh <n> --merged` waited for ever when the PASS no longer held. It ends with exit 6 and says to send the verifier, and it respects its time limit.
- Fixed: `aes-items.mjs claim` refused a new item until its contract was in `dev`, and the other sessions' `overlap` did not see it. Its number (`allocate`) is enough.
- Fixed: a verifier ended BLOCKED because Claude Code denies to a subagent a command with an expansion only zsh has (`${(j: :)x}`), which it cannot read. `bash-guard.sh` says so first and gives the plain way, so the role goes on.
- Fixed: a PR approved just as its CI ended waited up to an hour. GitHub answers "unstable status" while a check that is not required still runs, and `aes-flow.sh` only knew "clean status".
- Fixed: `aes-deps.mjs` took the addresses where npm's authors take donations (`funding` in `package-lock.json`) for a place packages come from, and asked the human for a label over the first npm package of a project. It now reads only where each package is downloaded from, and sees what it was missing: git over ssh, `yarn.lock`, a git in `uv.lock` and a tarball in `pnpm-lock.yaml`.
- Fixed: `setup-repo.sh` said that the app had access to a public repository when it was not installed on it (any token can read one). New `gh-app-token.sh --reaches`, used by `setup-repo.sh`, `aes-doctor.sh`, `aes-flow-setup.sh` and `aes-approvals.sh`, which say what to click: GitHub only takes it from the web.
- Fixed: `setup-repo.sh` stopped at a folder with `git init` and no remote.
- Fixed: `aes-mutate.py` with several `*.verify` could show, as the proof of a caught mutation, the line of one that passed.

From the closes of Akashic_salud and Akashic_finance.

- New `aes-adversarial.sh run <ID> <behaviour.md>`: the three passes in one command, with their cost. Each orchestrator wrote its own.
- A git `pre-commit` runs `aes-each-commit.sh --now` on `task/` and `chore/` branches when a commit changes code: 4 of 6 commits of one branch did not build on their own. It checks the files as they are in the checkout, and leaves it to CI where the packages are not installed. A project's own `pre-commit` stays. Existing clones get it at their next delegation.
- `aes-ci.sh <n> --label <label>` waits for a label only a person puts, and then for the CI it starts.
- `aes-mutate.py` takes a `*.verify` as its test, and `failed_re` and `ran_re` in the text format. Its copies, and those of `aes-measure.py`, are not made in a `/tmp` that is memory.
- `run-verify.sh` gives each command the same colour settings here and in CI. `aes-lock.sh` takes ports below the system's own range. `aes-note.sh` knows the item that the session reserved. A task that cannot be delegated says the command that fixes it.
- `aes-design-note`: who waits and what happens under constant load, every way to do what a criterion forbids, and a property for each constructor that validates.

Smaller ones.

- `aes-cases.py --item <ID>` and the tag `@adversarial` let the metrics say how many tests exist because of the adversarial passes.
- `aes-each-commit.sh` has a log of its own. A second review that runs out of time says how to give it more.

When upgrading, merge the agents in `.claude/agents/`, and the step "Lessons and feature cards" and the job `seen` (with the `needs` and `if` of `checks` and `aes`, and `actions: read`) of `.github/workflows/aes.yml`, and its step "Container images" (with `aes-images.sh` in the list of scripts and `packages: read`), from their `.aes-new` copies. Without the first step, only the pre-push checks the close; without the job, CI repeats itself as before; without the last one, the public registries' limits still stop CI.

## [2.25.0] — 2026-12-24

Hooks and contracts, from the failures of Akashic_finance's US-003.

- Every refusal of the hooks names the refused part and the allowed way, or says there is none and who decides. The contracts and 06 §6.1 now separate a correction (follow the way the refusal gives) from a denial (`BLOCKED`).
- `bash-guard.sh` reads each line as its own command. Removing a tool's leftover before running a `ci/` script is no longer refused, and a `git push` on a second line no longer gets through. `cp` out of a protected folder is a read. QA can write its own files in `specs/` from the terminal.
- The verifier and the auditor can write outside the repository, and can no longer delete or overwrite the repository's files from the terminal.
- The verifier may shorten or save one read of CI (`gh run view … 2>&1 | head -60`).
- New `aes-mutate.py`: runs the tests against mutations in a disposable copy of a commit, with a control before and after, and removes everything at the end. The mutations are plain `key: value` text: Claude Code asks for approval of JSON on every run.
- A branch's reservation ends with its role, also when it ends `BLOCKED`. Delegating again needs no manual release, and a refusal says which session or which files are in the way.
- Exceeding the budget no longer makes the programmer end `BLOCKED`: it finishes `In Review` with the figures as a pending approval, up to twice the budget. CI still fails until the human puts the label or the task is split.
- The hooks refuse `gh pr checks --watch`: it also waits for `aes/verifier`, so it never ends on a task's PR. The refusal names `aes-ci.sh`.
- `aes-ci.sh` no longer gives the result of the commit before the last push while GitHub still shows it. A verifier's PASS that arrives after the merge no longer leaves a red `aes-flow` run.
- `run-verify.sh` detects a missing command on machines whose language is not English.

What runs where, from the same story and the 57 pre-push runs of that project (270 minutes, 6 failures).

- The pre-push hook takes seconds. It refuses what CI would refuse first (a conflict, the route, the surface, the format) and no longer runs CI's whole job in containers. `AES_PREFLIGHT="full"` in `.claude/aes.env`, or `git config aes.preflightMode full`, keeps the previous behaviour.
- The role's gate runs the tests again, once, at the end of the programmer's work. It runs `stack_task` of `ci/stack.sh`: only the tests that the change can break. **`stack_task` is now required**, and `stack-check.sh` fails without it. `aes-update.sh` writes it in Rust workspaces, with the new `ci/aes-crates.sh` (the changed crates and those that depend on them). In another stack the update stops and says how to add it. Tests that take more than `AES_GATE_SECONDS` (780) stop the role from ending. Before, the hook ran out of time and the role ended with nothing tested.
- A PR into `dev` with only documents (a specification, a close, a T0) skips the build, the tests and the audit in CI. The push to `dev` still runs them. A close of this kind is no longer tested before it merges, only on `dev` after it, and it no longer publishes the evidence artifact and its comment. The orchestrator waits for that run, and a red `dev` stops the other merges.
- A task can be stacked on another of the same item that is finished and not merged yet (`aes-wt.sh open <task> <parent task>`). The guard, the budget and the pre-push compare it with its parent, and with `dev` once the parent is merged. `aes-graph.mjs` no longer reports the pair as an overlap.
- The flow brings `dev` into a PR whose `Depends on: #N` has just merged. Before, with disjoint files, it was left with its red check and nothing ran it again.
- An interrupted pre-push run removes its containers, network and folder. The next run removes what a killed one left, and the build caches of branches that no longer exist.
- `aes-doctor.sh` and `aes-task.py` ask for Docker, act and PyYAML only in full mode. `aes-metrics.mjs` counts quick runs apart.

Navigation and reviews.

- New `aes-map.sh`, the code map, for every role and in every project: `find` (where something is), `file` (what a file declares, with its lines) and `symbol` (who uses it). It uses Graphify at a fixed version, installed by `aes-doctor.sh`, updates itself on each call, and completes the graph with an exact text search. It replaces the optional Graphify pilot and its git hook.
- The map is an aid. A role that cannot use it searches the text, says so and goes on: it never ends `BLOCKED` for it.
- `aes-outline.sh` gives the signatures of Rust code. It no longer ends the list, without a word, at the first file with nothing public, and it says when it cuts a long one.
- New `aes-ocr.sh refute <id> "<reason>" <path>:<from>-<to>…`: a finding the verifier refutes stays refuted while the lines that prove it are there. Before, merging `dev` started the review over and asked for the same refutation again. A critical finding is still only the human's to dismiss.
- `aes-update.sh` no longer blames the update for a `.verify` that fails the same without it, or that has no time to end.

The launchers' prompts for Codex and Claude say the same. If the verifier runs in Claude Code without a person to grant permissions, allow the commands its mutations need, as for any other test.

When upgrading, merge the five agents in `.claude/agents/`, the guard and code map lines of `CLAUDE.md`, the permission of `.claude/settings.json` and `.github/workflows/aes.yml` from their `.aes-new` copies. Without the workflow's change, documents keep running the whole CI. The pre-push changes to quick by itself: `aes-update.sh` adds `AES_PREFLIGHT` to `.claude/aes.env`.

## [2.24.0] — 2026-12-24

- Require independent design, review and challenge for classified code changes. Keep QA writing on its configured model. Review uses Sonnet 5.6 or GPT-6.2 Sol at medium effort. OpenCode QA projects must explicitly choose an approved review provider with AES_BIND_ADVERSARIAL.
- Check structured proposals, conflicting expectations and protected adversarial RED/GREEN evidence.
- Add stateful testing and targeted mutation guidance. Bound local libFuzzer campaigns for applicable targets with Linux user systemd and shared corpus storage.

## [2.23.4] — 2026-12-22

- Scope orchestrator instructions to the main session. Retry an empty BLOCKED programming or QA turn once and preserve the selected Codex model and effort. Record observed turn models from local sessions.
- Release native verifier and auditor worktrees at successful handoff. Count each failure control once.
- Set 30-second OpenSSH keepalives during local preflight setup for SSH pushes without a custom transport.

## [2.23.3] — 2026-12-22

- Run worktree helpers through Bash and expose pipx-installed Semgrep in local CI. The doctor verifies the runner image.
- Reject missing commands as verification evidence in both RED and green checks. Run declared acceptance formatting and TypeScript checks before QA handoff.
- Report linked Claude token estimates, observed Codex account quota and OCR usage at close.

## [2.23.2] — 2026-12-21

Local PostgreSQL checks now require a password over loopback. Docker-based verification scripts get a disposable rootless daemon with its own Unix socket. See the reference profile for Linux requirements.

## [2.23.1] — 2026-12-20

The updater now prepares isolated PostgreSQL before the first push when test fixtures declare an official Docker image, a fixed loopback port and matching disposable user and password. Existing project configuration is preserved. Conflicting declarations require explicit configuration.

## [2.23.0] — 2026-12-20

- Run incremental OCR locally through OpenCode and reuse saved reviews for unchanged commits.
- Validate proposed pushes in isolated Docker sandboxes with persistent build caches and optional project-declared PostgreSQL services.
- Isolate parallel agent sessions, reserve new backlog IDs locally and test compatible overlapping task commits together.
- Track review usage, build durations and coordination waits. Pause repeated failures for owner review.

### Upgrading

Keep the new SessionStart hook when merging customized Claude settings and restart sessions. Reconcile the AES workflow to remove legacy remote OCR. Local checks require Git 2.38+, Python with PyYAML, Docker, act, Node and configured OpenCode. See the reference profile for setup.

## [2.22.0] — 2026-12-20

A task's CI waits for what is cheap before what is slow, and does not pay for the same review twice. It started with a project's PR #64: about 28 of its 39 minutes of CI were the second review (Open Code Review), which ran before the build, ran again for a label, and once failed CI on a "does not compile" whose build had passed.

### Changed — aes.yml in three jobs
- **`checks`** is everything the old `aes` job did except the second review, and the **second review** is a job of its own that runs at the same time. A broken build is red in minutes, not after the review. Wall time is the longer of the two, no longer their sum.
- **`aes`**, the required check of both rulesets, is now a gate of a few seconds: green only if `checks` passed and the second review passed or did not apply. The name does not change, so no repository changes its rules.
- **The stack's declarations** (`stack-check.sh` without `--tools`) run before the stack's setup: a language the adapter does not declare stops CI in seconds. In PR #64, an undeclared `sql` waited 4 minutes of review to be told.

### Changed — the second review
- **The same review is not paid for twice.** Its key is what the model would see: the task's own diff from the merge base (blob ids left out), the context, the tool's version, the model and the effort. A label (`aes:review-dismissed`), an approval, an edited description or a merge of `dev` that leaves the task's lines alone re-run CI on the same key. The earlier review is then restored with `actions/cache` and decides the same way, without calling the model. A reused critical finding still fails until it is dismissed. A partial review is not kept. `ocr-review.sh --key` prints the key.
- **A critical finding that only claims the code does not build** ("does not compile", a compiler's error code such as E0716, TS2345 or CS0103) is a warning, not a failure. The build is a required check and decides that with a compiler (05 §7.1).
- A dismissal (`aes:review-dismissed`) holds only while the PR's own changes are the same. The review job checks this itself, because it no longer waits for the job that removes the label.

### Changed — local and waiting
- **`ci/validate.sh`** checks the stack contract before the build. An undeclared language fails at the programmer's end-of-role gate, not in CI. The tools (`--tools`) stay with `aes-doctor.sh`.
- **`aes-ci.sh`** says red as soon as the job `checks` fails, even if the second review is still running.

### Added — a sandbox for AES's own CI
- **`tests/ci/`** runs `aes.yml`'s rules, `ocr-review.sh` and `aes-ci.sh` against the simulated GitHub of `tests/flow` and a stand-in OCR. It needs no network, model or token and takes seconds. It has 31 scenarios.
- A `pending` scenario is a proposed fix not made yet. It must fail, and it says which check still fails. The fix's PR turns it into a `scenario`, and a pending one that passes fails the suite.
- It runs in AES's CI next to `tests/flow`.

## [2.21.1] — 2026-12-16

### Fixed
- **The Rust probe failed on a machine with no rustup default** (Akashic_finance on Linux), even with the project's `rust-toolchain.toml`. It copied the file into the temporary folder only after `cargo new`, which already needs a toolchain. The file now goes in first.
- **`aes-doctor.sh --probe rust` on its own stopped with "root: unbound variable"**: it runs before the project's root is set.

### Upgrading
`bash .claude/scripts/aes-update.sh`.

## [2.21.0] — 2026-12-16

Portability across machines and systems, and Codex as the orchestrator. It started with a project folder on a disk that Windows and Linux both mount (Akashic_finance).

### Added — what belongs to the machine leaves the project
- **`aes-machine.sh`** (sourced by the scripts that need it) knows the platform (`windows-x64`, `linux-x64`, `darwin-arm64`…), this user's AES cache, this machine's `~/.config/aes/app.env`, and the app's key that works here.
- **Semgrep and Open Code Review** are installed once per machine and platform, in the user's cache. Before, they went in the project's `.aes/tools/`, where Windows and Linux mixed a virtual environment and native binaries. The old folder is no longer used.
- **The app's key:** `.claude/settings.local.json` is in the project folder, which another system may share, so its path may be the other system's. `gh-app-token.sh` now tries, in order:
  1. that path;
  2. this machine's `app.env`;
  3. the same file name in `~/.aes/`.

  `~` works in the path, and it is now the default (`~/.aes/aes-agent.pem`).
- **`aes-machine.sh setup`** (and `setup-repo.sh --local` from AES) prepares a machine for a project that already exists. It changes no versioned file and touches nothing on GitHub:
  - credentials from this machine's `app.env`;
  - a path of the form `C:/Users/<you>/.aes/<file>` becomes `~/.aes/<file>`;
  - the board's hook;
  - the skills;
  - `aes-doctor.sh --fix`.
- **`aes-doctor.sh --fix`**, with a new section, "This machine". It repairs what it can without touching a versioned file:
  - worktrees linked by relative paths (git 2.48+), so each system finds them where it mounts the disk;
  - files that differ only in line endings, or only in the executable bit;
  - `node_modules` installed by the other system (native packages are published per platform), reinstalled here.

  It also checks bash 4+ (macOS ships 3.2), the eol rule in `.gitattributes`, and a Rust `target/` shared by both systems. The Rust probe now respects the project's `rust-toolchain(.toml)`.
- **`.gitattributes` seed** (`* text=auto eol=lf`), as Akashic_finance had to add by hand (CH-006).

### Added — Codex as the orchestrator
Before, Codex opened in a project loaded nothing of AES: it had no `AGENTS.md`, no skills where it looks, its hooks did nothing without a role, and it could not start the roles bound to Claude.
- **`AGENTS.md`** (a seed) sends Codex to `CLAUDE.md`, whose instructions are its own too. It adds only what differs for Codex: delegating without subagents.
- **AES's skills are copied to `.agents/skills/`**, where Codex reads a repository's skills. A copy, not a link: Windows turns links into text files. With Codex on the machine, the third-party skills also go to `~/.agents/skills`. OpenCode reads both folders; for a name it sees twice it only logs a warning, and the copies are the same.
- **`codex-guard.sh` guards the orchestrator.** With no role, the same hooks run as for Claude Code's main session: no code or tests, no `cd` into a worktree.
- **`aes-claude.sh`** runs a role bound to Claude as its own headless session (`claude -p --agent <role>`). It uses the binding's model and effort (`claude[:<model>][@<effort>]`), applies the end-of-role gate with one resume, and records the cost in `.aes/costs.csv`. The hooks see the role through `AES_ROLE`. On a subscription plan, `claude -p` draws from its Agent SDK credit.
- The `aes-cycle` reference `orchestrator-codex.md`, and 06 §12 for the orchestrator in another harness.
- **The doctor checks Codex's side** when Codex is on the machine: `AGENTS.md`, `.agents/skills`, `.codex/hooks.json`, and `aes-claude.sh check` if a role is bound to Claude.

### Fixed
- **On Windows, a path in another form looked outside the repository, and the hooks let it through.** Paths like `/tmp/…` (MSYS), or 8.3 short names like `RUNNER~1`, did not match the root git gives (`C:/Users/…`). `lib.sh` now converts both to the long Windows form, including a file that does not exist yet. Found by the new Windows CI.
- **`.codex/` was not a protected path for the CI's guard** (only for the hooks). `.codex/` and `.agents/` are now protected everywhere: hooks, guard, flow and CODEOWNERS (`.opencodereview/` too).

### Changed — AES's CI
- **`tests/portability/`** runs on Linux and Windows. It covers the platform, the key found from the other system's path, the doctor's fixes, worktrees that survive a moved folder, Codex's orchestrator hooks, and `aes-claude.sh` with a stand-in for `claude`. macOS is documented, not tested.

### Upgrading
1. `bash .claude/scripts/aes-update.sh`.
2. On each system that opens the project: `bash .claude/scripts/aes-machine.sh setup` (once).
3. To orchestrate with Codex: open `codex` in the project and trust its hooks (`/hooks`), then `bash .claude/scripts/aes-doctor.sh`.

## [2.20.0] — 2026-12-16

The flow of PRs, checked end to end. 183 runs of `aes-flow.yml` in Akashic_finance were read: every approval was handled, and the only PRs merged by hand were the train's (SP-001, fixed in 2.18.2). Reading the workflow against them still found gaps that would stall a PR in silence, and the train only formed when someone remembered to build it.

### Added — T0 approved by the flow (04 §10, 00 §8)
- **`aes-flow-setup.sh --t0`** sets `AES_AUTOMERGE_T0=1`. Then the flow approves a `chore/` PR into `dev` whose diff shows no behaviour, and it merges when CI is green. The diff must have:
  - no production or test line, by the guard's count (docs and lockfiles count for neither);
  - no manifest (a lockfile alone is an update within the declared ranges);
  - no protected path and no migration.

  Anything else gets a comment with the reason and waits for the human. A later commit that breaks a rule takes the approval back. The label `aes:human` keeps a PR for the human. Before, `AES_AUTOMERGE_T0` only turned auto-merge on, and the PR still waited for an approval.
- **`aes-update.sh` approves its PR with your `gh`**, as `aes-record.sh` did: you ran it. An AES update changes protected paths, which only the owner approves (CODEOWNERS), so the flow's approval could never be enough. It does not approve when the update left points for a person; `--no-approve` opts out.

### Added — the train drives itself (07 §10.1)
- **The flow builds the train** when its cars are ready and none is open: after a boarding, a car's green CI or PASS, a landing, and every hour. Before, boarded PRs waited until someone ran `aes-train.sh build`.
- **The train forms when it saves work.** An approved PR boards with another approved PR waiting to merge only if they touch the same files, or both touch a shared one. A PR that overlaps none merges alone. Since 2.18.2 the first approved PR always merged alone, so a train almost never formed.
- **A car set aside goes on by itself.** A car whose conflict no tool resolves, or that changes workflows (the app may not push them), leaves the train with a comment and `aes:conflict`. It boards again after a new commit, with its approval kept. A single remaining car just merges.
- **Red train:** the flow says so on the train's PR, once per commit. `aes-train.sh drop <N>` also works on a train the flow built: it closes the train, and the flow builds the next one without the car.
- **After landing:** the cars' labels and branches, and the train's branch, are cleaned up.
- `aes-ci.sh --merged` exits 5 only if no train appeared after 15 minutes (`AES_TRAIN_WAIT`).

### Added — the hourly sweep (07 §10)
Every open PR is looked at again every hour. It catches an event GitHub lost, an app token that failed once, a head without `aes/verifier`, and a car nobody took. When all went well it changes nothing, and comments are posted once per commit. `AES_FLOW_SWEEP=0` turns it off.

### Changed — the flow's logic is a script, tested
- `aes-flow.yml` runs `ci/aes-flow.sh` **from `dev`**, so a PR cannot change the rules that approve it.
- **`tests/flow/` in AES** runs 36 scenarios against a simulated GitHub (`sim.py`: a fake `gh` over real git repositories) in AES's own CI. They cover approvals, the PASS, updates, conflicts, T0, technical amendments, the train, the merge queue, releases, drafts and the sweep.

### Fixed
- **With `AES_TRAIN=1`, no PR was updated or marked as conflicting**, including those not on board. A PR that merged alone and conflicted waited in silence. Now only boarded cars are skipped.
- **A car dropped from a train boarded again** on the next pass, because it was still approved. It now waits for a new commit.
- **The branch name went into a script inline** (`${{ github.event.pull_request.head.ref }}`), a script-injection risk actionlint flags. It now goes through the environment.
- `actions/create-github-app-token@v3` (Node 24; v2 warned on every run).

### Upgrading
1. `bash .claude/scripts/aes-update.sh`. The workflows go in their own commit, with your identity.
2. Optional: `bash .claude/scripts/aes-flow-setup.sh --t0` turns on T0 approved by the flow.
3. Until `dev` has `ci/aes-flow.sh` (this update), the update's own PR is merged with your approval as before.

## [2.19.2] — 2026-12-16

From the close of US-001 in Akashic_finance.

### Changed
- **AES's own maintenance leaves no backlog row** (04 §10, 09 §2). `aes-update.sh` and `aes-record.sh` added a `CH-NNN` row ("update AES to 2.19.1") to the project's backlog on every update. The backlog is the project's. The branches are now `chore/aes-<version>` and `chore/aes-record-<mode>`, and their PRs change only AES's files. Rows already in a backlog stay as history.

### Fixed
- **A `.criteria` criterion that nothing checks stopped CI** (FL-US-001-2). `aes-graph.mjs` now warns about it once QA's tests are in, if no acceptance test carries its tag and it has no `.verify`.
- **A misleading red in the dependency audit.** When an earlier step failed (the guard red over `[dependencies]`), the stack setup was skipped and the audit ran without its tools ("no such command: audit"). The audit now runs only if the stack installed.
- **A new task branch rejected at its first push.** A branch created before a workflow change reached `dev` differs from `dev` in `.github/workflows/`. GitHub reads that as changing the workflows, and the agents' app has no permission for that. `bash-guard.sh` now stops that first push and says to bring `dev` in (`aes-sync.sh <branch>`).
- **The guard's `[dependencies]` FAIL now shows what each manifest changes**, line by line. A new direct dependency that was already in `Cargo.lock` as a transitive one (`tempfile`) left the lockfile unchanged and went unnoticed in the approval.

### Documentation
- **The verifier and input that needs a real console** (a prompt without echo). The verifier no longer reports BLOCKED for that part alone. It checks what its tools reach, and marks the rest "to check in the demo with the owner". On Windows, it drives a real console only if the brief asks.

### Upgrading
1. `bash .claude/scripts/aes-update.sh`. The `aes.yml` change goes in the workflows commit (your identity).
2. The `CH` rows of earlier AES updates can stay or go: they are not product work.

## [2.19.1] — 2026-12-16

### Fixed
Two false gaps in `aes-harness.sh` (Akashic_finance):
- **Item 5, browsers cached.** A suite that uses Playwright only for the API (`request`) installs no browsers in CI, so there is nothing to cache. It is now `n/a` when no workflow or action runs `playwright install`. Before, it was a gap whenever the text `ms-playwright` did not appear.
- **Item 15, migrations with a timestamp.** The README in an empty `migrations/` folder counted as "the last migration added", numbered by hand. Only migration files count now: not README, `.gitkeep`, `.md` or `.txt`, and only files that still exist outside a tool's folder. A third-party skill's `.claude/skills/archify/migrations/…` in the history counted too.

## [2.19.0] — 2026-12-16

### Added — the audit of the whole product (05 §15)
Every review of the cycle (the guard, Semgrep, Open Code Review, the verifier) looks at one task's diff. Nothing looked at the product as it stands: drift from the ADRs and the catalogue, the same thing solved twice, weaknesses spread over several files, slow paths, dead code.
- **When:** before every release (step 0 of the release), and every `AES_AUDIT_EVERY` closed items if the project wants (`aes-audit.sh due` after each close; 0 by default).
- **`.claude/scripts/aes-audit.sh run <name>`** is the deterministic pass over the whole repository at HEAD. It writes the raw outputs and `numbers.md` to `.aes/audit/<name>/`:
  - Semgrep with `AES_SAST_CONFIG` on every file;
  - the dependency audit;
  - duplication (jscpd 4.0.5);
  - size per folder;
  - the adapter's `stack_audit`, if `ci/stack.sh` defines one.
- **The auditor role** (`.claude/agents/auditor.md`, binding `AES_BIND_AUDITOR`) is read-only like the verifier, in hooks and gates. It covers:
  - security over the whole product: every entry point and its authorization, input, secrets and personal data;
  - conformance with the architecture, the ADRs and the catalogue;
  - performance, measured where it can be;
  - dead code.

  It reports findings with evidence and severity (02 §9). It does not judge taste.
- **The findings become backlog items:** a BUG with severity for behaviour, a CH for the rest. `[aes]` findings go to the methodology (09 §2). A release does not leave with an open Critical finding. aes-cycle `references/audit.md` has the procedure and the A1 brief.

### Changed — a family other than the programmer's is a recommendation, not a restriction (06 §12)
- **The verifier (and the auditor) can run in OpenCode or Codex too.** `aes-oc.sh` and `aes-codex.sh` used to refuse them. A project can run every role on one harness, all Claude or all Codex.
- **`aes-doctor.sh` gets a "Families of the roles" section.** It warns, and never blocks, when the verifier or the auditor shares the programmer's family.

### Fixed
- **A second review in CI that is not configured was invisible.** In Akashic_finance it never ran, because there was no `AES_OCR_TOKEN` secret or `AES_OCR_MODEL` variable: CI warned only in a log, and the PR comment simply stopped appearing. `aes-doctor.sh` now checks the repository's configuration with the human's gh and says what is missing.

### Upgrading
1. `bash .claude/scripts/aes-update.sh` adds `auditor.md`.
2. In `.claude/aes.env`, set `AES_BIND_AUDITOR` (and `AES_AUDIT_EVERY` if you want audits between releases).
3. The first audit comes with the next release.

## [2.18.2] — 2026-12-16

Fixes from Akashic_finance's SP-001, the first Spike and the first item with the train turned on.

### Fixed
- **The train with one PR waited for ever.** With `AES_TRAIN=1`, an approved PR boarded, but nobody built the train, so the human merged all six of SP-001's PRs by hand.
  - **A train of one car is a merge.** If no other PR is on board and no train is open, `aes-flow.yml` merges an approved PR by itself, as without the train.
  - **Otherwise the orchestrator builds the train.** `aes-ci.sh <n> --merged` ends with exit 5 when its PR is on board and no train is open, so the orchestrator runs `aes-train.sh build` and then `land`. `references/train.md` says so.
- **The guard skipped a budget written with short names** (FL-SP-001-3: "**Producción:** 260" under "## Presupuesto"). Nobody knew the limit did not exist.
  - Short names now count under a "## Budget" / "## Presupuesto" heading: Production/Producción, Tests/Pruebas.
  - A T2/T3 task whose budget the guard cannot read now FAILS (04 §3). A task in progress without one needs its budget added before its next run.
- **A Spike's close could not pass CI without tests** (SP-001 added a `.verify` just for that). `ci/aes-ctx.sh` asks for no acceptance of its own for an `SP-NNN`, at its tasks or at its close.

### Added
- **The Spike path** (aes-cycle `references/spike.md`, 01 §7):
  - **Definition:** questions, a time limit, an evaluation method and the expected result.
  - **Prototype:** it lives in `spikes/<ID>/`, outside the workspace. The verifier checks it against the questions, and it is deleted at close.
  - **Result:** a report in `docs/spikes/<ID>.md` and an ADR. No acceptance tests and no regression.
  - **What it leaves open** goes to the refinement of the stories it affects.
- **`specs/<ID>/<TASK>.checks`**, a task's own checks. When the file exists, the end-of-role gate (and the programmer's baseline) runs it instead of `ci/validate.sh`. It is for a surface the workspace's checks do not cover, such as a Spike's prototype, so each cycle does not rebuild the whole workspace: SP-001's Codex rebuilt GPUI on every cycle, most of its 2 h 9 min. CI still runs everything.
- **aes-design-note** covers three more things:
  - where the guard reads the budget;
  - what a package outside the workspace does not inherit: its test dependencies, its lints and its toolchain (FL-SP-001-1);
  - for a client of an external system, look at the real system first and ask for tests of the server's rejections (FL-SP-001-2 and FL-SP-001-4).

### Upgrading
- Run `bash .claude/scripts/aes-update.sh`.

## [2.18.1] — 2026-12-15

Fixes from the closes of Akashic_finance's BUG-001 to BUG-004, the first items with roles in Codex.

### Fixed
- **`aes-ci.sh` said "CI green" while the `aes` workflow was still queued** (FL in BUG-003, PR #22). A queued workflow may have no check run yet, so only `aes-flow` was listed. Now:
  - every workflow run of the commit that a push or the PR started (`push`, `pull_request`) and that has not completed counts as running;
  - every check the branch requires (its rules) counts as running until it appears, except `aes/verifier`.

  It does not wait for workflows that wait on something after CI: a review, a status such as the verifier's, or an environment's approval (`waiting`, `action_required`). Otherwise the verifier would never be launched. `AES_CI_IGNORE` in `.claude/aes.env` (a regex of workflow names) leaves out any other one.
- **An item checked criterion by criterion** (`specs/<ID>/<ID>-AC-NN.verify`, with no Playwright tests and no `<ID>.verify`) turned the acceptance step red at its last task and at its close (BUG-004; Akashic applied it by hand). Now any `.verify` of `specs/<ID>/` counts for the whole item, in trains as well.
- **QA could not confirm RED on its own uncommitted `.verify`** (FL-BUG-002-1). `run-verify.sh` read the copy from `HEAD`, where QA's work is not yet committed, and QA ended BLOCKED. `run-verify.sh red . …` now reads the working tree. The QA contract and aes-cycle use it.
- **The guard's production budget counted lines from `dev`** (FL-BUG-004-3). Locally, the guard compared the task with the tip of `origin/dev` (a two-dot diff). When `dev` moved while the task worked, the lines that BUG-003 and BUG-001 changed counted as the task's: `FAIL [budget] 5`, then `6`, against a budget of 3. Its real count was 3. The budget now counts from the merge base. In CI nothing changes, because HEAD is the PR's merge with the base. `--keep-budget` (keeping `aes:budget-approved` after new commits) counts only the PR's own production too, not the `dev` it brings in.
- **The end-of-role gate showed the wrong output.** With one shared log, a failing guard showed the last lines of `validate.sh`, which had passed, so `*.gate.log` did not say why. Each check now writes its own output, and the message shows, for each failed check, its `FAIL`/`WARN` lines and then its last lines.
- **The metrics showed Codex roles as "opencode codex:…"** and put them inside the OpenCode cost. `aes-metrics.mjs` now lists them as Codex, with a separate "Codex: plan quota" line.
- **The verifier could not read CI** (FL-BUG-001-4). `gh pr checks 24; gh pr view 24` was refused with "subagents do not publish…", so the verifier re-ran everything. It is still refused, because the verifier reads one command per call, but the message now says exactly that.

### Added
- **`ci/aes-bom.sh`: no UTF-8 BOM in what a change adds or edits** (FL-BUG-001-2: Codex on Windows saved a test with a BOM, and prettier and tsc accepted it).
  - It runs in CI on every PR (step "Text files without a BOM") and in the end-of-role gate of QA, programmer and mechanic.
  - `--fix` removes the BOM. The roles can run it, so nobody needs an inline script that a hook would refuse (FL-BUG-001-3).
- **`probe:docker` for `AES_DOCTOR_CHECKS`.** It runs `docker info`. If the engine is not running and Docker Desktop is installed, it starts it and waits up to `AES_DOCKER_WAIT` seconds (90). Every item began with the human opening Docker Desktop.
- **Proposals for AES no longer go to the project's backlog** (09 §2). Akashic's backlog had CH-009 to CH-015 to change AES's own scripts and workflows. A project chore cannot change files that the next AES update overwrites, and it mixes the methodology's work with the product's.
  - A control whose fix lives in AES is written `[aes][<layer>] …` in the item's record.
  - `aes-note.sh proposals` lists those controls from every record and retrospective, for the human to take to AES's repository.
  - aes-cycle (close, retrospective), aes-harness and 09 say so.
- **`run-verify.sh` flags a slow command** (over `AES_VERIFY_WARN`, 60 s): it will run on every PR once its item closes (FL-BUG-004-2).
- **The prompt of a Codex role** says how the hooks judge it: one simple command per call, no inline scripts (`python -c`, `node -e`), no commands joined with `;` or `&&`, and edits only with its edit tool. Two avoidable BLOCKEDs had this cause (FL-BUG-001-3, FL-BUG-004-1).
- **A `.verify` stays cheap** (QA contract and Q1). It runs on every PR from its close on: a few seconds, with no image build and no full build (BUG-003: the first `.verify` built the release image).

### Upgrading
- Run `bash .claude/scripts/aes-update.sh`. Then, in `.claude/aes.env`, replace a `docker info` check with `probe:docker` (for example `Docker (Postgres and the image)|probe:docker`).

## [2.18.0] — 2026-12-15

### Added — the integration train (07 §10.1, opt-in: `AES_TRAIN=1`)
With several items in parallel, every merge into `dev` left the other PRs behind it. Each of those PRs then needed `dev` brought in, its CI run again, and an agent session for each conflict, one PR at a time. The train integrates PRs in small batches instead, like a merge queue but with no dependence on GitHub's plans, and it resolves conflicts too.

- **An approved PR into `dev` boards** (label `aes:train`) instead of merging, and nobody brings `dev` into it. `aes-flow.yml` does this when `AES_TRAIN=1`, and stops updating and marking conflicts on PRs that are not trains.
- **`.claude/scripts/aes-train.sh`** has these commands:

  | Command | What it does |
  |---|---|
  | `status` | Lists boarded PRs and whether each is ready |
  | `board` | Boards a PR by hand |
  | `build [--max 4] [--exclude N,…]` | Builds `train/<stamp>` from `dev`, merging the ready cars in order as merge commits `aes-train: <branch> (#N)` |
  | `continue` | Resumes after a hand resolution |
  | `drop <N>` | Takes a red car off and rebuilds without it |
  | `land` | After the merge, removes labels and deletes branches |
  | `abandon` | Drops the train |

  A car is ready when it is approved, its CI is green, and, for a task, the verifier's PASS is on its head.
- **Automatic resolutions** live in the new `.claude/scripts/aes-resolve.sh`, which `aes-sync.sh` also uses: the backlog row by row, the append-only lists, and `git rerere`, which `build` turns on and which replays any resolution made once.
- **When `build` cannot resolve a file,** it stops with each file and its owner. Each owner resolves in one session, with the T1 brief in `references/train.md`. On a `train/*` branch, `role-guard.sh` lets the programmer write only the listed files, and `subagent-gate.sh` checks that no markers are left plus `validate.sh`. `aes-wt.sh delegate` accepts the train's open worktree.
- **CI `kind=train`** (`ci/aes-ctx.sh`) runs the union of what each car's own CI asked for (criteria and `.verify`, computed per car on the result) plus the full regression of the result. A train goes only to `dev`.
- **Approving the train** (`aes-flow.yml`, step 1t). The flow approves a train only if every merge commit is an open, approved PR at the same head (a task with its PASS), and the merge changed nothing beyond git's own merge except the backlog and the lists. It checks this with `git merge-tree`. Then the train merges when CI is green. Anything resolved by hand, including a resolution replayed by `rerere`, is the human's to approve. CODEOWNERS can still ask the human for files they own: one click per train.
- **Turning it on:** `aes-flow-setup.sh --train` sets `AES_TRAIN=1`, lets Actions approve PRs, and creates the `aes:train` label.
- **Docs:** aes-cycle (`references/train.md`, sections 2.9 and 3.8, parallel), 07 §10.1, and the CLAUDE.md template.

### Upgrading
1. Run `bash .claude/scripts/aes-update.sh`. Nothing changes until you turn the train on.
2. To use it, run `bash .claude/scripts/aes-flow-setup.sh --train` with your own gh. The PRs approved after that board the train. To turn it off, use `--no-train`.

## [2.17.0] — 2026-12-15

Items in parallel no longer collide in the backlog.

### Why
Every item marked its status in its row of `docs/backlog.md`: `Ready` at the start, `Accepted` at the close. Git treats changes to adjacent lines as a conflict. Four defects in parallel (BUG-001…BUG-004, rows one under another) collided on every `Ready`. Each collision cost a merge, a push and a new CI run (Akashic_finance #20, #22).

### Changed
- **An item's status lives in its story file from `Ready` on** (`specs/<ID>/<ID>.md`, the "Status"/"Estado" line of its header). The item's PRs do not touch its backlog row, and each item writes its own file.
  - The `Status` column holds the status of items without a story file: Draft, a new defect, a short-path chore.
  - `Released` is the one status a release writes in the column.
  - The effective status is `Released` if the column says so; otherwise the story's; otherwise the column's.
  - The board, `aes-items.mjs` and `ci/defect-gate.sh` read the effective status. 02 §11 says so.
- **aes-cycle.** `Ready` and `Accepted` go in the story through `aes-backlog.mjs set`. The release PR writes `Released` in the rows, then runs `aes-backlog.mjs sync`, which copies the stories' status into the column so the file reads right on GitHub.

### Added
- **`.claude/scripts/aes-backlog.mjs`** with four commands: `status [<ID>…]`, `set <ID> <status>`, `sync [--check]` and `merge <base> <ours> <theirs>`.
- **`aes-sync.sh` merges `docs/backlog.md` row by row, keyed by ID.** Changes to different rows, or rows and notes ("- US-001: …") added by both sides at the same place, are not a conflict. Only the same row changed differently on both sides, or a conflict in the text around the tables, is left to the orchestrator.
  - On Akashic_finance #22 (BUG-003 against `dev` with BUG-001 and BUG-002 Ready), git conflicts and `merge` resolves it. The result equals `dev` plus BUG-003's row.

### Compatibility
- Projects that marked both the row and the story read the same; the stories' status is the one in effect.
- A story whose status carries a note ("Accepted (fixed in ST-001)") counts as its first word.
- On aes-todo, the board's counts and the gate's result are the same as before.

### Upgrading
- Run `bash .claude/scripts/aes-update.sh`. Nothing to migrate.

## [2.16.1] — 2026-12-14

### Fixed
- **Skills removed from the repository before upgrading.** In a project that had already removed its third-party skills from the repository before upgrading to 2.16.0, the lock kept checksums in the old format, which counted line endings. No copy matched them, so `aes-doctor` marked every skill (Akashic_finance #4/#6).
  - `aes-skills.sh adopt`, which `aes-update` runs, now takes the copy git last had (the parent of the commit that removed it) and writes its checksum to the lock in the current format.
  - The user copies are not touched. A Windows copy with CRLF line endings matches.
  - In a shallow clone without that history, it says so and leaves the lock as it is.

### Clarified
- **Every skill goes to every harness in use.** Roles load skills on demand: Codex does not open impeccable while it works on the backend, and it does on the front end. Holding a skill back from one harness would only lose it where it is needed.

### Upgrading
- Run `bash .claude/scripts/aes-update.sh`.

## [2.16.0] — 2026-12-14

Third-party skills now live at user level, not in the project's repository.

### Why
Every role works on a git worktree. A skill kept out of git does not reach the roles, and one kept in git fills the repository with every skill installed.

### Changed
- **Where `--vendor` installs.** The installer's `--vendor` (and `AES_VENDOR` in setup-repo and aes-new) installs each skill in the user's folders:
  - `~/.claude/skills/<name>` for Claude Code and the orchestrator; OpenCode reads it too;
  - `~/.agents/skills/<name>` when a role is bound to Codex.

  `docs/aes/skills.lock` stays in git as the record of the approved version (version and checksum; the format does not change). `.gitignore` keeps `/.claude/skills/<name>/` and `/.agents/skills/<name>/` out of git, so a tool that copies them into the project does not bring them back.
- **Existing projects.** On upgrade (`aes-update.sh`), the skills an older AES committed in `.claude/skills/` are copied to the user folders, if they are missing there, and removed from the repository in the update's own PR.
- **06 §6.2.** A third-party skill is pinned by the lock and checked on every machine. It is not copied into the repository; the AES core still is.

### Added
- **`.claude/scripts/aes-skills.sh`** with four commands:
  - `install <folder>…` installs a skill, records it in the lock, and applies its adjustments (impeccable: no telemetry, no update notice, no hook);
  - `sync` copies the locked versions to the folders that lack them, for example after binding a role to Codex;
  - `adopt` moves skills out of the repository;
  - `check`.
- **`aes-doctor.sh` "Third-party skills".** It checks that each skill of the lock is in the folder of each harness that uses it, at the locked version, and that none is still committed.
- **CI.** When impeccable is in the lock but not in the runner, the detector step is skipped with a warning. The verifier's `audit` still covers the interface.

### Known limit
- **One version per machine.** A user folder holds one version of each skill. Two projects that lock different versions of the same skill conflict on one machine, and `aes-doctor` marks the project whose version is not installed.

### Upgrading
1. `bash .claude/scripts/aes-update.sh`. Its PR removes the committed third-party skills, and they stay in your user folders.
2. `bash .claude/scripts/aes-doctor.sh`.
3. If a role uses Codex: `bash .claude/scripts/aes-skills.sh sync`.

## [2.15.1] — 2026-12-14

### Added
- **Reasoning effort in Codex bindings.** A binding can now be `codex[:<model>][@<effort>]`, for example `codex:gpt-6.3-astra@low` for the standard level and `codex:gpt-6.3-astra@high` for the high level. With this, a task's high level can raise the reasoning effort with the same model, change the model, or both.
  - The same syntax works in the task's **Model level:** field, in `aes-codex.sh run … --effort <effort>`, and in `AES_CODEX_EFFORT` (the default when the binding names no effort).
  - The effort reaches Codex as `model_reasoning_effort`, and also when the session is resumed after a red gate.
  - `costs.csv` records it in the model column (`codex:<model>@<effort>`).
  - `aes-doctor.sh` checks it. The values are `minimal`, `low`, `medium`, `high` and `xhigh`; which ones are available depends on the model.

### Upgrading
- Run `bash .claude/scripts/aes-update.sh`. To use it, add `@<effort>` to the Codex bindings in `.claude/aes.env`.

## [2.15.0] — 2026-12-12

Roles can now run in Codex CLI, using the human's ChatGPT plan. Claude stays the orchestrator and the verifier; Codex programs.

### Added
- **Binding `codex` or `codex:<model>`** for the programmer, the mechanic and QA (`AES_BIND_*`, or a task's model level). The verifier stays Claude (06 §12).
- **`.claude/scripts/aes-codex.sh run <role> <branch>`** is the counterpart of `aes-oc.sh`. It does five things:
  1. puts the role's contract in the prompt, because Codex has no agent files;
  2. runs `codex exec` in the role's worktree, without publishing credentials, under Codex's `workspace-write` sandbox. The sandbox covers the worktree, the repository's git directory (to commit), `AES_CODEX_ADD_DIRS`, and network for downloads;
  3. applies the end-of-role gate and resumes the session once (`codex exec resume`);
  4. records tokens in `.aes/costs.csv`, at USD 0 on a plan;
  5. returns the role's report.

  `aes-codex.sh check` shows whether Codex is installed and signed in, and whether it accepts the options used.
- **AES's hooks in Codex.** `.codex/hooks.json` routes Codex's `PreToolUse` for `Bash` and `apply_patch` to `.claude/hooks/codex-guard.sh`. That script translates each call into the format `bash-guard.sh` and `role-guard.sh` already use, reading the edited files from the patch. Codex runs a project's hooks only once they are trusted, so it can skip them without failing. For that reason, every run proves they ran (`.aes/codex-hook-seen`): a role that ran commands or edited files with no hook ends in `hooks-missing`, a failed gate (06 §12 item 10). `.codex/` is a protected path.
- **Setup:** `setup-repo.sh --codex` binds the programmer and the mechanic to Codex, and `aes-new.sh` offers it (option 3). `aes-doctor.sh` checks Codex when a role uses it. `aes-cycle` has `references/codex.md`.

### Not yet tested
- **No run against the real Codex.** It was tested with a stand-in that emits Codex's events: with the hooks seen, the gate passes; without them, the result is `hooks-missing`. Separately, `codex-guard.sh` was run on a real aes-todo worktree: it refuses a patch to the acceptance tests or `.claude/`, and a `git push`, and lets `cargo test` through.
- **The first real use should be a small item.** If the sandbox gets in the way of the build, `AES_CODEX_SANDBOX=danger-full-access` leaves only AES's hooks, as with a Claude Code subagent.

### Upgrading
1. Run `bash .claude/scripts/aes-update.sh`.
2. Install Codex (`npm install -g @openai/codex`) and sign in with `codex login`.
3. Set `AES_BIND_PROGRAMMER="codex"` and `AES_BIND_MECHANIC="codex"` in `.claude/aes.env`.
4. Run `bash .claude/scripts/aes-doctor.sh`.

## [2.14.0] — 2026-12-12

The manual test in 05 §11 covered APIs, web interfaces and CLIs. The verifier's contract named the API, the browser and the CLI. Nothing covered a native desktop app, so a T2/T3 task with a desktop interface had no way to get its manual test.

### Added
- **05 §11 covers desktop apps.** The verifier drives the real, built app through its accessibility tree or its framework's driver, and takes screenshots:
  - **a web view** (Tauri, Electron): WebDriver, with `tauri-driver` on Windows and Linux, or Playwright for Electron;
  - **a native toolkit:** the framework's own harness (egui's `egui_kittest` on AccessKit, Slint's testing backend, Qt Test), or the platform's accessibility API (AT-SPI, UI Automation, macOS Accessibility);
  - **CI on Linux:** `xvfb-run`.
- **The driver is chosen at inception** (`aes-inception` step 9b, in the stack's ADR), and EN-001 proves it with one flow. Until it exists, a desktop task's manual test is `BLOCKED`, as with any task that has no manual test.
- **`AES_UI_DRIVER` in `aes.env`.** `aes-probe.sh ui` runs the project's driver with the same steps (`goto`, `fill`, `click`, `expect`, `shot`…), so the verifier's commands are the same for a desktop app as for the web. The driver runs in the worktree, with or without the servers; when they are running, their addresses are passed in.
- **`aes-stack`'s ecosystem recipes** have a desktop section, and the verifier's contract says how the manual test works for a desktop app.

### Upgrading
`bash .claude/scripts/aes-update.sh`. A web project changes nothing: with no `AES_UI_DRIVER`, `aes-probe.sh ui` drives a browser as before.

## [2.13.0] — 2026-12-11

AES compared with [Karpathy's guidelines for LLM coding](https://github.com/multica-ai/andrej-karpathy-skills), which propose four principles. Three were already enforced, mostly by programs rather than prose:
- **Think before coding:** roles stop with BLOCKED on a design question, and QA lists its assumptions instead of choosing.
- **Simplicity:** per-task production budgets checked by the guard, and no abstractions without a requirement.
- **Goal-driven execution:** acceptance tests in RED first, verification commands, and the verifier.

The fourth, **surgical changes**, was only half there. The guard keeps a role inside its surface, but nothing covered edits inside the surface that the task does not need.

### Added
- **The programmer has two new rules:**
  - **Surgical changes.** Every changed line traces to the task. Inside the surface too, do not reword comments, rename, reformat or "improve" code the task does not need, and follow the file's style. Remove the imports, variables and functions your change left unused; report dead code that was already there instead of deleting it.
  - **Simplicity, made concrete.** No option, flag, parameter or error handling for a case the note does not have. If 200 lines could be 50, write the 50.
- **The mechanic** follows the same surgical rule.
- **The verifier's checklist (item 8)** now looks for drive-by edits and for speculative options.
- **Standard 04 §5** names the rule.

### Not done
- **A guard warning for hunks that only change comments.** Tried on aes-todo's last 12 task PRs, every hunk it found was a legitimate doc comment updated for what the task changed. It would have been noise for the verifier, so the rule stays with the people and roles who can judge it.
- **Installing the guidelines as a skill alongside AES.** Their "if uncertain, ask" does not fit roles that cannot talk to the human: in AES they report BLOCKED to the orchestrator. The useful part is now in the contracts.

## [2.12.2] — 2026-12-11

### Fixed
- **`aes-harness.sh` item 8 found a gap that was not there** (aes-todo REL-001, CH-029). The web's Prettier runs inside `npm run lint` (`eslint . && prettier --check .`), but the check only looked for a formatter's name in `ci/stack.sh`. It now also reads the `package.json` scripts the adapter runs.

## [2.12.1] — 2026-12-11

The closes of US-007, BUG-010 and BUG-012 in aes-todo proposed four fixes to AES's hooks and scripts, and three rules.

### Fixed
- **`bash-guard.sh` refuses a `cd` to a path held in a variable** (BUG-012 P1, FL-BUG-012-1). `cd "$p" && …` into a worktree went through, because only a literal `.aes/worktrees` path was checked. The orchestrator's `cd` to `"$x"`, `$(…)` or `` `…` `` is now refused, with the same message: use `aes-wt.sh run` or `git -C`. A literal `cd`, `git -C "$p"`, and the roles' own `cd` are unaffected.
- **The guard's checks of tests leave out `specs/` and Markdown** (US-007 P7). `specs/` matched `TESTS_RE`, so a design note that quoted `setTimeout(onExpired, 8000)` was a `[timing]` FAIL. The helpers, ports and timing checks now skip plans and notes.
- **The production budget ignores reindentation and renames** (US-007 P5). It now counts with `-w -M40%`. A block that lost a level and a component renamed with many changes had counted 258 lines against 170. A test with a renamed, reindented 40-line file now counts 2 lines instead of 12.
- **`aes-ctx.sh` reads the item at the start of a `qa/` or `spec/` branch** (US-007 P8). Before, `qa/US-007-fix` was taken for an item called "US-007-fix".
- **`aes-update.sh` runs the `.verify` files that read what the update changes**, on the updated tree, before opening its PR (US-007 P6). `EN-001.verify` had turned `dev` red after 2.12.0 merged. Before, the update only warned that they read those files.

### Added
- **Three rules:**
  - The design note looks for two breakages that RED cannot show: a new field in an entity's JSON (grep `toEqual({` on that entity) and a text that is shown and also announced (helpers leave out `[aria-live]`). From US-007 P1.
  - Criteria go to tasks by what their tests assert, not by their title. From US-007 P2.
  - The part of a defect's criterion that already holds is covered by its story's regression. From BUG-012 P2.

### Upgrading
`bash .claude/scripts/aes-update.sh`. CH-027 in aes-todo, the `cd` hook, is now in AES.

## [2.12.0] — 2026-12-10

Three closes in aes-todo before its first release: BUG-009, US-009 and US-027. The technical-amendment auto-merge of 2.11.0 worked for the first time (#132: approved by the flow, merged when green). Their retrospectives proposed six changes to AES. Four are here; two are not, and they are explained below.

### Added
- **`aes-guard.sh --helpers` sees uncommitted work** (US-009 P3). QA delivers without committing, so the local check missed a copied helper that CI then found. Run by hand with a dirty tree, it now compares the working tree, untracked files included, against the merge base. In CI nothing changes.
- **A `qa/` PR runs the regression's verification commands** (US-027 P1). A QA PR moved a shared constant and left `CH-009.verify` red on `dev`, and only the next task's CI saw it. `aes-ctx.sh` now gives `qa/` the same regression as a task.
- **`ci/aes-each-commit.sh`: each commit builds on its own** (US-009 P6, US-027 P2). AES merges with merge commits, so every commit reaches `dev`, and the verifier kept finding commits that did not pass lint or typecheck by themselves. The script runs the adapter's new optional **`stack_quick`** (format, lint, typecheck, comment width; seconds, no tests):
  - `--now` before each commit;
  - over the branch, each commit checked out in place, before the report.

  The programmer and the mechanic run it. The `stack.sh` seed has a commented `stack_quick` and a `quick` command, and `aes-stack` says when to add it. CI does not run it per commit, because that would multiply its time.
- **`.claude/scripts/aes-integrate.sh <ID>`: the item's tasks together** (US-009 P2). Tasks that depend only on the contract run at the same time, and no programmer sees the whole item pass. The script merges `dev` and all of the item's `task/<ID>/*` branches in a temporary worktree and runs `@<ID>` there, before the last task's PR. It exits 3 if the task branches conflict with each other. `aes-cycle` asks for it; US-027 did it by hand and passed at the first try.
- **`aes-design-note` §4 has two new checks:**
  - each line of "what is not done" is compared with the plan's API table (US-009 P1);
  - each state type is compared with the rows of "dynamic behaviour" that show two things at once (US-027 P3).
- **Estimates:** tests at about 1.5 lines per row of the note's case tables (US-027 P4).

### Not done
- **US-009 P4** (a copied helper under another name that builds the same route literal): the guard already catches a copy whose text matches under another name (2.6.3). Matching by route literals would flag every test that calls the same endpoint.
- **US-009 P5** (a script that warns when a note has too many case tables): every note in aes-todo has three tables, including the ones that came out the right size, so a count cannot tell them apart. The rule stays in the design note's review, which now says to check it against the budget.

### Upgrading
`bash .claude/scripts/aes-update.sh`. For `aes-each-commit.sh` to do anything, add `stack_quick` to `ci/stack.sh` and `quick) …` to its dispatch: a `spec/` PR with the `aes-stack` skill.

## [2.11.0] — 2026-12-09

Four closes in aes-todo on the same day (BUG-007, US-008, US-006, US-018), with three items in parallel. None had a FAIL cycle, but there were five BLOCKEDs, four red CI runs, and 6 to 9 human interventions per item. Their retrospectives proposed controls that belong in AES, not in the project. This version adds them.

### Added
- **No role stashes** (BUG-007 P1). The stash stack is shared by every worktree of the repo, so one role's stash could be popped into another role's work. `bash-guard.sh` refuses `git stash` for the programmer, QA and the mechanic, and suggests a commit or a patch file instead.
- **A note without its item is refused when several items are in progress** (BUG-007 P2). Before, it went to `.aes/`, and the first close took it: BUG-007 swallowed two notes from other sessions. `consolidate` also leaves item-less notes alone while another item is in progress.
- **`aes-wt.sh delegate` refuses a task branch whose `specs/<ID>/` is older than `origin/dev`'s** (US-008 P2). An amendment had merged and the branch was not brought up to date, so the programmer read the old `.scope` and returned the same BLOCKED twice. The message says to run `aes-sync.sh <branch>`, which now also works on a task branch that exists only locally.
- **The programmer and QA run the guard before reporting** (US-018 P3, four red runs in #104 and #105):
  - the programmer runs the full guard;
  - QA runs it with `--helpers`.

  A repeated helper or a file outside the surface is cheaper to see locally.
- **QA takes an expected order, normalization or format from the platform's function** (`Intl.Collator`, `Intl.DateTimeFormat`), never writing it by hand (US-018 P1: a wrong order for AC-03 cost an extra PR).
- **The design note has four new rules:**
  - **Shared test code goes in the surface.** A new test file next to others of the same kind puts the suite's shared module in its surface; `aes-guard.sh --helpers` shows what is already shared. This comes from US-008 P1 and US-018 P3.
  - **Check other items' tests before changing a shared piece.** `grep` them for queries that assume today's shape, such as a button without a name (US-006 P3).
  - **Size by layer.** Tests grew to about twice the estimate whenever the note had full case tables (US-006, US-008, US-018). Estimate the CSS and each interface state on their own lines. More than two case tables, or more than one component with loading states, means splitting the work by layer or by component.
  - **Commits that build.** A commit that changes a component's props includes the code that passes them (US-006 P5).
- **Technical amendments can merge without you** (opt-in, `bash .claude/scripts/aes-flow-setup.sh --plan`). A `spec/` PR that changes **only** an item's technical plan (`plan.md`, `TASK-*.md`, `*.scope`) is approved by `aes-flow.yml` (github-actions), and it merges when CI is green. Its review tells you about it. In US-006 these were 3 of your 9 interventions.
  - The story, its criteria, the `.verify` files and the acceptance tests are still yours. If a later commit adds any of them, the flow dismisses its approval and turns auto-merge off.
  - `--plan` does three things: it sets `AES_AUTOMERGE_PLAN=1`, lets GitHub Actions approve PRs, and checks `CODEOWNERS`. The template now leaves those three kinds of file without an owner; an existing project adds three lines itself, because `.github/` is yours. `--no-plan` turns the feature off.
- **`aes-cycle` has four changes:**
  - `aes-items.mjs overlap` runs as soon as the plan's `.scope` files are written (US-006 P1).
  - A split task starts on new branches from `origin/dev`, and nobody rewrites the old branch (US-018 P4).
  - When another item changes what this item's tests use, bring `dev` in and run this item's acceptance tests against the real code before the last task's PR (US-006 P4).
  - The retrospective no longer copies the metrics table, which is already in the record.

### Upgrading
`bash .claude/scripts/aes-update.sh`. For technical amendments without your approval:
1. Add the three lines to the end of `.github/CODEOWNERS` (`/specs/*/plan.md`, `/specs/*/TASK-*.md`, `/specs/*/TASK-*.scope`).
2. Run `bash .claude/scripts/aes-flow-setup.sh --plan`.

## [2.10.0] — 2026-12-09

With several items in flight, aes-todo met conflicts every day: #101 (two closes appended to the same lists) and #105 (two items changed the same test helper). Teams avoid most of them by organizing the work, not by resolving them faster. Two practices from teams are now part of AES.

### Changed
- **One file per item instead of shared lists.** Each item now writes only its own files at close:
  - `docs/records/<ID>.md` is the item's record, with three parts:
    - its findings;
    - its failures, numbered `FL-<ID>-N`, so two closes can no longer both take FL-024;
    - its metrics row.

    `aes-note.sh consolidate` and `aes-metrics.mjs --write` write it.
  - `specs/active/<ID>` is an empty file that puts the item in regression.

  Two items that close at once never touch the same file, so the kind of conflict in #101 cannot happen. Nothing is moved: `docs/harness-findings.md`, `docs/agent-failure-log.md` and `specs/active-stories.txt` keep what they had. The board, `aes-note.sh stats`, `aes-record.sh` and `aes-ctx.sh` (the regression) read the old files and the new ones. `aes-sync.sh` stays as a backup for the old lists and the feature map.

### Added
- **`aes-items.mjs overlap <ID>`** lists the files this item touches, or plans to, that another item in progress is changing. It compares:
  - the open branches' changes against `origin/dev`;
  - the tasks' `.scope` files.

  `docs/` and `specs/` are left out. The command exits 1 if it finds an overlap.
- **`aes-cycle` runs it** before delegating QA, each task and a T0. A file another item is changing goes in the brief as "do not edit it; add a function or a file of your own". If the overlap cannot be avoided, the PR says `Depends on: #N` so it merges after the other one.
  - On a copy of the #105 case (two `qa/` branches that both change `tests/acceptance/support/tasks.ts`), it finds the file before any conflict exists.

### Upgrading
`bash .claude/scripts/aes-update.sh`. Nothing to move: the next close writes `docs/records/<ID>.md` and `specs/active/<ID>`.

## [2.9.3] — 2026-12-09

aes-todo #105 (qa/US-006). Another session merged US-008 into `dev`, and both had changed `readItems` in `tests/acceptance/support/tasks.ts`. That file is QA's, so the conflict had no owner who could act:
- QA could not merge, because the hook blocks `git merge` for every subagent;
- the orchestrator could not write the tests;
- `aes-wt.sh` could not hand QA a half-done merge.

The orchestrator stopped, correctly, and looked for a way around the conflict. With several items in flight, conflicts are normal, so resolving them has to be part of the cycle. Also, since 2.7.4 the orchestrator stopped watching a PR once its CI was green, so after the human approved, nothing moved until the human wrote again.

### Fixed
- **The owner of a conflicting file resolves it.** The programmer, QA and the mechanic may now run exactly `git merge [--no-edit] origin/dev|main` and `git merge --abort` in their worktree, in both `bash-guard.sh` and `opencode.json`. Any other merge and any push are still refused. Their contracts say how:
  1. merge;
  2. resolve their own files, keeping what both sides meant;
  3. run their checks and commit (QA's merge is committed by the orchestrator, like the rest of QA's work);
  4. never push, and never touch another role's file.

  The orchestrator pushes. `aes-sync.sh` lists each file's owner and the exact brief, plus the two-step recipe for a conflict that spans two owners. `aes-cycle` says a conflict is part of the cycle, not a BLOCKED.
- **`aes-ci.sh <n> --merged`** waits past a green CI until the PR merges, for up to 3 hours. `aes-cycle` asks the orchestrator to run it in the background every time it asks for an approval. The cycle then goes on by itself after the merge, as it did before 2.7.4. It exits 1 on red, 4 on a conflict, and 2 if the PR is closed or the wait times out.

### Upgrading
`bash .claude/scripts/aes-update.sh`. `opencode.json` changes too: the three roles gain the base merge.

## [2.9.2] — 2026-12-08

aes-todo #101. US-026 and US-005 closed within minutes of each other. US-005's close branch was opened before US-026's close merged, and its PR was opened after. Both closes had added a row to `specs/active-stories.txt` and to the metrics table of `docs/harness-findings.md`, so the PR was born in conflict.

GitHub runs no workflow on a PR in conflict. It showed "Checks awaiting conflict resolution", and no `dev` push came after it, so `aes-flow.yml` never marked it `aes:conflict`. The orchestrator waited on `aes` and `aes/verifier` with nothing to tell it why.

### Fixed
- **`aes-ci.sh` exits 4 at once when the PR conflicts with its base.** It lists the files and says what to run. Before, it waited up to its hour.
- **`.claude/scripts/aes-sync.sh <branch>`** brings `dev` into a branch, in its worktree, with a merge commit.
  - **When the conflicts are only in lists every item appends to** (`AES_UNION_RE`: `specs/active-stories.txt`, `docs/harness-findings.md`, `docs/feature-map.md`), it keeps both sides' rows, commits and pushes.
  - **Any other conflicting file** undoes the merge and is listed with its owner: docs and specs go to the orchestrator, acceptance tests to QA, and the rest to the programmer or the mechanic.
  - The backlog is never merged this way: two closes that edit one row must not both survive.
- **The close runs `aes-sync.sh` before opening its PR**, and again on exit 4. Task PRs use it on exit 4 too.
- **`aes-probe.sh ui` in Git Bash** (a finding of US-005's verifier):
  - Git Bash turned a step like `/login` into `C:/Program Files/Git/login` before node saw it. The steps now pass untouched, and the script converts its two paths with `cygpath`.
  - `click <text>` clicked a heading with the button's words, because `.or()` takes whatever comes first in the page. It now tries a button, then a link, then any text.

### Upgrading
`bash .claude/scripts/aes-update.sh`. To unblock a close PR that is already in conflict: `bash .claude/scripts/aes-sync.sh spec/<ID>-close`.

## [2.9.1] — 2026-12-08

aes-todo #96 (qa/US-026). The human approved it a few seconds after #95 (qa/US-005) merged. `aes-flow.yml` was bringing #96 up to date with `dev` because both PRs touched the same files. The approval's run tried to turn on auto-merge on the old head, and GitHub refused with "Head branch is out of date". The flow left a comment asking for a manual merge, so the human had to turn auto-merge on by hand.

### Fixed
- **Auto-merge tries again when the branch moves under it.** On "out of date", "was modified" or "head/base branch", `aes-flow.yml` waits 20 s and tries again on the new head, up to five times. Any other error still ends in the comment for the human.
- Note: the second CI run on #96 was not an error. When two open PRs touch the same files, the one still open is updated and tested again on top of the other (2.7.1). Without that run, the merge could break `dev`.

### Upgrading
`bash .claude/scripts/aes-update.sh`. This change is in a workflow, so it goes in the update's second commit, under your identity, like every workflow change.

## [2.9.0] — 2026-12-08

In aes-todo the close reports are useful, but in a stable build the notes and retrospectives mostly say "it went well", and writing them costs model time and money. Recording is now optional. Changing the mode is a tiny change, so it needs no agent either.

### Added
- **`AES_RECORD` in `.claude/aes.env`: `full` (the default) or `lean`** (09 §1).
  - `lean` records by exception. During the cycle it notes only what went wrong (a FAIL cycle, a BLOCKED, a human intervention, a denied action) and the product's decisions.
  - At close it still does what the product needs: the status, the feature map, the decisions in the story, deleting the plan, the deferred defects, and consolidating the notes (a script).
  - The retrospective, the metrics row and the review of the controls' layers are written only for an item where something went wrong.
  - In `lean`, `aes-note.sh finding` does not record a confirmation, a friction or an idea, even if a role calls it.
- **`.claude/scripts/aes-record.sh`**:
  - **With no argument**, it prints the mode, the closes since the last failure, and a suggestion. It suggests `lean` after `AES_RECORD_LEAN_AFTER` (10) closes in a row with no new FL entry, and `full` again when 2 of the last 5 closes added failures. Every close runs it, and the orchestrator passes the suggestion to the human.
  - **`lean` or `full`** changes the mode in one go, with no agent and no model tokens:
    1. a `chore/CH-NNN` T0 with its backlog row;
    2. the agents' app opens the PR, and your own gh approves it;
    3. auto-merge merges it when CI is green, and your checkout pulls dev.

    If CI turns red or 20 minutes pass, it stops and says where.

### Fixed
- **A T0 that touched code could not be done** (aes-todo CH-016). The short path sends a T0 to the mechanic on `chore/CH-NNN-…`, but `role-guard.sh` only let the mechanic write on `task/` branches, and the orchestrator cannot write `src/`. The mechanic may now write on `chore/<ID>-…`:
  - outside protected paths;
  - inside `specs/<ID>/<ID>.scope`, if the orchestrator publishes one. The short path asks for one for a split or a rename across many files.

  The orchestrator still writes only a T0 that touches no code or tests. The mechanic's contract says so.

### Upgrading
`bash .claude/scripts/aes-update.sh` adds `AES_RECORD="full"` to your `aes.env`. When you want to switch: `bash .claude/scripts/aes-record.sh lean`.

## [2.8.1] — 2026-12-08

2.8.0's `aes-harness` had to be remembered: it ran at inception, and after that only when someone asked for an audit. There are many scripts, and a person forgets one. The checks a program can make now run on their own.

### Added
- **`.claude/scripts/aes-harness.sh`** checks the 12 items of the checklist that do not need judgement, and prints one line per item (`ok`, `gap`, `n/a` or `?`):
  - a task's CI time against the budget, with its two slowest steps;
  - the build cache and the browser cache;
  - an acceptance fixture that builds on every start;
  - `workers: 1` and fixed ports;
  - a formatter in `validate.sh` per language;
  - the comment width, when a `.verify` checks the code's text;
  - tests that wait for real time;
  - the files that 5 or more of the last 15 task PRs touched;
  - the last migration's version;
  - the profile's feedback section.
- **It runs on its own** in three places:
  - **every AES upgrade:** `aes-update.sh` runs the new version's checks, and each gap is a point for a person in the update PR;
  - **before every release:** each gap becomes a `CH-NNN` for the next release, which the release PR mentions;
  - **at an item's close, if a task's CI went over the budget:** the close names the gaps.

  The `aes-harness` skill is left for the six items that need judgement, and for turning gaps into chores.

On aes-todo it finds 5 gaps:
- 1: 5 min 33 s, with acceptance taking 174 s;
- 4: `workers: 1` and port 5080;
- 5: no browser cache;
- 8: the web has no formatter check;
- 10: three tests that wait for real time.

### Upgrading
`bash .claude/scripts/aes-update.sh`. The update PR already lists the gaps.

## [2.8.0] — 2026-12-08

aes-todo kept finding the same kind of cost late: a fixed port that kept acceptance on one worker, a convention that only CI checked, a test that depended on time, shared files where every story collided. Each one was fixed in aes-todo with a chore, and a new project would find them all again. This version turns them into a checklist that a new project goes through before its first item.

### Added
- **The `aes-harness` skill.** It is a checklist of 18 items in five groups:
  - CI under the budget;
  - what CI would catch, caught on the role's machine;
  - tests that do not flake;
  - several items at once without collisions;
  - the platform set up before the first PR.

  Each item has the rule, the aes-todo case it comes from, and how to check it. It has two modes:
  - **At inception**, before EN-001's design: each item becomes a rule in the profile's "Feedback speed" section, a piece of EN-001, or "n/a" with a reason. `aes-inception` step 9 calls it.
  - **As an audit of an existing project**: a table of `ok`/`gap`/`n/a` with measurements, and one chore per gap, ordered by what it costs today.
- **`ci/aes-comment-width.sh <max> <paths>`** (AES-owned). No comment line goes past the project's width.
  - Formatters do not wrap comments; rustfmt's `comment_width` is nightly-only.
  - It knows the comment markers of about 30 extensions, and it ignores markers inside strings.
  - The adapter's `stack_validate` calls it, so `validate.sh` catches a long comment on the role's machine.
  - On aes-todo it finds the same lines as its `BUG-005.verify` (31 of 31 at 80 columns).
- `aes-stack` and 05 §13: a rule about the code is a lint rule in the adapter.

### Fixed
- The 2.7.3 time check looked for Rust's `#[cfg(test)]` literally. It now uses `AES_INLINE_TESTS_RE`, like the rest of the guard.

### Upgrading
`bash .claude/scripts/aes-update.sh`, then ask the orchestrator to run `aes-harness` in audit mode. It gives you the table and the chores.

## [2.7.4] — 2026-12-08

aes-todo's BUG-008, on its task PR (#83). The orchestrator waited for CI with `gh pr checks --watch` before delegating the verifier. That command waits for every check, and since 2.7.2 one of them is `aes/verifier`, the verifier's own result, which stays pending until the verifier reports. The other two checks turned green, and the wait never ended.

### Fixed
- **`aes-ci.sh <PR>` waits for a PR's CI and leaves out `aes/verifier`.** It exits 0 when CI is green and 1 when it is red. It prints the commit and the link of each check, which the verifier's delegation needs. If a new commit arrives while it waits, it starts over on that one. `--once` reports the current state without waiting. It reads the checks with REST, under the agents' identity.
- `aes-cycle` uses it in both waits (the specification PR and each task PR), and says not to use `gh pr checks --watch`.
- The verifier's contract says that `aes/verifier` pending is its own result, not a CI check.

### Added
- **Two feedback rules** (05 §13), from BUG-008's retrospective. Both are carried out in each project.
  - **Isolated tests run in parallel**, with one server per worker on a port of its own. In aes-todo the acceptance suite ran on a single worker because of a fixed port, and it took 3 of the 5.5 minutes of the task's CI.
  - **A rule about the code itself goes in the stack adapter's lint**, not only in a `.verify`. A 103-column comment cost a FAIL cycle that `validate.sh` would have caught on the programmer's machine. The short path says so when a defect's `.verify` checks such a rule.

### Upgrading
`bash .claude/scripts/aes-update.sh`. An orchestrator that is waiting right now can be stopped: if `aes` and `flow` are green, it delegates the verifier.

## [2.7.3] — 2026-12-07

aes-todo's BUG-008. A server test set a lock to "now + 0.2 s" and read it in a second query. A slow CI runner read it after the lock had expired, and the test turned red a PR that only changed the backlog. It is the second time in two days that time broke a test: in US-025, the acceptance tests had assumed that installing Playwright's clock stops it.

### Added
- **No test waits for real time** (05 §2.7). Logic that depends on time takes the clock, or "now", as a parameter, and its tests pass a fixed one. The arithmetic goes in a pure function that is tested without a clock. A browser test uses Playwright's clock: `install` sets it, but only `pauseAt` or `setFixedTime` stop it.
- **The guard rejects a new test line that waits for real time.** That is a sleep (Rust, Python, Java, .NET, shell), `waitForTimeout`, a `setTimeout` wait, or a sub-second offset from "now". It also checks Rust's `#[cfg(test)]` modules inside the source files, where BUG-008 was.
  - It runs on `qa/` branches too.
  - Fixtures, helpers and `.verify` scripts are left out, because polling for a server to come up is a wait on purpose.
  - `aes:markers-approved` accepts a wait the human has looked at. `AES_TIMING_RE` replaces the pattern.
- The design note says how a timed piece of logic gets its clock; the contracts of the programmer and QA say the same.
- The 2.7.3 migration lists the tests that already wait for real time. The guard only rejects new ones.

### Upgrading
`bash .claude/scripts/aes-update.sh`.

## [2.7.2] — 2026-12-07

From aes-todo's US-004. Its first task (#73) was merged by hand while the verifier was still working. The verifier then ended in BLOCKED: its manual-test script was refused by the environment's command check, and it tried to get past the check by disguising a field's name.

### Added
- **`aes/verifier` is a required check of `dev` and `main`,** with no bypass. A task merges only with the verifier's PASS, not even by hand.
  - `aes-flow.yml` marks every PR that is not a task as "not a task".
  - When a commit only brought the target in, it carries the earlier PASS over.
  - Otherwise it leaves "pending" until the orchestrator records the verdict.
  - With a merge queue, the group's commit carries the PASS as well.
  - `aes-flow-setup.sh` adds the check to the CI ruleset and marks the PRs that are already open.
  - Only the orchestrator records the verdict: `bash-guard.sh` blocks `aes-verified.sh` and the status API for every role.
- **The verifier's tools for the manual test** (05 §11). Each check is one short command, so no script has to be written:
  - `aes-servers.sh start|stop|status` keeps the servers running between commands, with their own database and their own ports;
  - `aes-probe.sh <METHOD> <path>` makes one API request per command, and `--as <user>` keeps a session between requests;
  - `aes-probe.sh ui goto … fill … click … expect … shot …` runs an interface flow written as words, with the acceptance tests' Playwright. It reports each step, console errors and 5xx responses, and saves screenshots (also of the failing step).
  - Only the verifier and the orchestrator's demo can use them; `bash-guard.sh` blocks the programmer and QA. `settings.json` allows them without a prompt.
- **The verifier's contract:**
  - plainly fake test data;
  - a refused command is BLOCKED, quoted word for word;
  - a command, a field or a value is never reworded or disguised to get past a control.

- **The app needs "Commit statuses: Read and write"** so the orchestrator can record the verifier's PASS (`aes-verified.sh`; in aes-todo #74 it got a 403, and the task could not merge by itself). `aes-flow-setup.sh`, `aes-doctor.sh` and `setup-repo.sh` check it and say how to grant it; `aes-verified.sh` explains a 403; the creation guide lists it. `aes-flow.yml` writes its own statuses with the workflow's token, so they never depend on the app's permissions.

### Changed
- **An unconfigured second review (OCR) no longer comments on every PR.** It is a warning in the CI log. A review that was configured and failed still comments.

### Upgrading
`bash .claude/scripts/aes-update.sh`. Before merging its PR, give the app **Commit statuses: Read and write** (its settings → Permissions → Repository permissions) and accept the change in the installation. After merging, run `bash .claude/scripts/aes-flow-setup.sh` again: it checks the app's permissions, adds `aes/verifier` to the required checks and marks the open PRs.

## [2.7.1] — 2026-12-07

Two things from aes-todo's first day with two orchestrators under 2.7.0. The first: each merge made the other PR fall behind, and GitHub required it to be up to date. Someone had to click "Update branch" and wait for its CI to run again. With N open PRs that is N−1 CI runs in a row: 10 PRs of 5 minutes take 45 minutes to merge. The second: the two orchestrators' acceptance tests took turns for the same ports.

### Changed
- **"Require branches to be up to date before merging" is off.** `aes-flow-setup.sh` turns it off in the existing CI ruleset, and `setup-repo.sh` no longer turns it on.
- **`aes-flow.yml` updates a PR only when it matters.** That is when its own files overlap the files that reached the branch since its merge base, or when both sides touch a shared file (migrations, lockfiles, `ci/stack.sh`; `AES_SHARED_RE` extends the list). A PR with disjoint files keeps its green CI and merges as it is, so N PRs merge in parallel instead of in a row.
- What two disjoint PRs can still break together is caught by `dev`'s own CI, which runs on every merge, with the regression and the audit last (2.6.3). A red `dev` stops everybody (03 §8).
- With a merge queue (an organization's repository), the queue still tests each PR together with the PRs ahead of it, in parallel groups.

### Added
- **Each run with servers gets its own ports** (04 §5, issue #27). The `servers` lock (`aes-lock.sh`) now has slots: `AES_SERVER_SLOTS` runs at once, 2 by default. Each run gets `AES_PORT_<default>`: the default ports for the first run, free ones for the others. The ports were the reason for taking turns, and a private machine has thousands. What stays shared is the machine (builds, browsers), so the number of runs is limited.
  - **The database stays one per run**, as it already was. Sharing one would not work, relational or not: each branch can bring migrations that the other branch's server does not know.
  - **It turns itself on** when the project's acceptance tests read `AES_PORT_`. Until then, one run at a time, as before.
  - **`with-servers.sh` uses the run's ports.** It replaces them in `AES_API_HEALTH`, `AES_WEB_CMD` and `AES_WEB_URL`, and passes `AES_SERVER_ENV` to the servers (`NAME=value`, with `{port:5080}`).
  - **The guard rejects a fixed port** in an added line of `tests/acceptance/`, on `qa/` branches too. QA's contract says how to read the port.
  - **Cookies:** a browser does not separate them by port, so two instances opened by hand in the same browser share their sessions. Playwright's contexts do not.

### Upgrading
`bash .claude/scripts/aes-update.sh`. Then run `bash .claude/scripts/aes-flow-setup.sh` again, which turns off the "up to date" rule. The ports need a `struct:` chore in the project; until it is done, nothing changes. In it:
- QA makes the fixtures and the Playwright configuration read `AES_PORT_<default>`;
- the programmer makes the server's address and the web app's proxy read it;
- the orchestrator adds `AES_SERVER_ENV` to `.claude/aes.env`.

## [2.7.0] — 2026-12-07

The flow of PRs without depending on anyone's memory: the human's approval is the acceptance and merges by itself, open PRs stay up to date, and a merge queue replaces the updating where GitHub offers one. Details in `docs/rfc/RFC-011-aes-2.7.0.md`.

### Added
- **The flow of PRs** (07 §10, `.github/workflows/aes-flow.yml`):
  - A review "Approve" turns on automatic merge, so GitHub merges the PR when `aes` is green and the branch is up to date.
  - Whenever `dev` or `main` moves, the open PRs into it are brought up to date ("Update branch").
  - A PR that conflicts gets `aes:conflict` and a comment listing the files.
  - It merges and updates as the agents' app (`AES_APP_ID`, `AES_APP_PRIVATE_KEY`), because what the workflows' own token does starts no CI. Without the app, it only marks conflicts and says what to do.
- **The merge queue, detected on every run.** `aes-flow.yml` reads the branch's rules, and if the branch has a merge queue it stops updating branches: the queue and the updating never both act. `aes-flow-setup.sh` turns the queue on when the repository belongs to an organization and GitHub's plan allows it. A project that moves to an organization only needs it run again. `aes.yml` also runs on `merge_group`.
- **A task merges only with the verifier's PASS** (06 §8). The orchestrator records it on the commit the verifier checked (`aes-verified.sh`, the status `aes/verifier`). An approval given before it does not merge the task, and the PASS then turns automatic merge on. `aes-queue.mjs` shows such a task as waiting for the verifier.
- **Approvals hold for the changes they saw** (`ci/aes-own-diff.sh`). Bringing `dev` into a PR keeps its review approval and its `aes:*` labels; a new change of the PR's own drops them. GitHub's "dismiss stale approvals" is turned off, because it would drop them on every update.
- **`Depends on: #N`** (or `Depende de: #N`) in a PR's description keeps CI from letting it merge before #N, even when it is approved.
- **The human's queue.** `aes-queue.mjs` lists the open PRs in the order to act on them: conflicts, approvals, red CI, dependencies, then those already merging. The orchestrator shows it at the start of each session. `aes-queue.yml` keeps the issue "AES · queue" up to date every weekday and comments when a PR has waited a day for approval.
- **`aes-flow-setup.sh`** sets all of this up on GitHub. It is run once by an admin; `setup-repo.sh` runs it for new projects. It asks before uploading the app's key.

### Changed
- In app mode, **approving is the acceptance**, not merging (04 §5, `aes-cycle`'s gates). In personal mode, merging still is.
- `aes-cycle` does not merge `dev` into the other open PRs by hand any more: `aes-flow.yml` does it, and the orchestrator resolves the conflicts it marks.

### Upgrading
`bash .claude/scripts/aes-update.sh`. After merging its PR, run `bash .claude/scripts/aes-flow-setup.sh` once in the project.

## [2.6.5] — 2026-12-07

Several orchestrators, with nothing to turn on.

### Changed
- **Several orchestrators are always available** (04 §11). `AES_PARALLEL_ITEMS` is gone, so there is no T0 to turn them on or off. Every session reserves its item (`aes-items.mjs claim`, step 0.2 of `aes-cycle`): with one orchestrator that costs nothing, and the human opens another session whenever an independent item is free.
  - They are sessions the human opens, not orchestrators launched by a master one. In Claude Code a subagent cannot launch subagents, and a master would carry every item's context.
  - `claim` fails if another session has the item, and resumes an item in progress that nobody has reserved (after `/clear`, or the next day).
  - Chore branches count as in progress.
- **Each item keeps its own notes** (`.aes/items/<ID>/`). With several orchestrators, `consolidate <ID>` took every item's rows.
  - `aes-note.sh` takes the item from `AES_ITEM`, the branch, an ID in the first field, or the only reserved item. Without any of those, it warns.
  - `clear <ID>` clears only that item's notes.
  - Notes already in `.aes/` go to the first item that closes.
- The close step brings `dev` in, then releases the reservation and clears the item's notes after the merge.

### Fixed
- `aes-note.sh consolidate` stopped silently when `docs/agent-failure-log.md` had no `FL-` entry yet (a new project).

### Upgrading
`bash .claude/scripts/aes-update.sh`. The migration removes `AES_PARALLEL_ITEMS` from `.claude/aes.env`.

## [2.6.4] — 2026-12-07

The tag `v2.6.3` was first created on 2.6.2's commit, before the release PR was merged. The updater downloaded that tag, installed 2.6.2 again and opened a 2.6.3 PR whose only change was its backlog row. Run again, it stopped on the branch the first run had left.

### Added
- **`scripts/release-aes.sh <version> [--retag]`** publishes a version of AES. It puts the tag on `origin/main` only when that commit is the version (README and CHANGELOG), and creates or updates the release with the CHANGELOG's notes. `--retag` moves a tag that points to the wrong commit.
- **The AES repository's CI checks each version tag:** a `v*` tag on a commit of another version fails, with the command that moves it.

### Fixed
- **The updater checks that the tag holds its version.** If not, it stops at step 3 with the command that fixes the tag. It also refuses a PR whose only change is the backlog row.
- **The download cache is reused only while the tag points to the same commit,** in the updater and in the project's wrapper. A tag moved after a mistake no longer leaves a stale copy.
- **A branch left by an earlier run:**
  - with no open PR, it is deleted on origin and locally, and the update starts over;
  - with an open PR, the updater names that PR.
  
  Before, a local leftover printed `fatal: a branch named … already exists` and the run went on with the wrong branch.

### Upgrading
`bash .claude/scripts/aes-update.sh`.

## [2.6.3] — 2026-12-07

From aes-todo's CH-009, the first item under 2.6.2.

### Fixed
- **A new advisory no longer turns `dev` red, and the audit no longer hides a regression.** On a push to `dev` the dependency audit warns: it blocks only the PR that changes dependency files, the release and `main`. It runs **last**, after the acceptance tests. In aes-todo, a `serde_json` advisory turned `dev` red on five merges in a row and stopped its CI before the regression. The error says which of the three cases it is; before, it said "this PR changes dependencies (or it is a release)" on a push that was neither (07 §5).
- **Repeated test helpers are also found by content.** QA got past the name check by renaming a copy. A new top-level block whose text, with its name blanked and the spacing ignored, matches another test file's block of the same suite is a copy too (blocks of 3 lines or more).
- **`bash-guard.sh` sees inline scripts.** `node -e`, `python -c`, `perl -e`, `ruby -e`, `deno eval` and `pwsh -Command` naming a path the role cannot touch are blocked: files are written with Edit/Write, which the hooks check.
- **"Temporary" is a shortcut only when it qualifies a fix.** "temporary fix", "solución temporal" and "temporalmente" count; "base temporal", "temporary directory" and "contraseña provisional" do not.
- **`aes-wt.sh run` closes the worktree only if it opened it.** One the orchestrator had open stays open.
- **The evidence comment is skipped for an item without acceptance tests of its own** (a chore checked by `.verify`). CH-009 got an empty one.
- **`aes-note.sh` and `aes-metrics.mjs` read `.aes/` from the main checkout**, also from the close's worktree. The metrics row of CH-009 and CH-001 had to be copied by hand, and `aes-cycle` no longer needs `AES_NOTES_DIR`.

### Upgrading
`bash .claude/scripts/aes-update.sh`.

## [2.6.2] — 2026-12-07

From the review of aes-todo's US-003, the first story under 2.6: shorter `qa/` PRs, a faster RED, and everything the human reads in the project's language.

### Added
- **Shared test helpers** (05 §3.2). A helper two test files need lives in its suite's shared module (Playwright: `tests/acceptance/support/`; Rust: `tests/common/`) and is imported.
  - The guard fails a change whose new top-level helper already exists in another test file of the same suite (JS/TS, Rust, Python; `AES_HELPER_RE` replaces the pattern; `aes:markers-approved` lets the human accept it).
  - It runs on task branches and, with `aes-guard.sh --helpers`, on `qa/` branches.
  - In aes-todo, US-003's PRs repeated 7 acceptance helpers and 6 server ones; the 2.6.2 migration counts them and proposes a `struct:` CH.
- **A short wait in RED** (05 §2.2). The RED run sets `AES_EXPECT_TIMEOUT` (3 s in CI; `AES_RED_EXPECT_TIMEOUT` changes it), which `playwright.config` reads. In aes-todo, 3 of the 6 minutes of US-003's `qa/` CI were tests waiting 15 s for a button that did not exist yet. `red-check.mjs` warns, with the line that fixes it, when the config does not read it.
- `aes-note.sh start <ID> <model>`: the start note of an item, in the project's language.

### Changed
- **The project's language for what the human reads** (00 §3). The CI comments (evidence of the criteria, second review) and the types of the notes (`Confirmation` / `Confirmación`…, accepted in either language) follow `AES_LANG`. The tools' logs stay in English.
- The retrospective gives each pattern's control **with its layer**, like the failures', and the line of `aes-note.sh stats` (the close step of `aes-cycle`).
- QA's contract: look for helpers in `support/` before writing one; RED with `AES_EXPECT_TIMEOUT`.

### Upgrading
`bash .claude/scripts/aes-update.sh`. The migration lists what QA does: `playwright.config` reading `AES_EXPECT_TIMEOUT`, and the helpers already repeated (a `struct:` CH).

## [2.6.1] — 2026-12-06

The updater, in projects that do not speak English. Found in the first real run (aes-todo, in Spanish, PR #52).

### Fixed
- **A seed the project translated** (`CLAUDE.md` in aes-todo) could not be merged by lines, and the `fix:` compared it with AES's whole file in English. Now:
  - the version line ("AES 2.5.0") is updated in any language, without a person;
  - the rest of AES's change, and only that, goes to `.aes/update/<version>/<file>.aes-diff` and to the PR's description;
  - with Claude Code on the PATH, an agent applies that change in the file's own language. It works in a temporary folder with only the file and the diff (Read and Edit, no project, no hooks). Its result is accepted only without conflict markers and with the line count the diff implies (±2); otherwise the file is left to a person. `--no-agent` (or `AES_UPDATE_AGENT=0`) turns it off, `AES_UPDATE_MODEL` chooses the model. It is a point for a person in the PR either way: review what it applied.
- **`.claude/aes.env`:** a setting under its Spanish name (`AES_BIND_PROGRAMMER_ALTO`) was not recognised, and its English name was appended as a duplicate. Names in either language are the same setting now.
- **The backlog row** follows the project's rows: how they spell "accepted" (aes-todo writes `Accepted` in a Spanish backlog), the release of the last chore, 1 point, P2, and a title in the project's language and form.
- **What a migration writes goes in the project's language** (migrations receive `AES_LANG`): `docs/feature-map.md` is created in Spanish for a Spanish project.
- **The PR's description** is in the project's language (the points for a person are the updater's own messages, in English).
- **The PR is opened with the agents' identity.** The app's credentials are in `.claude/settings.local.json`, which is not in git, so they were missing in the worktree and the PR was opened under the owner's name, who cannot approve it. It is now opened from the main checkout.
- Git's line-ending warnings on Windows (`LF will be replaced by CRLF`) are no longer printed.

### Upgrading
`bash .claude/scripts/aes-update.sh` (from 2.6.0), or from a copy of AES for an older project. A 2.6.0 update PR still open can be closed and its branch deleted; this one replaces it.

## [2.6.0] — 2026-12-06

Controls that are code, evidence to look at, and autonomy earned with data; plus an updater. Details in `docs/rfc/RFC-010-aes-2.6.0.md`.

### Added
- **Control layers** (09 §2). A correction becomes code before it becomes a rule: architecture or types, lint, script or hook, test, and prose only with a reason. `aes-note.sh failure` requires the layer (`[lint]`, `[type]`, `[arch]`, `[script]`, `[test]`, `[hook]`, `[prose: reason]`), and `aes-note.sh stats` reports the share of deterministic controls. The close step reports it.
- **Level 1 as lint rules** (10 §7): boundaries between layers as forbidden imports and the APIs the project bans, with an error message that names the root fix. Inception writes them (step 11); the verifier drops from its checklist what the linter guarantees and proposes `[lint]` rules. `aes-stack`'s ecosystems reference has the tools per language.
- **Property-based tests** (05 §3.1) for every function that normalizes, validates, parses, serializes or compares. Tools per language in the `aes-stack` reference; the design note, the programmer and the verifier check them.
- **Evidence to look at** (05 §9). On close and specification PRs, CI runs the item's acceptance tests with a trace and publishes the Playwright report (`aes-evidence-<ID>`), with a sticky comment on the PR. It complements reading the code; PRs stay small enough to be read.
- **The feature map** (03 §6, `templates/feature-map.md`): what the user can do, where it lives, the item that delivered it and its regression tests. Created at inception (step 12), updated at each close; QA starts from it.
- **Autonomy earned with evidence** (00 §8). `aes-trust.mjs` computes each T0 streak (merges, reverts, escaped defects). Past `AES_AUTOMERGE_T0_MIN` (20) it recommends automatic merge, and the human turns it on with the repository variable `AES_AUTOMERGE_T0=1`; CI then merges green T0 PRs by itself.
- **The updater**: `scripts/aes-update.sh` (from a copy of AES, one or many projects) and `.claude/scripts/aes-update.sh` (from a project; it downloads AES into `~/.cache/aes/`). Thirteen steps with progress, each ✓, ⚠ (a person, with how) or ✗ (why, and the command that fixes it). It works in a worktree and ends in one T0 PR with its backlog row:
  - AES files, and files AES removed (only if unchanged);
  - the seeds the project adapted: a three-way merge against the seed of the project's version (`.env` files by key); what it cannot merge goes to `.aes/update/<version>/` with the command to finish it;
  - version migrations (`scripts/migrations/<X.Y.Z>.sh`), checks, the workflows in their own commit with the human's identity, labels and the PR via `agent-gh.sh`.
- `install-aes.sh --list-owned`: the files AES owns and its seeds, for the updater.

### Changed
- **The guard counts comments that justify a shortcut as markers** ("workaround", "hack", "for now", "temporary", "until we", "por ahora", "provisional", "parche"…; `AES_JUSTIFY_RE` extends them): they need `aes:markers-approved` like a TODO. The design note and the programmer's contract say so.
- `aes-cycle`'s close step adds the feature map and the control layers; the G1 template mentions the evidence comment.

### Upgrading
`bash scripts/aes-update.sh <project>` from this version (once; from then on, `bash .claude/scripts/aes-update.sh` in the project). Its migration creates `docs/feature-map.md` from the template and lists what a person does: the lint rules for boundaries and banned APIs, and the property-based test tool, in a T0 or at the next design note. Turning on `AES_AUTOMERGE_T0` is a decision, not part of the upgrade.

## [2.5.0] — 2026-12-06

A stack contract that fails closed: AES's controls know no language, and nothing passes green without having been checked. Details in `docs/rfc/RFC-009-aes-2.5.0.md`.

### Added
- **The stack adapter** (05 §14). Two seeds of the project hold the only stack-specific code:
  - `ci/stack.sh`: `ECOSYSTEMS`, `LANGUAGES`, `TOOLS`, one `<eco>_audit` per ecosystem, `stack_validate`;
  - `.github/actions/aes-stack/action.yml`: what CI installs, shared by `aes.yml` and `aes-audit.yml`.

  `ci/validate.sh` and `ci/audit.sh` become aliases to the adapter.
- **`ci/stack-check.sh` and `ci/ecosystems.tsv`** (AES's): what the repository contains (18 package ecosystems, 18 languages) against the adapter. It fails on anything undeclared or not exempted with a reason (`ci/stack.exempt`), on an ecosystem without an audit, and with `--tools`, on a missing tool. It runs in CI after the setup and in `aes-doctor.sh`.
- **The `aes-stack` skill** (core, orchestrator): the contract, its rules and recipes per ecosystem, from Node to assembly.
- 01 §2.3 item 13 (the adapter at inception, proven by EN-001), a DoR item (a new ecosystem or language goes in the adapter first), and the design-note and programmer rules.

### Changed
- `aes.yml`'s STACK section is now three steps: the action, the contract, `ci/stack.sh validate`. `aes-audit.yml` uses the same action and checks the contract.
- The guard and the CI context take the dependency files from `ci/ecosystems.tsv`.

### Upgrading (one T0 per project, with the `aes-stack` skill)
`install-aes.sh <project> --upgrade`, then:
1. Port `ci/validate.sh` into `stack_validate`, the audit into one `<eco>_audit` per ecosystem, and the STACK steps of both workflows into `.github/actions/aes-stack/action.yml`.
2. Replace `ci/validate.sh` and `ci/audit.sh` with their `.aes-new` aliases.
3. Run `bash ci/stack-check.sh --tools` until it is green.
4. Apply `aes.yml.aes-new` and `aes-audit.yml.aes-new` with `aes-workflow.sh`.

Check the `.verify` files the upgrade lists.

## [2.4.1] — 2026-12-06

Feedback from the first 2.4.0 upgrade (aes-todo, CH-003 and CH-004).

### Fixed
- **`ci/audit.sh` (seed).**
  - It no longer audits lockfiles under `.claude/` or `.opencode/`: those are AES's vendored skills, which the project cannot fix.
  - It now excludes a root-level `node_modules/` too.
  - The Rust example audits every tracked `Cargo.lock` (the server may live in a folder).
  - **A missing tool is a failure** with a message, never a silent skip: a green audit that audited nothing is worse than a red one.
- **`aes-audit.yml` (seed):** its STACK section says it needs the same tool installs as `aes.yml`'s (for example `cargo-audit`).
- **`aes-workflow.sh`** recommended merging with squash. It now says merge commit (07 §4), squash only for documentation-only PRs.
- **The T0 lane (04 §10, `short-path.md`).** The PR is opened with `agent-gh.sh`: a PR opened under the owner's name cannot be approved by them, and the merge is the T0's only approval. The owner's own session is only for the workflows' commit.

### Added
- **`install-aes.sh --upgrade` lists the `.verify` checks that read what the upgrade changes.** These are the workflow, `ci/validate.sh`, `ci/audit.sh`, the seeds and any audit line. In aes-todo, `EN-001.verify` asserted the audit line of the STACK section and broke the upgrade PR. CI takes `.verify` files from `dev`, so such a check is updated first, in its own `spec/` PR (`# aes: no-red`), merged to `dev`.

### Upgrading
`install-aes.sh <project> --upgrade`. If you already adapted `ci/audit.sh`, compare it with `ci/audit.sh.aes-new` (the `.claude/` exclusion and the missing-tool failure).

## [2.4.0] — 2026-12-05

Ceremony in proportion to risk. In aes-todo, a six-line lockfile update (CH-002) took about an hour through a story's cycle. Details in `docs/rfc/RFC-008-aes-2.4.0.md`.

### Added
- **T0 maintenance lane** (04 §10): a change with no behaviour is one `chore/<ID>-<slug>` PR with its backlog row; CI is the check and the merge is the acceptance. CI recognises it (kind `maintenance`) and warns if it changes code.
- `ci/audit.sh` (a seed) and `.github/workflows/aes-audit.yml`: the dependency audit blocks a PR only when the PR changes dependencies, a release and pushes. Weekly on `dev`, it opens an issue (07 §5).
- `aes-guard.sh --count <from> <to>`.

### Changed
- **The verifier reads CI's result on the same commit** instead of re-running `validate.sh` and the regression (06 §9). It still re-runs the task's criteria checks and does the manual test when there is behaviour. A hook exception lets it run read-only `gh run view|list` and `gh pr view|checks|diff`.
- Worktrees live in `.aes/worktrees/` (the desktop app denied writing in `.claude/worktrees/`); old ones are still found.
- `aes-base.sh` returns the branch a task was opened from, recorded by `aes-wt.sh`, so the gates compare against it.
- The mechanic validates only the area it touched; the gate runs the full validation.
- Proportionality in T1: a check of a few lines that tests only what must stay true, no acceptance plan without acceptance tests.
- The profile records the orchestrator's model per track (T0/T1 may use the standard one).
- `aes-metrics.mjs` subtracts the tools' time from OpenCode's model time.

### Fixed
- `bash .claude/scripts/agent-gh.sh` was not blocked for subagents (its path did not match the hook's pattern).

### Upgrading
`install-aes.sh <project> --upgrade`. New seeds: `ci/audit.sh` (move the project's audit there and remove it from the STACK section, so it does not block unrelated PRs; first look for checks that read that line, `grep -rnE 'audit' specs/*/*.verify`, and update them in their own `spec/` PR merged to `dev` first: 2.4.1 lists them) and `.github/workflows/aes-audit.yml` (apply both with `aes-workflow.sh`). The `aes.yml` seed changes. Close open worktrees before upgrading, or close them afterwards with `aes-wt.sh close` (they are still found in `.claude/worktrees/`).

## [2.3.1] — 2026-11-29

### Fixed
- **The first release (`dev → main`) ran `main`'s CI scripts**, which can be several versions old: `main` only changes at each release (in aes-todo it still had AES 1.4.0 while `dev` had 2.3.0). In a release, the workflow now takes the scripts from `dev`, which is protected too, so the release is checked with the rules every PR into `dev` already passed.

### Upgrading
`install-aes.sh <project> --upgrade`; the workflow seed changes (`.github/workflows/aes.yml.aes-new`, applied by the human with `aes-workflow.sh`). Apply it before the next release.

## [2.3.0] — 2026-11-29

Integrating without turning `dev` red, and the harness US-002 in aes-todo exposed (7 of its 10 CI runs failed, none because of the code). Details in `docs/rfc/RFC-007-aes-2.3.0.md`.

### Added
- **CI of `qa/<ID>` runs the regression of accepted items** and fails if the story's tests turn it red (03 §8): a replaced assertion is rewritten neutral and the new behaviour goes in the new story's suite.
- **Integration groups** (04 §5, the exception): a branch `task/<ID>/TASK-001+TASK-002` takes the union of surfaces and criteria and the sum of budgets; the guard requires the tasks to be linked by `Depends on:`. `aes-graph.mjs` warns before `Ready` about splits that would need one.
- **Test budget** (`**Test budget:** N`, it only warns) and a **review limit** for the whole PR (`AES_REVIEW_LIMIT`, 800).
- `aes-semgrep.sh`: Semgrep at a fixed version (`AES_SEMGREP_VERSION`) for every role and for CI.
- `aes-wt.sh deps` and `open --deps`: a role's worktree gets its dependencies (`npm ci --prefer-offline`, or `AES_WT_DEPS`).
- Guard check: a new migration that repeats a version fails.
- **Experiments, off by default** (04 §11, `aes-cycle/references/parallel.md`): several QA agents per story (`AES_PARALLEL_QA`) and several orchestrators (`AES_PARALLEL_ITEMS`, `aes-items.mjs` to list and reserve items).

### Changed
- The production budget does not count blank or comment-only lines, and counts inline unit tests as tests (`AES_INLINE_TESTS_RE`, Rust's `#[cfg(test)]` by default).
- `aes:budget-approved` is kept on a new commit that adds at most 10 % of the budget in production (`AES_BUDGET_KEEP`).
- `aes-doctor.sh` **fails** when a mandatory section of the profile is missing, and installs Semgrep; `aes-cycle` treats it as a gate.
- When the note asks for `aes-security-review`, the programmer's report must carry a "Security review" section (`aes-oc.sh` resumes the session once to do it).
- The second review comments on the PR also when it does not run, with the reason.
- `run-verify.sh` runs inside the servers lock locally.
- Rules: compare a stored value with the normalization it was stored with; assert absences after a positive anchor (05 §2.6).

### Fixed
- `aes-wt.sh open` returned a leftover folder (no `.git`) as a worktree on Windows, and `git -C` on it fell back to the main checkout; `close` now removes the folder even when `git worktree remove` fails.
- A hook stops the orchestrator from `cd`-ing into a worktree.
- `aes-note.sh failure` requires its four fields (with three, the control ended up under "Detected by").
- The guard read the Spanish budget field only under a UTF-8 locale.

### Upgrading
`install-aes.sh <project> --upgrade`, then `bash .claude/scripts/aes-doctor.sh`. It now fails if the profile lacks a mandatory section ("Code review (05 §7.1)" is new since 2.2), and it installs Semgrep (Python 3.9+). Then:
- Add `**Test budget:**` to new tasks.
- Put the servers lock in the acceptance package's `test` script.
- Use timestamp versions for new migrations.

The workflow seed changes (`.github/workflows/aes.yml.aes-new`, applied by the human with `aes-workflow.sh`): the regression on `qa/`, integration groups, the budget label's exception, the fixed Semgrep and the new variables.

## [2.2.0] — 2026-11-27

A code review with deterministic scaffolding, and tasks in parallel. Details and trade-offs in `docs/rfc/RFC-006-aes-2.2.0.md`.

### Added
- **Code review scaffolding** (05 §7.1) with [Open Code Review](https://github.com/alibaba/open-code-review) in delegation mode (no model, no network): `aes-ocr.sh rules <scope>` gives the programmer the checklist of its surface before coding; `aes-ocr.sh plan` gives the verifier the file-by-file review plan of the diff. The verifier reports **diff coverage** (08 §4), test files included.
- **The project's review rules** in `.opencodereview/rule.json` (a seed with the level-1 principles; the orchestrator adds the conventions at inception, 01 §2.3 item 12). `.opencodereview/` is a protected path.
- **A second review in CI, optional** (`ci/ocr-review.sh`, `ci/ocr-report.mjs`): Open Code Review in native mode with a model of the project's choice (secret `AES_OCR_TOKEN`, variables `AES_OCR_URL`, `AES_OCR_MODEL`, `AES_OCR_PROTOCOL`, `AES_OCR_EFFORT`). A new critical finding fails CI unless the human dismisses it with `aes:review-dismissed`; High and Medium go to the verifier (02 §9.3). Without the secret it is skipped with a warning.
- **The task graph** (04 §5): `Depends on:` per task (`none`, `TASK-NNN`, `TASK-NNN (contract)`); `aes-graph.mjs` says which tasks start now and checks that the surfaces of parallel tasks are disjoint. `aes-cycle` §3 runs tasks by the graph, with a pipeline (the next task is programmed while the previous one is verified) and an update with `dev` after each merge.
- `aes-lock.sh`: a lock shared by every worktree; `with-servers.sh` and acceptance runs take turns for the ports.
- `aes-doctor.sh` installs and checks Open Code Review, warns without project rules, and warns if the second review's model family (`AES_OCR_CI_FAMILY`) is the programmer's.

### Changed
- 06 §6.2: third-party tools run with **self-updating off** and telemetry off, and the profile states what leaves the machine (Open Code Review's npm launcher updates itself by default).
- The end-of-role gate and `aes-oc.sh` do not blame a role for ports held by the servers lock.
- Templates: task (`Depends on:`), technical plan (dependencies column), verification report (diff coverage, points of attention confirmed or refuted), project profile ("Code review" section, parallel roles).

### Upgrading
`install-aes.sh <project> --upgrade`, then `bash .claude/scripts/aes-doctor.sh` (it installs Open Code Review in `.aes/tools/`). New seeds: `.opencodereview/rule.json` (complete its conventions line). The workflow seed changes (`.github/workflows/aes.yml.aes-new`, applied by the human with `aes-workflow.sh`): the second review step and the `aes:review-dismissed` label. Run `setup-repo.sh` again, or create that label by hand. The second review stays off until you set the secret.

## [2.1.0] — 2026-11-26

The process, cut with the five-step algorithm (question, delete, simplify, accelerate, automate) using US-001's records from aes-todo: 3 h 50 min for a story with 0 FAIL cycles, most of it serial waits, and a 2075-line PR. Details and trade-offs in `docs/rfc/RFC-005-aes-2.1.0.md`.

### Changed
- **One PR per story** for story, decisions, acceptance tests and tasks (`qa/<ID>`); the questions are answered in conversation first (03 §8).
- **QA assumptions by impact:** visible ones go to the human; the orchestrator decides the internal ones and lists them in the PR for veto (03 §5).
- **Merging is the approval** of a verified task: the orchestrator publishes the verifier's report on the PR. `aes:verified` is optional (`AES_REQUIRE_VERIFIED=1`; default `0`) (06 §8).
- **Production budget is a limit** (02 §6): the guard fails above it plus `AES_BUDGET_TOLERANCE` (25 %), here and in the end-of-role gate; `aes:budget-approved` is the exception.
- **Single-layer tasks:** a task can write `none` in its `.criteria` and turn green the technical tests of its design note; the next task turns the criterion green (04 §3).
- **Commit plan:** one commit per criterion or piece, each with its tests, in the task template, the design note, the programmer and the verifier.
- The design note lists the **tests the task obliges to change**, which go into the surface (10 §5, FL-006).
- `aes-cycle` is a short core plus `references/` (OpenCode, T1/T0, release/hotfix); the orchestrator drafts design notes while QA works.
- QA and the programmer run only the criterion they are touching while working (05 §2.2).
- The mechanic no longer consolidates notes at close.
- **Task PRs are merged with a merge commit** (07 §4), so the commit plan reaches `dev` as it was reviewed; specification and close PRs can be squashed.
- **Feedback speed** (05 §13): general principles (build once and reuse, cache, run what you touch, one server per run, parallelize only what is isolated, measure), a feedback budget in the profile, and the project's feedback rules for its stack, written at inception (01 §2.3) and built by EN-001. `aes-cycle` proposes them as a chore in projects started before 2.1.

### Added
- `aes-metrics.mjs`: an item's metrics row from the records (`--ci`, `--write`).
- `aes-note.sh consolidate <ID>`: notes into `docs/harness-findings.md` and FL-NNN entries.
- `red-check.mjs` prints the criterion → test matrix; QA no longer writes it by hand.
- Label `aes:budget-approved` (`setup-repo.sh`).

### Fixed
- A criterion checked only by a verification command can be listed in a `.criteria`: `aes-ctx.sh` and the workflow agree on `<ID>-AC-NN.verify` or `AC-NN.verify` (aes-todo P4).

### Upgrading
`install-aes.sh <project> --upgrade`. Adapted seeds get `.aes-new`: the workflow (`.github/workflows/aes.yml.aes-new`, applied by the human with `aes-workflow.sh`) carries the budget label and the optional verification. Until it is applied, the old workflow keeps requiring `aes:verified`; set the repository variable `AES_REQUIRE_VERIFIED=0` to stop it right away. Run `setup-repo.sh` again, or create the label `aes:budget-approved` by hand.

## [2.0.1] — 2026-11-25

### Fixed
- `aes-doctor.sh`: false "not among the tested versions" warning when `opencode --version` prints `opencode v2.2.7` (the 1.5.2 fix only removed a leading `v`). It now keeps only the version number.
- `build-core.sh --check` failed on a Windows checkout with `core.autocrlf` (CRLF in the working copy); it now ignores CR, and `.gitattributes` keeps text files with LF.

## [2.0.0] — 2026-11-25

AES is now written in English, and a project chooses the language its agents write in. MAJOR because every normative text, template, contract, skill and message changed language, and because the reference implementation's names (rulesets, CODEOWNERS placeholder, task field) changed; projects on 1.x keep working after `install-aes.sh --upgrade`, which keeps their language. The Spanish edition stays at the `v1.6.0` tag.

### Changed
- **Everything in English:** the standard (00–10, section numbers unchanged so references like "02 §9.3" still hold) and `AES-CORE.md`, the 18 templates, the agent contracts, the core skills, the reference's role prompts, `aes-cycle`, the `CLAUDE.md` seed, the READMEs, and the comments, messages and step names of every script, hook, CI script and workflow.
- Reference rulesets are named `ci-branches`, `approval-dev` and `approval-main`; `setup-repo.sh` recognizes the Spanish names of repositories set up before 2.0.0 and renames them instead of duplicating them. The CODEOWNERS placeholder is `@your-user` (`@tu-usuario` still works).
- The task field is `**Model level:** standard / high`; `aes-bind.sh` still reads `**Nivel de modelo:** estándar / alto`, and `AES_BIND_<ROLE>_HIGH` and `_ALTO` are aliases.

### Added
- **Project language, `AES_LANG`** (`en` | `es`, in `.claude/aes.env`; 00 §3, 01 §2.3): the language of stories, plans, design notes, reports, backlog, board and the orchestrator's messages. AES's own text, IDs, labels, commit prefixes, branch names and `PASS`/`FAIL`/`BLOCKED` stay the same in every language.
  - The roles do not read `aes.env`, so every delegation template starts with `Project language: <AES_LANG>`; `aes-oc.sh` puts it in the OpenCode prompt.
  - `install-aes.sh --lang`, `setup-repo.sh --lang`, and a question in `aes-new`. On upgrade, a project without `AES_LANG` keeps the language of its backlog.
  - `aes-inception` asks for it when it is not set.
- **Bilingual readers:** the board, the stabilization gate, `aes-bind.sh` and `aes-oc.sh`'s BLOCKED detection read English and Spanish column names, sections, severities and statuses. A Spanish backlog gives the same board as in 1.6.0.
- The standard records what 1.4–1.6 learned in aes-todo: FAIL attribution in the retrospective (09 §3), a skipped CI step is not a control (05 §7), re-verification scope (05 §11, 06 §4), the decisions the verifier will test in the design note (10 §5), and the environment check in the DoR (08).
- `docs/case-study.md`: EN-001 versus ST-001 in aes-todo, what failed and what each version changed.
- License: CC BY 4.0 for the text and MIT for the code (`LICENSE`); the installer copies it to `docs/aes/`.

### Rule changes made during the translation
These are not translations of 1.6.0's text; each one records what aes-todo showed, and the scripts already behave this way.
- The orchestrator's contract (step 11) and 02 §9.3 agree: a task defect of Medium severity or higher is a FAIL cycle by the standing rule; the human decides the rest. The 1.6.0 contract said only "if the human decides to fix it".
- `Released` counts as closed for the stabilization gate (02 §9.2), as `Accepted` and `Rejected` do; `defect-gate.sh` changed with it.
- A skipped CI step is not a control (05 §7, the SAST case of 1.5.2); re-verification scope (05 §11, 06 §4); finding origin and type (06 §4).
- The human applies workflow changes with their own identity (06 §9), as `aes-workflow.sh` already required.
- New Ready conditions (08): each task's model level is set and approved, and the environment check (`aes-doctor.sh`) passes.
- The design note writes down the decisions the verifier will test: API edges and the interface's dynamic behaviour (10 §5).

### Removed
- `profiles/reference/claude-code-opencode/` (1.1): its CI had fallen behind and OpenCode roles are part of `claude-code-subagents`. It is still at `v1.6.0`.
- `docs/ci/validate.yml`, an old copy of the repository's own workflow.

### Upgrading a 1.x project
1. `./scripts/install-aes.sh <project> --upgrade` from a 2.0.0 copy. It adds `AES_LANG` (the backlog's language) to `.claude/aes.env`, updates the seeds the project had not adapted (the role prompts, usually) and leaves `.aes-new` beside the adapted ones.
2. Review the `.aes-new` files. `.github/workflows/aes.yml.aes-new` only changes comments and step names: the human applies it, if wanted, with `aes-workflow.sh`. The old Spanish workflow keeps working with the 2.0.0 scripts.
3. Nothing in the project's own artifacts (backlog, specs, retrospectives) needs translating.

## [1.6.0] — 2026-11-25

### Añadido
- **Tablero del backlog rediseñado** (`.aes/board.html`), con la skill impeccable y el lenguaje visual de la señalética de aeropuerto. Sigue siendo un solo archivo, sin red ni dependencias. La plantilla está en `.claude/scripts/aes-board.html` y `aes-board.mjs` la rellena.
  - **Letrero «Siguiente».** Muestra qué trabajar ahora y por qué, con la frase exacta para el orquestador y un botón de copiar. Lo que está en curso va primero; con la compuerta cerrada, los defectos; si no, lo que está listo, ordenado por prioridad, release y orden del backlog.
  - **Panel lateral.** La compuerta de estabilización (abierta o cerrada, con los Menores frente al límite) y las demás tareas listas para empezar.
  - **Tablero completo.** Todas las tarjetas siguen a la vista, cada una marcada como lista, en espera de algo concreto, frenada por la compuerta, en curso o hecha. Al pasar o enfocar una tarjeta se iluminan sus requisitos y lo que depende de ella.
  - **Filtros.** Por texto, release, epic y tipo, y «solo listas». Se agrupa por estado, epic o release.
  - **Panel de detalle.** No es modal. Muestra los datos, la frase para el orquestador, la ruta de requisitos pendientes, lo que espera a este elemento, las notas del backlog, las métricas y los enlaces a la especificación y la retrospectiva. Tiene enlace directo: `board.html#d=US-009`.
  - **Pestaña Releases.** Avance por puntos y elementos, en curso, tipos y defectos abiertos.
  - **Pestaña Métricas.** Ciclos FAIL, costo y duración de `docs/harness-findings.md`, y corridas, tokens y USD estimados de `.aes/costs.csv`.
  - **Pestaña Guía.** La nomenclatura en una página: tipos de ID y cómo pedir cada uno, estados, marcas, tracks, severidad y compuerta, prioridad, etiquetas de PR, ramas y nivel de modelo.
  - **Accesibilidad y uso.** Modo claro y oscuro según el sistema, teclado completo (pestañas con flechas, Esc cierra el detalle) y filtros que se recuerdan en el navegador.
- `aes-board.mjs --json` añade la compuerta, el siguiente elemento, los releases, los epics y, por elemento, su frase, si está listo, lo que bloquea, sus notas y sus métricas.

## [1.5.2] — 2026-11-25

Correcciones del lote ST-001 de aes-todo (0 ciclos FAIL; la tabla de comportamiento dinámico de la nota de diseño funcionó a la primera).

### Corregido
- **El SAST (Semgrep) y el detector de interfaz no se ejecutaban nunca** si el proyecto no definía las variables `AES_SAST` y `AES_UI_DETECT`. En las expresiones de GitHub Actions, una variable sin definir vale `null`, y `null != '0'` es falso porque ambos se convierten al número 0. Ahora la condición es `(vars.AES_SAST || '1') != '0'`. Desde 1.3.0, cuando se añadió, ninguna tarea de un proyecto sin esas variables pasó por el SAST.
- `aes-doctor.sh`: quita la `v` de `opencode --version` (`v2.2.7`) antes de compararla con `AES_OC_TESTED`, que daba un aviso falso en cada arranque.
- `aes-wt.sh close`: si la carpeta del worktree no se puede borrar (en Windows, porque una terminal tiene su directorio actual dentro), lo dice con el comando para borrarla. `aes-cycle`: el orquestador no hace `cd` a un worktree.
- `aes-workflow.sh`: si la rama ya se integró (GitHub la borra) o no se indica, y `dev` tiene `docs/ci/*.yml`, crea una rama nueva desde `dev`, aplica el workflow y abre el PR él mismo.

## [1.5.1] — 2026-11-25

### Corregido
- **El tablero del backlog se quedaba viejo.** `aes-board.mjs` solo se ejecutaba al terminar la incepción y al cerrar un elemento, pero el backlog cambia también en el PR de QA (`Ready`), con cada defecto nuevo y en los lotes de estabilización. Ahora `aes-board.mjs --install-hook` instala hooks locales de git (`post-merge`, `post-rewrite`) que lo regeneran tras cada `git pull` en el checkout principal (nunca en los worktrees de los roles), sin dependencias y sin tocar hooks que ya existan. El instalador lo pone, `aes-doctor.sh` avisa si falta en una máquina (los hooks no se versionan) y `aes-cycle` termina con `Tablero: <ruta>` cada vez que el backlog cambió. El script imprime también la URL `file://` del tablero, para abrirlo con un clic.

## [1.5.0] — 2026-11-25

Nivel de modelo por tarea: el binding de un rol deja de ser el mismo para todas sus tareas. Cambio MINOR: una tarea sin el campo nuevo usa el binding de siempre.

### Añadido
- **06 §12.1, nivel de modelo por tarea.** Una tarea puede pedir el nivel `alto`, u otro binding concreto, con motivo: leer entero un contexto muy grande (p. ej. una base de datos heredada), razonar a través de muchas piezas, o dos ciclos FAIL por defectos del código en el nivel estándar. Lo propone el orquestador en la tarea y el humano lo aprueba con las tareas. Si la tarea ve datos reales, el proveedor del nivel debe poder recibirlos o se trabaja con el esquema y una muestra anonimizada.
- Plantilla de tarea: campos «Nivel de modelo» y «Datos que ve el rol». Plantilla de perfil: tabla de niveles.
- **`.claude/scripts/aes-bind.sh <rol> <rama>`:** binding efectivo de una tarea a partir de `AES_BIND_<ROL>_<NIVEL>` en `aes.env`. Acepta `claude:<sonnet|opus|haiku>`: el rol corre como subagente de Claude Code con ese modelo. `aes-oc.sh` lo usa para elegir el modelo; `aes-doctor.sh` comprueba todos los niveles; `aes-oc.sh report` separa el costo por modelo.
- `aes-cycle`: resuelve el binding antes de cada delegación, propone el nivel al escribir las tareas y la subida a `alto` tras el segundo ciclo FAIL por un defecto del código.
- `aes.env` de ejemplo: `AES_BIND_PROGRAMMER_ALTO="claude:sonnet"` y `AES_BIND_VERIFIER_ALTO="claude:opus"`.

### Corregido
- Workflow: el paso «main contenido en dev» tenía unas comillas de más (`fi"`) desde 1.3.0, y la CI de cada push a `dev` fallaba con un error de sintaxis de bash. Los PR no ejecutan ese paso, por eso no se vio antes.

## [1.4.1] — 2026-11-25

Correcciones de la primera prueba real de 1.4.0 (EN-001 de aes-todo: Rust + React en Windows, roles en OpenCode con DeepSeek). Cambio PATCH: corrige la delegación a OpenCode y ajusta reglas que, aplicadas al pie de la letra, hacían gastar ciclos FAIL en detalles. En EN-001, la mayoría de los ciclos y del costo del orquestador vino de esto, no del modelo de los roles: el verificador dio PASS en todas sus corridas, y los ciclos salieron de hallazgos Menores y de huecos de la nota de diseño.

### Corregido
- **`aes-oc.sh`** (FL-001, FL-002, FL-004, FL-005 de aes-todo):
  - sin `--dir` (OpenCode 2.2 ya no lo acepta; el script ya hace `cd` al worktree), y antes de ejecutar comprueba que `opencode run` acepta `--agent`, `--model`, `--format`, `--session` y `--title`;
  - solo analiza las líneas JSON de la salida de OpenCode y ya no corta la salida de jq con `head` (en Windows, `jq | head` fallaba con «writing output failed» y, con `pipefail`, el script salía con 2 sin compuerta ni costo);
  - un evento de error del proveedor (p. ej. 429 del plan gratuito) sale con 4 y lo explica; cualquier fallo del script **después** de que el rol terminó sale con el nuevo código **5** («compuerta pendiente») e imprime el comando para ejecutarla a mano;
  - la fila de `.aes/costs.csv` se registra siempre, también si OpenCode falla (estado `opencode-error`) o si el script falla después (`script-error`);
  - no arranca si hay servidores en `AES_PORTS` (código **6**: la compuerta de fin de rol fallaría, como pasó con los de la demo en el cierre);
  - copia `.aes/*-pending.md` al `.aes/` del worktree: OpenCode no deja leer fuera de él y el mecánico no podía consolidar las notas en el cierre (M1).
- `aes-wt.sh close` borra la carpeta vacía que dejaba en Windows.
- `aes-new`: las rutas que se pegan (llave `.pem`, carpeta del proyecto) se aceptan tal como las copia Windows, con comillas y barras invertidas, y se guardan como `C:/…`. Antes, «Copiar como ruta» hacía que la llave no se encontrara aunque existiera.

### Cambiado
- **02 §9.3, qué hacer con los hallazgos tras un PASS.** El verificador clasifica cada hallazgo por **tipo**: defecto (incumple algo escrito, citando la regla) o hueco de la especificación (nada escrito lo decide). Regla por defecto: un defecto de la tarea Media o mayor es un ciclo FAIL; uno Menor va al backlog salvo que el humano pida corregirlo ahora; un hueco corrige la nota y el catálogo, nunca es un ciclo; un Menor nuevo en una reverificación, fuera de lo que cambió el ciclo, va al backlog. La compuerta de estabilización ya limita cuántos Menores se acumulan. En EN-001, TASK-002 gastó sus 3 ciclos en Menores encadenados (cada arreglo de foco destapaba otro detalle) y aun así terminó con 3 defectos en el backlog.
- **Reverificación acotada:** tras un ciclo FAIL, el verificador repite toda la evidencia automática, pero la prueba manual cubre lo que cambió el ciclo y una pasada breve de regresión (plantilla **V1r** en `aes-cycle`). En EN-001, el verificador fue el 37 % del costo de Claude.
- **Plantilla de nota de diseño:** secciones «Bordes de la API» (405, ruta desconocida y barra final por prefijo, cuerpo de error, qué fallback los cubre) y «Comportamiento dinámico de la interfaz» (foco tras cada transición, regiones vivas, anillo por tipo de elemento, espacio reservado, respuestas que deben cubrir las pruebas). La skill `aes-design-note` las exige.
- **Plantilla del plan técnico:** un criterio que verifica el harness lleva sus cambios en un PR `spec/<ID>-ci` entre `qa/<ID>` y la primera tarea (en el PR de QA harían pasar su propio comando de verificación y la CI rechazaría el RED).
- **Programador:** el presupuesto de diff es un límite (más de un 25 % por encima se justifica en el reporte), no lee `.claude/aes.env` ni sale de su worktree, y lo que la nota no decide lo anota como supuesto, que el orquestador revisa antes de gastar una verificación.
- **CI:** `aes:deps-approved` se conserva en los commits siguientes que no cambian manifiestos ni lockfiles (`aes-guard.sh --deps-changed`). En EN-001 hubo que volver a ponerla 5 veces.
- **`aes-cycle`:** comprueba que la sesión se abrió en la raíz del proyecto; el orquestador edita rutas protegidas con Edit/Write, no por shell (el bash-guard lo bloquea); pide detener los servidores de la demo antes del cierre y `/clear` después; los códigos 5 y 6 de `aes-oc.sh`.
- **06 §12:** versiones probadas del otro harness y comprobación antes de delegar; un plan gratuito o con límite corto no sirve para tareas que compilan.
- `aes-new` recomienda `deepseek/deepseek-flash` (de pago) y deja el modelo gratuito como opción para probar.

### Añadido
- **`.claude/scripts/aes-doctor.sh`:** chequeo del entorno de una vez, antes de delegar: herramientas de AES, permisos de la GitHub App, OpenCode (versión, opciones de `aes-oc.sh`, que cada modelo del binding responde) y el stack con `AES_DOCTOR_CHECKS` en `aes.env`, incluidas compilaciones mínimas (`probe:rust`, `probe:dotnet`, `probe:node`) que detectan un compilador sin enlazador. `aes-cycle` lo ejecuta al arrancar y `aes-inception` añade las comprobaciones en cuanto se elige el stack. En EN-001, Rust y después el enlazador de MSVC se descubrieron por partes, con el programador en BLOCKED.
- **`.claude/scripts/aes-workflow.sh`:** el humano aplica desde su terminal, con su identidad, el workflow que el orquestador preparó en `docs/ci/`. La GitHub App sigue **sin** permiso de Workflows (06 §10): así ningún agente puede cambiar la CI que lo juzga. `aes-doctor.sh` y `setup-repo.sh` avisan si la app lo tiene.
- `gh-app-token.sh --permissions`.

## [1.4.0] — 2026-11-21

Roles en otro harness (el orquestador en Claude Code; QA, programador y mecánico en OpenCode con otro proveedor, como DeepSeek; el verificador en Claude) y proyectos nuevos con un solo script (`aes-new`). Cambio MINOR: con el binding en `claude`, un proyecto funciona como en 1.3.0. Justificación: [`docs/rfc/RFC-004-aes-1.4.0.md`](docs/rfc/RFC-004-aes-1.4.0.md).

Lo que el RFC marca como pendiente se probó con un modelo simulado, un `gh` simulado y remotos locales, pero todavía no con un modelo real, GitHub real ni macOS: el sandbox de la app de tareas es la primera prueba.

### Añadido
- **06 §12, roles en otro harness:** mismo contrato, L1 y L2 equivalentes (o hueco declarado), L3 sin cambios, ejecución sin interfaz que rechaza lo que pediría confirmación, sin credenciales de publicación, costo por delegación con precio de lista y recargo por horario aunque el modelo sea gratis, y registro del proveedor y sus condiciones de datos. El verificador, en otra familia de modelos que el programador.
- **Implementación de referencia:**
  - `opencode.json` con los agentes `programmer`, `mechanic` y `qa`, que cargan el mismo contrato de `.claude/agents/` (`{file:…}`), permisos por rol, skills limitadas al rol, sin red, sin preguntas ni subagentes, y tope de pasos;
  - `.opencode/plugin/aes-guard.js`: L2 que ejecuta los mismos `role-guard.sh` y `bash-guard.sh` y quita credenciales del entorno de la terminal;
  - `.claude/scripts/aes-oc.sh`: delegación (`run <rol> <rama>`) con worktree, compuerta de fin de rol con una reanudación, eventos y sesión en `.aes/runs/`, costo en `.aes/costs.csv`, y `report [<ID>]`. Un vigilante cierra OpenCode si, tras el cierre final del modelo, no llega nada en `AES_OC_IDLE` segundos (se vio a `opencode run` quedarse vivo después de terminar) y aplica `AES_OC_TIMEOUT` sin depender de `timeout`. En Windows, el plugin ejecuta los hooks con el mismo Git Bash que corre el script (`AES_BASH`), no con el `bash` del PATH, que con WSL puede ser otro;
  - binding por rol en `.claude/aes.env` (`AES_BIND_*`, precio de lista y franjas caras); el entorno tiene prioridad para una corrida;
  - `aes-cycle` delega según el binding, comprueba el modelo al arrancar y resume el costo en la retrospectiva.
- `.opencode/` y `opencode.json` son rutas protegidas (hooks, guardián de la CI, CODEOWNERS). El instalador los copia.
- `setup-repo.sh --opencode <proveedor/modelo>` (o `AES_OPENCODE_MODEL` en `app.env`): deja QA, programador y mecánico en OpenCode y comprueba que el modelo responde. Si se ejecuta desde dentro del repo de AES, el proyecto se crea al lado, no adentro.
- **`scripts/aes-new.sh`, proyecto nuevo sin preparación:** se baja a la carpeta del proyecto y se ejecuta ahí (macOS, Linux y Windows con Git Bash). Pregunta si el proyecto va en esa carpeta, el nombre (el de la carpeta), público (por defecto) o privado (comprueba el plan: en Free no hay reglas de rama), identidad de los agentes (GitHub App o modo personal; si falta la app, manda a la sección del README o pide sus datos), harness y modelo de los roles (Claude Code u OpenCode; Codex anunciado) y skills de terceros. Baja AES y las skills a una carpeta temporal, se aparta a `.aes/aes-new.sh` (fuera de git, para retomar si algo falla) y termina con «¿Empiezo ahora?», que abre Claude Code con Opus y arranca la incepción. Fuera del proyecto solo guarda la configuración de la cuenta en `~/.config/aes/`.
- **Modo personal** (`setup-repo.sh --personal`, `AES_IDENTITY=personal`): sin GitHub App, los agentes publican con la sesión de gh del humano; los rulesets exigen PR y CI en verde sin aprobación (GitHub no deja aprobar los propios PR), e integrar es la aprobación del humano. `agent-gh.sh` usa la sesión de gh en ese modo.
- `setup-repo.sh` inicializa el repositorio en una carpeta existente, no aborta si GitHub rechaza los rulesets (repos privados con Free: avisa y sigue), y no falla al reintentar si el commit inicial ya existe.
- `CLAUDE.md` de los proyectos: sin `docs/backlog.md`, lo primero de cualquier sesión es la incepción.
- **macOS:** los scripts que corren en la máquina del usuario funcionan con bash 3.2 y sin herramientas GNU (`timeout` → `gtimeout` o perl; `sha256sum` → `shasum`; `date -d` → jq; `netstat` sin `-o`; sin índices negativos de arrays). Revisado a mano; pendiente de probar en un Mac.
- README: «Empezar un proyecto nuevo», con `aes-new`.
- Plantilla de perfil: proveedor y condiciones de datos por rol, y huecos de control de los roles en otro harness.

### Cambiado
- `profiles/reference/claude-code-opencode/` queda obsoleta (se conserva por el ejemplo de pruebas holdout).

## [1.3.0] — 2026-11-08

Mejoras propuestas por el responsable humano después de los cuatro elementos del sandbox de gastos, antes de un sandbox nuevo (una app de tareas) que empieza por la incepción. Cambio MINOR: los proyectos en 1.2.0 migran creando `dev` y reinstalando con `install-aes.sh --upgrade` (RFC-003, «Migración»). Justificación: [`docs/rfc/RFC-003-aes-1.3.0.md`](docs/rfc/RFC-003-aes-1.3.0.md).

Lo que el RFC y el README de la referencia marcan como «simulación» se probó con repositorios y datos de prueba, pero todavía no en un ciclo real: worktrees por rol, la incepción, impeccable dentro del ciclo, el detector y el SAST en Actions, y `setup-repo.sh` contra GitHub.

### Añadido
- **Ramas `main` y `dev` obligatorias** en todo proyecto (07 §7, principio 19): `main` es lo liberado, `dev` lo integrado y la base de todo el trabajo. Sin variante «solo `main`» ni *feature flags*.
- **Release** `dev → main` como gate humano propio (07 §8): compuerta de estabilización, `main` contenido en `dev`, regresión completa, merge commit, sin periodo mínimo de uso. Estado nuevo `Released` (00 §6). Plantilla `release.md`.
- **Hotfix y back-merge** (07 §9): un defecto de algo liberado, de cualquier severidad, puede corregirse desde `main` si el responsable humano lo decide; después de cada integración en `main`, back-merge a `dev` con merge commit.
- **Checkout propio por rol** (06 §10): el orquestador se queda en `dev` y cada rol trabaja en su propio checkout de la rama de trabajo.
- DoD de hotfix y de release (08 §7–8).
- **Capítulo 10 — Principios de diseño y patrones**: nivel 1 de principios siempre obligatorios en todo código (responsabilidad única, lógica separada de la E/S, dependencias recibidas, acceso a datos agrupado, contratos en las fronteras, errores explícitos, Liskov, interfaces pequeñas, visibilidad mínima, configuración fuera del código), cada uno con su síntoma; nivel 2 de patrones condicionales con «cuándo sí» y «cuándo no»; la prueba de tres condiciones para decidir el nivel (principio 20).
- **Historias atómicas y cortes verticales** (02 §3, principio 21): título obligatorio «Como [usuario], quiero [capacidad], para [beneficio]» (y formatos propios para enablers, defectos y chores); `Requiere:`; una capacidad que se demuestra sola; 8 puntos o más, o más de 3 tareas, obliga a dividir; catálogo de formas de dividir (02 §10); esquema de datos que crece historia a historia; *walking skeleton* como primer enabler.
- **Planificación en dos niveles** (02 §7, 01 §2): backlog completo pero superficial al inicio; criterios, diseño y tareas cuando le toca a cada historia.
- **Historia y plan técnico separados** (03 §1): la historia, en lenguaje de cliente, se conserva; el plan técnico (contrato de interfaz, notas de diseño, tareas) se elimina en el cierre tras consolidar en el catálogo de diseño o un ADR. Plantillas `user-story.md` (reescrita), `technical-plan.md` y `backlog.md`.
- **Backlog como archivo con vistas generadas** (02 §11): formato fijo de columnas; tablero HTML sin servicios y JSON para adaptadores (`aes-board.mjs`).
- **Sin código provisional** (nivel 1, 10 §3): cada pieza en su archivo desde el primer commit; `TODO`, `FIXME` y `HACK` añadidos son marcadores del guardián.
- **Skills** (06 §6.2): tipos técnica, herramienta y flujo; las de flujo no se instalan junto a AES; versión fija, revisión humana y registro en el perfil. **Núcleo propio** en `skills/`: `aes-debugging` (basada en `systematic-debugging` de obra/superpowers, MIT), `aes-security-review` y `aes-design-note`; `scripts/sync-skills.sh` las copia a la referencia.
- **SAST en la CI** (05 §7): hallazgos nuevos de severidad alta fallan la tarea; el resto se registra como defectos. En la referencia, Semgrep con OWASP Top 10 y `nosemgrep`/`NOSONAR` como marcadores del guardián.
- Capítulo 10: «validar en la frontera y convertir» y el modo estricto del compilador pasan al nivel 1; tipos propios del dominio y estados irrepresentables, al nivel 2. Grafos de código (p. ej. Graphify) como fuente de hechos para la nota de diseño, solo con relaciones extraídas; en la referencia, como herramienta opcional en piloto.
- **Orquestador como diseñador senior** en el modelo más capaz disponible (06 §11): escribe una nota de diseño por tarea a partir de hechos (artefactos, catálogo de diseño y resumen estructural), incluido lo que no se hace; el programador no añade patrones fuera de la nota y el verificador revisa el diff contra ella y contra el nivel 1. Plantillas `design-note.md` y `design-catalog.md`; script `aes-outline.sh`.
- **Incepción** (01 §2): antes de escribir código, el orquestador entrevista al responsable del producto por temas (problema y usuarios, lo que el usuario hace, datos y reglas, restricciones, stack, primer release), en bloques de 2 a 5 preguntas concretas con opciones y recomendación, resumiendo después de cada bloque. Regla de parada; lo que no se sabe queda «por definir» o como Spike. Produce brief, backlog completo pero superficial con Epics y releases, arquitectura inicial con diagrama, ADR del stack, perfil y EN-001, en un único PR. Mini-incepción para ideas que no caben en el backlog. Skill del núcleo `aes-inception`.
- **Releases como horizonte de planificación** (02 §12): sin sprints; solo el release en curso está comprometido. Columnas opcionales `Epic` y `Release` en el backlog (02 §11), que lo convierten en mapa de historias; el tablero filtra por release y muestra su avance.
- **Instalador** `scripts/install-aes.sh`: instala, actualiza (`--upgrade`) o comprueba (`--check`) AES en un proyecto desde una versión fija: implementación de referencia, skills del núcleo, DoR/DoD, `AES-CORE.md` y plantillas en `docs/aes/`, versión en `docs/aes/VERSION`. Distingue archivos de AES (se sobrescriben) y semillas del proyecto (se dejan como `.aes-new` si AES las cambió). `--vendor` copia skills de terceros y anota versión y huella en `docs/aes/skills.lock`.
- **Skills de terceros sin consultas de red** (06 §6.2): los avisos de actualización se desactivan; actualizar es un PR. archify registrada como skill de herramienta recomendada para diagramas (en la referencia, `ARCHIFY_UPDATE_CHECK_DISABLED=1`).
- **Interfaz** (01 §2, 05 §7): bloque G de la entrevista (tono, accesibilidad, marca, restricciones visuales); dirección visual elegida por el humano en la incepción, como el stack; detector determinista de interfaz en la CI, que anota hasta que el perfil decida qué reglas bloquean. **impeccable** (Apache-2.0) como skill de terceros recomendada: `PRODUCT.md` desde el brief con una sola ronda de confirmación, dirección visual en su página de decisión con el humano presente, `shape` dentro del refinamiento, comandos por rol (el programador no cambia la dirección visual), `audit` del verificador y `impeccable detect --github` en la CI (`AES_UI_DETECT`).
- 06 §6.2: se aceptan las descargas fijadas y verificadas por huella del propio paquete; las consultas que no se pueden desactivar se registran y solo se usan con el humano presente; ninguna skill deja servidores vivos. El instalador copia `LICENSE`/`NOTICE` de las skills de terceros y deja impeccable sin telemetría, sin avisos de actualización y sin hook.
- **Puesta en marcha de un repositorio con un comando:** `scripts/setup-repo.sh <dueño/repo> [--create private|public] [--dry-run]` usa `gh` para crear y clonar el repo, instalar AES con las skills de terceros de la cuenta, rellenar `CODEOWNERS` y `.claude/settings.local.json`, hacer el commit inicial en `main`, crear `dev` como rama por defecto, fijar los métodos de integración, aplicar los rulesets (`ramas-ci`, `aprobacion-dev`, `aprobacion-main`), crear etiquetas y `AES_APPROVERS`, y dar acceso a la GitHub App. Idempotente. La configuración de la cuenta va en `~/.aes/app.env` (`scripts/aes-app.env.example`). El README de la referencia separa lo que se hace una vez por cuenta de lo que se hace por proyecto, y documenta cada paso para hacerlo a mano.
- Implementación de referencia: `aes-wt.sh` y hooks `WorktreeCreate`/`WorktreeRemove` para que cada subagente trabaje en un worktree de la rama real; `aes-base.sh`; CI en `dev` y `main` con comprobación de rutas, «main contenido en dev», release y back-merge; compuerta en fase `release`; skill con release, hotfix y back-merge.

## [1.2.0] — 2026-11-05

Primera versión con evidencia de agentes reales: cuatro elementos ejecutados en [aes-sandbox-gastos](https://github.com/KeylorBrenes/aes-sandbox-gastos) (EN-001, US-001, CH-001, US-002), con Claude Code como orquestador y subagentes por rol. Cambio MINOR: añade reglas y endurece controles sin romper la estructura. Justificación y evidencia: [`docs/rfc/RFC-002-aes-1.2.0.md`](docs/rfc/RFC-002-aes-1.2.0.md).

### Añadido
- **Compuerta de estabilización** (02 §9, principio 17): todo defecto lleva severidad (Crítica, Alta, Media, Menor). Una historia nueva no pasa a `Ready` con defectos Críticos, Altos o Medios abiertos, ni con más Menores que el límite del perfil; un Crítico detiene todo. Los defectos se corrigen en un **lote de estabilización**, en una sola sesión, sin funcionalidad nueva.
- **Registro de decisiones** por historia (03 §8, principio 18): cada ambigüedad resuelta es una fila `D-NN` con quién, cuándo e impacto. Los **supuestos de QA** se deciden antes de `Ready` (03 §5).
- **Camino corto T0/T1** (04 §10) y DoR propia para T1 (08 §2). **Comandos de verificación** (`.verify`) para criterios que no se prueban con aceptación (05 §12).
- **Tareas por criterio**: cada tarea declara los criterios que deja en verde y la CI ejecuta solo esos más la regresión (04 §2, 05 §12). Qué ejecuta la CI en cada fase (05 §12).
- **Pruebas de caracterización** (05 §2.4), **aislamiento de datos** en las pruebas (05 §2.5) y pruebas inestables como defecto de severidad Alta (05 §6).
- **Criterio de fallo** obligatorio para cada acción que escribe (03 §3) y transiciones que limpian cada estado (04 §2).
- **Acciones denegadas y rodeo por delegación** (06 §6.1), **estado entre roles** (06 §10), **modelo real por rol** en la evidencia (06 §11).
- **Verificación antes de integrar**, exigida en L3; aprobaciones en la CI que validan **quién** aprobó (06 §8).
- **Evidencia en su fuente** (00 §7) y log de la CI como prueba de qué se ejecutó (05 §9).
- Rol opcional **Mecánico** (00 §5, 06 §2) y su contrato.
- **Evidencia del proceso y métricas** por elemento; notas con hora real (09 §6–7).
- Plantillas nuevas: `defect.md`, `stabilization-batch.md`, `harness-findings.md`.
- **Implementación de referencia `claude-code-subagents`**, a partir del sandbox: subagentes, hooks por rol, skill del orquestador, scripts de identidad (GitHub App), notas y servidores, y una CI con guardián, RED con trazabilidad, CI por criterio, comandos de verificación, compuerta de estabilización, aprobaciones validadas e invalidadas tras commits nuevos, y verificación (`aes:verified`) antes de integrar.

### Cambiado
- DoR y DoD reescritas con las reglas nuevas; DoD propia para lotes de estabilización (08).
- RED confirmado exige que **todas** las pruebas se ejecuten, comprobado por herramienta; se define el «RED de arranque» (05 §2.2).
- Presupuesto de diff separado en producción y pruebas (02 §6).
- Un hallazgo tras un `PASS` que el humano manda corregir cuenta como ciclo `FAIL`; una CI que solo espera una aprobación prevista no (04 §9).
- Convenciones que valen para más de una historia suben a un ADR (01 §4); copia local de DoR/DoD en cada proyecto (01 §2).
- Rulesets separados, identidad propia de los agentes y aislamiento del sistema de archivos, ahora en el estándar (06 §9).
- Guardián: las fuentes de paquetes y herramientas cuentan como dependencias; exclusión estrecha del código generado (05 §10).
- Plantillas de historia, tarea, plan de aceptación, informe de verificación y perfil actualizadas; contratos de orquestador, QA, programador, verificador y arquitecto actualizados.

### Pendiente (sigue en el RFC)
- Binding de roles para otro harness (OpenCode o un motor local), aislamiento del sistema de archivos con evidencia, y elección del modelo del orquestador con más datos.

## [1.1.2] — 2026-11-02

Correcciones en la implementación de referencia (`profiles/reference/claude-code-opencode/`), encontradas al ejecutar AES con agentes reales en [aes-sandbox-gastos](https://github.com/KeylorBrenes/aes-sandbox-gastos), historia EN-001. Sin cambios normativos: las reglas que salgan del experimento irán a la 1.2.0 (RFC-002).

### Corregido
- **El hook `protect-paths.sh` no protegía nada en Windows.** Comparaba rutas con `\` contra patrones con `/`, así que las escrituras a `tests/acceptance/` pasaban. Ahora normaliza rutas de Windows (`H:\`, `h:/`, `/h/`) y es insensible a mayúsculas en la unidad.
- **Los hooks se registraban con `$CLAUDE_PROJECT_DIR`**, frágil con rutas de Windows. Ahora se invocan con `bash "$(git rev-parse --show-toplevel)/…"`.
- **El workflow ignoraba las etiquetas de aprobación.** Faltaban los eventos `labeled`/`unlabeled`: poner `aes:deps-approved` no relanzaba la CI, y un re-run repite el evento original, sin la etiqueta.
- **El guardián no trataba las fuentes de paquetes como dependencias.** Un `.npmrc` o un `nuget.config` que apunte a otro registro pasaba sin aprobación. Ahora cuentan como cambio de dependencias: `nuget.config`, `.npmrc`, `.yarnrc(.yml)`, `pip.conf`.
- **Guía de protección de rama:** un solo ruleset con bypass permite fusionar con la CI en rojo, porque el bypass salta todas las reglas. Ahora se indican dos rulesets: `main-ci` sin bypass y `main-aprobacion` con bypass solo para la aprobación.
- **Guía de identidad de los agentes:** GitHub App en lugar de un token *fine-grained* o una cuenta bot. Incluye la nueva ubicación de las llaves (*Credentials → Key pairs*).
- **Windows:** nota sobre Git Bash, finales de línea y el *sandbox* de la terminal (solo en WSL 2).

## [1.1.1] — 2026-11-02

### Corregido
- 06 §9: las credenciales que publican ramas de programador no deben poder modificar workflows; de lo contrario una rama puede editar su propio workflow y saltarse el guardián. Documentado también en la implementación de referencia.
- Workflows de referencia actualizados a `actions/checkout@v7` y `actions/setup-node@v7`.

## [1.1.0] — 2026-11-02

Refinamiento a partir de la experiencia práctica con agentes de código y de las fuentes citadas en `docs/rfc/RFC-001-aes-1.1.0.md`. Cambio MINOR: añade reglas y endurece controles existentes sin romper la estructura.

### Añadido
- **Modelo de controles en capas L1/L2/L3** (06 §9): un control solo cuenta como técnico si el agente no puede esquivarlo desde su entorno; los controles fundamentales deben existir en L3.
- **Tracks proporcionales T0–T3** (02 §8): el proceso se ajusta al tamaño y riesgo del cambio para evitar burocracia en cambios pequeños.
- **Contrato de interfaz** antes de escribir pruebas de aceptación (05 §2.1).
- **RED confirmado**: cada prueba de aceptación nueva debe fallar contra la base por la razón esperada antes de implementar (05 §2.2).
- **Pruebas holdout** inaccesibles al programador; obligatorias en T3 (05 §2.3).
- **Guardián de CI**: superficie de cambio, rutas protegidas, dependencias, pruebas borradas y marcadores de trampa (05 §10).
- **Prueba manual agéntica** por el verificador para T2/T3 (05 §11).
- **Commits estructurales vs. conductuales** (04 §8).
- **Circuit breaker** tras 3 ciclos FAIL e higiene de contexto (04 §9).
- **Revisión humana proporcional** por track (00 §8).
- Principios 13–16: prueba como especificación ejecutable, evidencia ejecutada, proceso proporcional y mejora continua del harness.
- Nuevo capítulo **09 — Mejora continua del harness** y plantilla `templates/agent-failure-log.md`.
- Reglas para instrucciones persistentes (`AGENTS.md`/`CLAUDE.md`) y skills (06 §5.1, §6).
- Implementación de referencia `profiles/reference/claude-code-opencode/` con scripts probados.
- `scripts/build-core.sh` para generar el documento consolidado y `docs/ci/validate.yml`, workflow de validación del propio repositorio (moverlo a `.github/workflows/` para activarlo).

### Cambiado
- Tareas: campos obligatorios de track, superficie de cambio, comandos exactos, pruebas afectadas y presupuesto de diff (04 §2).
- Programador: baseline de pruebas al inicio de cada sesión (04 §4).
- Verificador: re-ejecuta validaciones, ejecuta holdout y vigila las señales de desvío de Kent Beck (06 §4).
- DoR/DoD de historias y tareas actualizadas con los nuevos gates (08).
- Contratos de los cinco agentes y plantillas de tarea, historia, plan de aceptación, informe de verificación y perfil.
- `AES-CORE-1.0.0.md` sustituido por `AES-CORE.md`, generado desde `standard/`.

### Corregido
- El README apuntaba a `profiles/project-profile.template.md`; la plantilla está en `templates/`.

## [1.0.0] — 2026-11-01

Primera versión del Agentic Engineering Standard.

- Define principios y jerarquía de planificación.
- Establece Epics, Historias de Usuario, tareas pequeñas y trazabilidad.
- Adopta Story Points relativos con escala Fibonacci: 1, 2, 3, 5, 8 y 13.
- Establece Definition of Ready y Definition of Done.
- Integra ATDD, TDD, pruebas de integración, E2E y verificación independiente.
- Define límites de permisos y responsabilidades para agentes.
- Introduce gestión de riesgos, cambios, excepciones y aceptación humana.
