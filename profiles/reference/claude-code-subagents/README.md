# Reference implementation — Claude Code with subagents

An implementation of AES 2.26.0 with **Claude Code** as the orchestrator's harness: the main session is the orchestrator (on the most capable model available, because it also decides each task's design) and the `qa`, `programmer`, `mechanic` and `verifier` roles are subagents with their own context, model and permissions, or, according to the binding, they run in **OpenCode** with another provider (section "Roles in OpenCode"). GitHub hosts the repository, the CI and the branch protection.

It comes out of the [aes-sandbox-gastos](https://github.com/KeylorBrenes/aes-sandbox-gastos) experiment, an expense-tracking app in .NET 10 + React where AES was applied with real agents on four items (EN-001, US-001, CH-001, US-002), and was hardened in [aes-todo](https://github.com/KeylorBrenes/aes-todo) (Rust + React). What says "tested" was used there; what says "simulation" was tested with test repositories and data when publishing a version, but not yet in a real cycle.

It is a starting point, not a prescriptive profile. The stack-specific parts (.NET + React) are marked.

**Language.** AES and this implementation are written in English. The project's artifacts (stories, plans, reports, backlog, board) are written in the project language, `AES_LANG` in `.claude/aes.env` (`en` or `es`). The scripts read backlogs, task files and reports in either language.

## Contents

| File | Layer | Function | Status |
|---|---|---|---|
| `.claude/agents/{qa,programmer,mechanic,verifier}.md` | L1 | Subagents: tools, model and contract of each role | Tested |
| `.claude/settings.json` | L1 + L2 | Denials and hook registration | Tested |
| `.claude/hooks/role-guard.sh` | L2 | Edit `PreToolUse`: what each role can write (orchestrator without code; QA only tests, plan and `.verify`; programmer and mechanic only their surface; verifier nothing) | Tested |
| `.claude/hooks/bash-guard.sh`, `commands.py`, `headless.py` | L2 | Terminal `PreToolUse`: obvious writes to forbidden paths; subagents do not publish or switch branches. `commands.py` (2.26.0) reads the line as the simple commands it runs, so each one is judged on its own. `headless.py` (2.26.0) approves, for a role that `aes-claude.sh` runs with nobody to ask, the kinds of command the contracts ask for (`AES_HEADLESS_ALLOW` adds the project's) | `tests/ci/hooks.sh`, and 4048 commands that real roles ran: of the 90 the previous version refused, 78 were false alarms |
| `.claude/scripts/aes-agree.mjs` | — | The instructions and the hooks say the same (2.26.0, 06 §6.1): every command a contract, a skill or `CLAUDE.md` asks for goes through the real hooks as that role. Run by the pre-push, `aes-doctor.sh` and `aes-update.sh` | `tests/ci/agree.sh`; it finds the contradictions of ten released versions |
| `.claude/scripts/aes-adversarial.sh` | — | The three independent passes before RED in one command (2.26.0), without tools or project settings, with their cost recorded | `tests/ci/tools.sh`, and a real run (45 s, 0.10 USD) |
| `.claude/hooks/subagent-gate.sh` | L2 | `SubagentStop`: no role finishes with servers alive; programmer and mechanic, also, with the guard and `ci/validate.sh` green | Tested |
| `.claude/scripts/with-servers.sh` | — | Starts the servers with temporary data, runs a command and always stops them; fails if the port is taken | Tested on Windows and Linux (reading `.claude/aes.env`: simulation) |
| `.claude/scripts/aes-board.mjs`, `aes-board.html` | — | Backlog views from `docs/backlog.md`: a self-contained HTML board (`.aes/board.html`: a "Next" sign with the phrase for the orchestrator, gate, dependencies, releases, metrics and a naming guide) or JSON for an adapter (GitHub Projects, Trello, GitLab) | Tested |
| `.claude/scripts/aes-outline.sh` | — | Structural outline (files and public signatures, without implementations) so the orchestrator decides the design with facts | Simulation |
| `.claude/scripts/aes-map.sh`, `aes-map.mjs` | — | The code map (2.25.0): what a file declares, where a symbol is and who uses it, for every role to read only the lines it needs | Tested with the real Graphify (`tests/ci/map.sh`) |
| `.claude/scripts/aes-lessons.mjs` | — | The learning loop (2.26.0, 09 §3): the patterns behind the failures, whether each control worked, the one decision that waits for you; `check` refuses a close with a failure without cause, pattern or control | `tests/ci/lessons.sh`, and a real close in a copy of Akashic_finance |
| `.claude/scripts/aes-proof.mjs` | — | The proof each kind of change asks for (2.26.0, 05 §11): `needs` lists it for a task, `check` reads the verifier's report. `aes-verified.sh` records no PASS without it | `tests/ci/proof.sh`, 27 merged tasks and a real verifier in that copy |
| `.claude/scripts/aes-measure.py` | — | Before and after (2.26.0): `same` compares what two commits answer, `time` measures them in turns and says whether the difference is more than noise | `tests/ci/measure.sh` |
| `.claude/scripts/aes-features.mjs`, `docs/features/<slug>.md` | — | The living feature map (2.26.0, 03 §6): a card per feature someone drove, with commands that run without a model (`drive`), and which cards are old (`stale`) | `tests/ci/features.sh`, and a real card in that copy |
| `.claude/scripts/aes-learn.mjs`, `.claude/skills/<your-skill>/` | — | The project's own skills (2.26.0, 09 §8): `new`, `tried`, `check`, `list` for the roles. An update of AES never touches them | `tests/ci/learn.sh`, with an upgrade |
| `.claude/scripts/aes-wt.sh` | — | Each role's own checkout (worktrees): `open`, `close`, `run`, `delegate`, `deps`. The main checkout stays on `dev`. Since 2.3 it never returns a leftover folder as a worktree (Windows), and roles' worktrees get their dependencies (`npm ci --prefer-offline`, or `AES_WT_DEPS`) | Tested; the leftover cleanup in a simulation on Linux |
| `.claude/hooks/worktree-create.sh`, `worktree-remove.sh` | L2 | The subagent with `isolation: worktree` works on the real work branch (the one the orchestrator named with `delegate`); with no branch named, it does not start | Tested |
| `.claude/scripts/aes-note.sh` | — | The orchestrator's notes with the real time; `consolidate` moves them into `docs/` at close; `clear` empties them after it | Notes: tested; `consolidate`: simulation |
| `.claude/scripts/aes-metrics.mjs` | — | The item's metrics row from the records (OpenCode runs, costs, CI runs) with what only the human knows passed in; `--write` appends it to `docs/harness-findings.md` | Simulation |
| `.claude/scripts/gh-app-token.sh`, `git-credential-aes-app.sh`, `agent-gh.sh` | L3 | The agents' identity: a GitHub App without the workflows permission | Tested |
| `.claude/scripts/aes-workflow.sh` | L3 | The human runs it: applies on a branch the workflow the orchestrator prepared in `docs/ci/`, with the human's identity | Tested |
| `.claude/scripts/aes-ocr.sh`, `.opencodereview/rule.json` | — | Open Code Review at a fixed version in delegation mode (2.2): `rules` gives the programmer the checklist of its surface before coding; `plan` gives the verifier the file-by-file review plan of the diff, with coverage. The project's rules (level 1 and conventions) are a seed the orchestrator completes at inception | Delegation mode: tested with OCR 1.14.4 on aes-todo |
| `.claude/scripts/aes-graph.mjs` | — | The task graph (2.2): which tasks start now, which wait for a merge, whether the surfaces of the ones that would run together overlap | Simulation |
| `.claude/scripts/aes-semgrep.sh` | — | Semgrep at a fixed version (`AES_SEMGREP_VERSION`) for every role and for CI (2.3): installed once per machine and platform, outside the project (`aes-machine.sh`), by `aes-doctor.sh`; `scan` is the task's scan, as in CI | Installed and run on Linux |
| `.github/workflows/aes-flow.yml` | L3 | **The flow of PRs** (2.7, 07 §10): your review approval turns on automatic merge; whenever `dev` or `main` moves, open PRs into it are brought up to date and conflicts are marked (`aes:conflict`, with the files). With a merge queue (an organization's repository), it detects it on each run and lets the queue do the updating: never both. Needs the app in CI (`AES_APP_ID`, `AES_APP_PRIVATE_KEY`). Since 2.20.0 its logic is `ci/aes-flow.sh` (run from `dev`, tested against a simulated GitHub in AES), it approves a T0 with no behaviour (`AES_AUTOMERGE_T0=1`), builds the train by itself, and sweeps every open PR every hour (a lost event, a failed token, a car nobody took; `AES_FLOW_SWEEP=0` turns the sweep off). | Logic tested locally; first real run in aes-todo |
| `.github/workflows/aes-queue.yml` | L3 | Every weekday, the issue "AES · queue" with the open PRs and what each waits for; a comment (a notification) when one has waited a day for your approval | — |
| `.claude/scripts/aes-queue.mjs` | — | Your queue: conflicts, approvals, red CI, dependencies, merging, in the order to act on them. The orchestrator shows it at the start of each session | Tested with aes-todo's PRs |
| `.claude/scripts/aes-servers.sh` | — | The manual test's servers, kept running between commands (`start [--web]`, `stop`, `status`): own database, own ports, they stop by themselves after 30 minutes (2.7.2) | Tested |
| `.claude/scripts/aes-probe.sh`, `aes-ui.mjs` | — | One check per short command: an API request (`--as <user>` keeps a session, `--json`), or an interface flow as words (`ui goto … fill … click … expect … shot …`, with the acceptance tests' Playwright). The verifier's and the demo's; the programmer and QA cannot use them (`bash-guard.sh`) | Tested: API with a session; a UI flow, a failing step with its screenshot |
| `docs/records/<ID>.md`, `specs/active/<ID>` | — | One file per item (2.10.0): its record (findings, failures `FL-<ID>-N`, metrics row), written at its close by `aes-note.sh consolidate` and `aes-metrics.mjs --write`; and its place in regression. Before, shared lists that two closes at once both edited (aes-todo #101). The board, `aes-note.sh stats`, `aes-record.sh` and `aes-ctx.sh` read the old files and the new ones | Tested (consolidate, stats, overlap) |
| `ci/aes-each-commit.sh` | L3 | Each commit builds on its own: `--now` runs the adapter's `stack_quick` before a commit, and without it every commit of the branch is checked in place (2.12.0) | Tested on aes-todo (a 113-column comment in a middle commit) |
| `.claude/scripts/aes-integrate.sh` | — | An item's task branches merged with dev in a temporary worktree, and `@<ID>` run there, before the last task's PR (2.12.0) | Tested on aes-todo |
| `.claude/scripts/aes-sync.sh` | — | Brings `dev` into a branch: conflicts only in append-only lists (`AES_UNION_RE`) keep both sides' rows and are pushed; any other is listed with its owner and the merge undone (2.9.2) | Tested on aes-todo #101 (two closes at once) |
| `.claude/scripts/aes-codex.sh`, `.claude/hooks/codex-guard.sh`, `.codex/hooks.json` | L2 | Roles in Codex CLI (2.15.0, binding `codex[:<model>]`, on a ChatGPT plan): the same contract in the prompt, Codex's sandbox, AES's hooks through `.codex/hooks.json` (Bash and `apply_patch`), proof that they ran, the end-of-role gate with one resume, tokens in `.aes/costs.csv`. `aes-codex.sh check`; `setup-repo.sh --codex`; `aes-new.sh` option 3 | Tested with a stand-in for `codex` (hooks seen → OK; no hooks → `hooks-missing`); not yet against the real Codex |
| `AGENTS.md`, `.agents/skills/`, `.claude/scripts/aes-claude.sh` | L2 | **Codex as the orchestrator** (2.21.0): `AGENTS.md` sends Codex to `CLAUDE.md`; AES's skills are copied to `.agents/skills/`, where Codex reads them; `codex-guard.sh` with no role guards the orchestrator with the same hooks as Claude Code's main session; the roles bound to Claude run headless with `aes-claude.sh` (`claude -p --agent <role>`, model and effort from the binding, the end-of-role gate with one resume, cost in `.aes/costs.csv`) | `tests/portability` in AES's CI (a stand-in for `claude`); not yet against a real Codex orchestration |
| `.claude/scripts/aes-machine.sh`, `.gitattributes` | — | **What belongs to the machine** (2.21.0): the platform (`windows-x64`, `linux-x64`…), the user's cache where Semgrep and Open Code Review are installed once per platform (not in the project: a disk shared by Windows and Linux mixed them up), the app's key that works on this machine (the path in `settings.local.json` may be the other system's; `~/.aes/<file>` is tried), and `aes-machine.sh setup` for a new machine or the other system: credentials from this machine's `app.env`, the board's hook, the skills, `aes-doctor.sh --fix`. The `.gitattributes` seed fixes LF on every system | `tests/portability` on Linux and Windows in AES's CI |
| `.claude/scripts/aes-backlog.mjs` | L3 | Each item's status in its story file from Ready on, and only `Released` in its backlog row (02 §11, 2.17.0): `status`, `set`, `sync`, and `merge`, the row-by-row merge `aes-sync.sh` uses for `docs/backlog.md`. The board, `aes-items.mjs` and `defect-gate.sh` read the effective status | Akashic_finance #22: BUG-003 with BUG-001/002/004 in parallel, now with no conflict |
| `.claude/scripts/aes-train.sh`, `.claude/scripts/aes-resolve.sh` | L3 | The integration train (07 §10.1, 2.18.0, `AES_TRAIN=1`): approved PRs board and merge into `dev` together, on a `train/<stamp>` branch with one CI (`kind=train`: the cars' acceptance plus the regression). Automatic resolutions: the backlog by rows, the lists, `git rerere`; the rest goes to its owners in one session, and the hook only lets them write those files. `aes-flow.yml` approves a train with only automatic resolutions; `drop <N>` rebuilds without a red car. `aes-resolve.sh` is shared with `aes-sync.sh` | Tested on a local repository with a stand-in for `gh`: 3 cars; the backlog resolved by itself; a code conflict went to its owner; after a rebuild, `rerere` replayed the resolution |
| `.claude/scripts/aes-audit.sh`, `.claude/agents/auditor.md` | L3 | The audit of the whole product (05 §15, 2.19.0): before each release and every `AES_AUDIT_EVERY` items. A deterministic pass over the whole repository: Semgrep, dependencies, jscpd, size, and the adapter's `stack_audit`. Then the read-only auditor role (security, architecture and catalogue, performance, dead code). Its findings go to the backlog as BUG/CH | Tested on aes-todo: the deterministic pass |
| `.claude/scripts/aes-approvals.sh` | — | `AES_APPROVALS` (all or ends, 2.26.0): the mode, what is missing for `ends`, and who approves each open PR; `ends`/`all` changes it in one go through `aes-setting.sh`, with your `gh` and no agent | `tests/ci/approvals.sh` |
| `.claude/scripts/aes-demo.mjs` | — | What happened between the contract and the demo of an item (2.26.0): what merged and who approved it, what the verifiers found and did not check, packages, budgets, decisions and, in a T3, the sensitive code to read | `tests/ci/approvals.sh`; tried on two finished stories of Akashic_finance |
| `ci/aes-deps.mjs` | L3 | Whether a task's dependency changes are the ones you approved in the item's file (2.26.0): `aes-guard.sh` asks it, and then no label is needed | `tests/ci/approvals.sh` |
| `.claude/scripts/aes-record.sh` | — | `AES_RECORD` (full or lean, 2.9.0): the mode, the closes since the last failure and a suggestion; `lean`/`full` changes it in one go (a T0 with no backlog row, the app opens the PR, your gh approves it, auto-merge, pull), with no agent | Tested on aes-todo (status) |
| `ci/aes-vet.mjs` | L3 | Whether each package version that comes in is safe (2.26.0): known vulnerabilities and malicious releases (osv.dev), withdrawn or very recent ones, age and licence (deps.dev), the indirect ones too. `aes-guard.sh` runs it with `AES_APPROVALS="ends"`; `--look <system>:<name>` before choosing one. It sends only public names and versions | `tests/ci/approvals.sh`; run on the 12 tasks of Akashic_finance and Akashic_salud that changed dependencies |
| `.claude/scripts/aes-harness.sh` | — | The `aes-harness` checklist's 12 items a program can check (CI time against the budget and its slowest steps, build and browser caches, fixture, parallel acceptance, formatter, comment width, time in tests, hot files, migrations, the profile). It runs on its own in `aes-update.sh`, before each release and at an over-budget close (2.8.1) | Tested on aes-todo |
| `.claude/scripts/aes-ci.sh` | — | Waits for a PR's CI and says green or red, leaving out `aes/verifier` (2.7.4: `gh pr checks --watch` waits for it, and it is pending until the verifier reports); prints the commit and the links for the verifier. Since 2.22.0 a red job `checks` is red at once, without waiting for the second review | Tested; against a simulated GitHub (AES `tests/ci/`) |
| `.claude/scripts/aes-verified.sh` | — | Publishes the verifier's report on the PR (`--report <file>`, required for a PASS and checked by `aes-proof.mjs`, 2.26.0) and records its PASS (or FAIL) on the task's commit, as the status `aes/verifier`: a task merges only with it, even if you approved it first (07 §10) | — |
| `.claude/scripts/aes-lock.sh` (2.7.1) | — | The `servers` lock now has slots and ports of its own: each run gets `AES_PORT_<default>` (the defaults for the first, free ones for the others) and `AES_SERVER_SLOTS` runs go at once (2 by default). It turns itself on when the acceptance tests read `AES_PORT_`; until then, one run at a time as before. `with-servers.sh` replaces the ports in `AES_API_HEALTH`, `AES_WEB_CMD`, `AES_WEB_URL` and passes `AES_SERVER_ENV` to the servers | Tested: two runs at once with their own ports |
| `.claude/scripts/aes-flow-setup.sh` | — | Sets up the flow on GitHub (run by you, an admin): automatic merge and "Update branch" allowed, approvals that hold while the PR's own changes are the same, the merge queue if the repository is an organization's, the app's key as a secret (it asks) | `--dry-run` on aes-todo |
| `ci/aes-flow.sh` | L3 | The flow's logic (2.20.0), run by `aes-flow.yml` from `dev`: aes/verifier on each head, approval → merge or the train, T0 and technical amendments approved by the flow, branches updated, conflicts marked, the train built and cleaned up, the hourly sweep | 36 scenarios against a simulated GitHub (AES `tests/flow/`) |
| `ci/aes-own-diff.sh` | L3 | Whether a PR's own changes stayed the same between two commits (the automatic merge of the target, or the same patch id against the merge base): bringing `dev` in keeps the approvals, a new change drops them | Tested |
| `.claude/scripts/aes-items.mjs` | — | The backlog items that can be taken now (free, in progress, blocked) and the reservation of each session's item (`claim`, `release`). Always on since 2.6.5: open a second orchestrator whenever an independent item is free | Tested with aes-todo's backlog |
| `.claude/scripts/aes-lock.sh` | — | A lock shared by every worktree (2.2): commands that start servers take turns for the ports; `with-servers.sh` uses it by itself | Tested on Linux |
| `.claude/scripts/aes-bind.sh` | — | A role's effective binding for a task: the "Model level" of its specification (`standard`, `high`, or a concrete binding) resolved with `AES_BIND_<ROLE>_<LEVEL>` from `aes.env` | Simulation |
| `.claude/scripts/aes-doctor.sh` | — | Environment check before delegating: tools, the app's permissions, OpenCode (version, options, that the model answers) and the stack (`AES_DOCTOR_CHECKS`, with minimal builds) | Tested |
| `.claude/scripts/aes-update.sh` | — | **The updater** (2.6): downloads AES at the latest version (or `--to`) and updates the project step by step in a worktree, with a T0 PR: AES files, files AES removed, three-way merge of the seeds you adapted, version migrations, checks, labels. A failed step says why and, when it can, the command that fixes it | Tested from 2.5.0 to 2.6.1 on a copy of aes-todo, in Spanish (`--no-pr`; the agent step with a stand-in for Claude Code). First real run: aes-todo, CH-007 |
| `.claude/scripts/aes-trust.mjs` | — | Earned autonomy (2.6, 00 §8): the track record of merged T0 PRs (reverts, escaped defects, streak) and whether it reaches `AES_AUTOMERGE_T0_MIN`; the decision to turn on automatic merge is yours | Tested with aes-todo's history |
| `.claude/scripts/aes-note.sh` | — | Notes, metrics and observed failures; `failure` requires the control's layer (`[lint]`, `[type]`, `[arch]`, `[script]`, `[test]`, `[hook]` or `[prose: reason]`, 09 §2) and `stats` counts how many controls are deterministic (2.6) | Tested |
| `.claude/skills/aes-cycle/` | — | The orchestrator's procedure: a short core with the templates, and `references/` for OpenCode, T1/T0 and release/hotfix, read only when needed | Tested (T1 and batch paths: simulation) |
| `.claude/skills/aes-{inception,debugging,security-review,design-note}/` | — | AES core skills, copied from `skills/` at the root of the AES repo (not edited here) | Inception and design note: tested |
| `.claude/aes.env` | — | The project language, ports and server commands, role bindings, environment checks | — |
| `ci/aes-guard.sh` | L3 | Guard: protected paths, surface, dependencies, deleted tests, markers (since 2.6 also comments that justify a shortcut: "workaround", "for now", "por ahora"…; `AES_JUSTIFY_RE` extends them), production budget (2.1), since 2.6.2 a new test helper that another test file of the same suite already has, since 2.7.1 a fixed port in the acceptance tests, and since 2.7.3 a new test line that waits for real time (a sleep, `waitForTimeout`, a sub-second offset from "now"; Rust's test modules included). These three also run on `qa/` branches (`--helpers`) | Tested (budget: simulation) |
| `ci/red-check.mjs` | L3 | Confirmed RED (all run and failing), criterion → test traceability and the generated matrix | Tested (matrix: simulation) |
| `ci/aes-ctx.sh` | L3 | What CI runs by branch and target: valid routes to `dev` and `main`, the task's criteria, regression, verification commands, release and back-merge | Per criterion: tested; the rest: simulation |
| `ci/defect-gate.sh` | L3 | Stabilization gate: reads the defects' severity from the target branch's backlog; `release` phase to release | Tested |
| `ci/aes-images.sh`, `.github/workflows/aes-images.yml` | — | CI's own copies in ghcr.io of the images of `ci/aes-images.txt` (2.26.0): `aes.yml` pulls the copy, or else the source or a mirror of it, so the limits of the public registries do not stop it; `missing` lists the images the project uses and the list lacks | `tests/ci/images.sh` |
| `ci/run-verify.sh` | L3 | Verification commands: RED in the specification, green in tasks, close and regression | Simulation |
| `ci/label-approver.sh` | L3 | Who put on each approval label (not the agents' identity) | Simulation |
| The workflow's SAST step | L3 | Semgrep with OWASP rules on what each task adds: `ERROR` fails the task; the rest is recorded as defects | `--baseline-commit` (only new findings) and `--error` by severity: tested with Semgrep 1.184 locally; the workflow step, in simulation |
| `.claude/scripts/aes-review.mjs` | L3 | Required incremental OpenCode review, with a per-commit check before verifier PASS | `tests/ci/local-review.sh` |
| `ci/aes-comment-width.sh` | L3 | No comment line past the project's width (formatters do not wrap comments). The adapter's `stack_validate` calls it, so `validate.sh` catches it locally (2.8.0) | Tested on aes-todo (same result as its BUG-005.verify) |
| `ci/stack.sh`, `.github/actions/aes-stack/`, `ci/stack.exempt` | — | **The stack adapter** (2.5, the project's seeds): the only place that knows the stack. Declares ecosystems, languages and tools; one audit per ecosystem; `stack_validate`. Both workflows use the same action. Written at inception with the `aes-stack` skill | Tested on aes-todo (npm + cargo) |
| `ci/stack-check.sh`, `ci/ecosystems.tsv` | L3 | The stack contract (2.5): what the repository contains (18 package ecosystems, 18 languages) against the adapter; fails closed on anything undeclared, an ecosystem without audit or a missing tool | Tested on aes-todo, including a new language mid-project and an exemption |
| `ci/audit.sh`, `.github/workflows/aes-audit.yml` | L3 | The project's dependency audit (2.4, a seed to adapt): it blocks a PR only when the PR changes dependencies, and a release; weekly on `dev`, it opens an issue | Simulation |
| `ci/validate.sh` | — | The stack's validations (.NET + React example) | Tested |
| `.github/workflows/aes.yml` | L3 | A single required check, `aes`, on `dev` and `main` with all of the above, plus "main contained in dev"; scripts always from the target branch. Since 2.22.0 three jobs: `checks` (cheapest first: the stack's declarations before its setup), `second review` at the same time, and `aes`, the gate that is green only if both are. Since 2.26.0, `seen` comes first when only the PR's description or its labels change: a commit already green keeps its result, and `checks` does not run again. Since 2.6: the evidence of the item's criteria (Playwright report with traces and screenshots, an artifact and a PR comment) and, if you earned it, the automatic merge of T0 | Used in aes-todo; release and back-merge paths: simulation |
| `.github/CODEOWNERS` | L3 | Your approval for protected paths | Tested |
| `CLAUDE.md` | — | An example of brief persistent instructions | — |
| `opencode.json`, `.opencode/plugin/aes-guard.js`, `.claude/scripts/aes-oc.sh` | L1, L2 | Roles in OpenCode (binding in `.claude/aes.env`): agents with the same contract, permissions, a plugin that runs the same hooks, delegation with a gate and cost recording | Tested with DeepSeek |

## Getting started

There are two parts: what is done **once per GitHub account** (by hand, a few minutes) and what is done **in each project** (one command).

### Once per account

#### 1. Tools

| Tool | What for |
|---|---|
| git | Everything |
| bash, openssl, curl | AES hooks and scripts; the app's token. On Windows they come with Git for Windows (Git Bash) |
| [gh](https://cli.github.com) | `setup-repo.sh` and the agents' PRs |
| jq | AES hooks and `setup-repo.sh` |
| Node.js LTS | The board (`aes-board.mjs`), archify and the acceptance tests |

**Windows** (PowerShell; afterwards, close and reopen Git Bash so it picks up the new PATH):

```powershell
winget install --id Git.Git -e
winget install --id GitHub.cli -e
winget install --id jqlang.jq -e
winget install --id OpenJS.NodeJS.LTS -e
```

Always use **Git Bash** for the AES scripts: Claude Code runs the hooks with it.

**Linux:**

```bash
# Fedora
sudo dnf install git gh jq nodejs openssl curl
# Debian / Ubuntu (gh, from the official repository: https://github.com/cli/cli/blob/trunk/docs/install_linux.md)
sudo apt install git jq nodejs npm openssl curl
```

**Check:** `git --version && gh --version && jq --version && node --version && openssl version`

**gh session** with the permissions `setup-repo.sh` needs:

```bash
gh auth login                 # GitHub.com → HTTPS → sign in with the browser
gh auth refresh -s workflow   # permission to push the CI workflow
gh auth status                # "Token scopes" must include repo and workflow
```

#### 2. The agents' GitHub App

The agents publish branches and open PRs with the identity of a GitHub App, not yours. The app **has no *Workflows* permission**: that way no agent can edit the CI to get past the guard, and their PRs appear as `<slug>[bot]`, which you approve. It is created once and serves all your projects.

1. On GitHub: your picture → ***Settings → Developer settings → GitHub Apps → New GitHub App***.
2. **Name:** one that is unique on GitHub, for example `aes-agent-<your-user>`. The *slug* (the name in lowercase and with hyphens) appears in the app's URL, `github.com/apps/<slug>`.
3. **Homepage URL:** any, for example your profile's URL.
4. **Webhook:** uncheck *Active*. AES does not use it.
5. **Permissions → Repository permissions:**
   - *Contents*: **Read and write**;
   - *Pull requests*: **Read and write**;
   - *Commit statuses*: **Read and write** (2.7: the orchestrator records the verifier's PASS on the task's commit, `aes-verified.sh`; without it no task merges by itself);
   - *Metadata*: Read-only (GitHub sets it by itself);
   - **nothing else**. In particular, *Workflows* stays at *No access*. No account or organization permissions.
     When an item needs to change a workflow (since 2.5 the stack is not in the workflows but in `ci/stack.sh` and `.github/actions/aes-stack`, which need no such permission), the orchestrator leaves the new file in `docs/ci/` on a branch and you apply it from your terminal with `bash .claude/scripts/aes-workflow.sh <branch>`: it shows the diff, commits with your identity and publishes it. If you gave the app *Workflows*, `aes-doctor.sh` and `setup-repo.sh` warn about it.
6. **Where can this GitHub App be installed?** *Only on this account*. Press ***Create GitHub App***.
7. On the app's *General* page, note the **App ID**.
8. **Private key:** ***Credentials → Key pairs → New key*** (in the older interface, *Private keys → Generate a private key*). A `.pem` is downloaded. Move it out of any repository:
   - Windows: `C:/Users/<you>/.config/aes/aes-agent.pem`;
   - macOS and Linux: `~/.config/aes/aes-agent.pem`, with `chmod 600`.

   Never push it to git or paste it into a chat. If it leaks, revoke it on that same screen and generate another one.
9. **Install the app:** side menu ***Install App*** → your account → ***Only select repositories***. Choose any one (for example, the sandbox); `setup-repo.sh` adds each new project. The **Installation ID** is the number at the end of the installation's URL: `github.com/settings/installations/<id>`.
10. **The app's data:** `aes-new` asks you for it the first time and stores it in `~/.config/aes/app.env`. By hand: copy it from `scripts/aes-app.env.example` in the AES repo and fill in `AES_APP_ID`, `AES_APP_INSTALLATION_ID`, `AES_APP_PRIVATE_KEY` (path with `/`) and `AES_BOT_SLUG`. The script looks up the bot user's ID (`gh api "users/<slug>%5Bbot%5D" --jq .id`).

Do not use a bot account or a *fine-grained* personal token: new accounts can be suspended by GitHub's anti-abuse systems, and *fine-grained* tokens cannot access repos of another personal account.

#### 3. Third-party skills (optional)

`aes-new` offers them and downloads them by itself, at their latest published version. For `setup-repo.sh`, clone them at a fixed version, for example in `~/.config/aes/skills/`, and add their folders to `AES_VENDOR` in `app.env`:

```bash
mkdir -p ~/.config/aes/skills && cd ~/.config/aes/skills
git clone https://github.com/tt-a1i/archify.git && git -C archify checkout <tag>
git clone https://github.com/pbakaus/impeccable.git && git -C impeccable checkout <tag>
# in app.env:
# AES_VENDOR="~/.config/aes/skills/archify/archify;~/.config/aes/skills/impeccable/.claude/skills/impeccable"
```

**Where they go (2.16.0).** At user level, not in the repository:
- `~/.claude/skills/<name>` for Claude Code, the orchestrator and Claude roles. OpenCode reads it too.
- `~/.agents/skills/<name>` for Codex CLI, only when a role is bound to `codex`.

Every role works on a git worktree. A skill left out of git would not reach the roles, and one kept in git fills the repository with every skill installed. The user folders reach every worktree and every harness. `docs/aes/skills.lock` stays in git: it pins the version the project approved (version and checksum).

**The script** is `.claude/scripts/aes-skills.sh`:

| Command | What it does |
|---|---|
| `install <folder>` | Installs a skill and records it in the lock. |
| `sync` | Copies the locked versions to the folders that lack them, for example after binding a role to Codex. |
| `adopt` | Moves skills an older AES committed into `.claude/skills/` out of the repository, and brings a lock checksum in the old format to the current one, using the copy git last had (2.16.1). `aes-update` does this on its own. |
| `check` | Says whether each skill is installed at the locked version. `aes-doctor.sh` runs it. |

**To update a skill,** change its version in its folder and run `bash .claude/scripts/aes-skills.sh install <folder>`, in a PR that changes the lock. In another project with that skill at an older lock, `aes-doctor` marks it until that project approves the same version.

**Every skill goes to every harness in use.** A role loads a skill only when its work needs it: Codex does not open impeccable while it works on the backend, and it does on the front end.

**In CI,** the runner has no third-party skills, so the impeccable detector is skipped with a warning. The verifier's `audit` still covers the interface.

To update AES itself, see the section "Updating AES".

### Each new project

The simplest way is `aes-new` (the main AES README, "Start a new project"): you download it into the project's folder, it asks in the terminal and calls `setup-repo.sh`. Without the GitHub App, use personal mode (`--personal`). Without questions, from a copy of AES at the version (tag) you want to use:

```bash
./scripts/setup-repo.sh <your-user>/<repo> --create private --lang en   # or public; without --create if it already exists
# with roles in OpenCode: --opencode deepseek/deepseek-flash (or AES_OPENCODE_MODEL in app.env)
```

When it finishes, open Claude Code in the project's folder with the most capable model (`/model opus`) and ask to start the project: the orchestrator uses the `aes-inception` skill (interview, backlog with releases, architecture, stack ADR, visual direction and EN-001, in a PR into `dev` that you approve). Then, EN-001 with `aes-cycle`.

- `--dry-run` shows what it would do without changing anything.
- It can be repeated: each step checks first and is skipped if it is already done. If something failed halfway (for example, the app without access), you fix it and run it again.
- In **private** repos, rulesets need GitHub Pro or Team. With GitHub Free, use a public repo.
- The stack-dependent seeds (`.claude/aes.env`, `ci/validate.sh`, the workflow's `STACK` section) are adapted in EN-001.

### What the script does, step by step

It is also the manual for doing it by hand.

1. **Checks** git, gh (with `repo` and `workflow`), jq and `~/.config/aes/app.env` (except in personal mode).
2. **Creates and clones** the repository.
3. **Installs AES** with `./scripts/install-aes.sh <folder> --vendor <skill>…`. It copies these files, the core skills, the DoR/DoD, `AES-CORE.md`, the templates and the license in `docs/aes/`, creates `specs/active/` (one empty file per item in regression, 2.10.0) and adds `.aes/`, `.claude/settings.local.json` and `.claude/worktrees/` to `.gitignore`. It sets `AES_LANG` in `.claude/aes.env`.
   - The **AES files** (hooks, scripts, core skills, CI scripts, `docs/aes/`) are not edited in the project: `--upgrade` overwrites them and `--check` checks that they match the version.
   - The **seed files** (subagents, `settings.json`, `aes.env`, the workflow, `CODEOWNERS`, `ci/validate.sh`, `CLAUDE.md`) belong to the project. When upgrading, if AES changed a seed the project had adapted, the new one is left beside it as `<file>.aes-new` for you to compare.
4. **Fills in** `CODEOWNERS` with your user and creates `.claude/settings.local.json` (the app's credentials and commit authorship as `<slug>[bot]`; it does not go to git). Manual check of the token: `bash .claude/scripts/gh-app-token.sh | cut -c1-4` must print `ghs_`.
5. **Initial commit on `main`** with what was installed (only if `main` does not exist on GitHub yet) and **creates `dev`** from `main` (`git push origin main:dev`). The workflow goes into that commit: the app cannot touch `.github/workflows/`, so you push any later change to it yourself.
6. **Repository settings:** `dev` as the default branch (PRs target `dev` without thinking about it), *merge commit* and *squash* allowed, *rebase* not, and deletion of merged branches.
7. **Three rulesets.** GitHub requires meeting every one that applies, and the bypass of one does not skip another:
   - **`ci-branches`** (`main` and `dev`), **with no bypass for anyone:** *Restrict deletions*, *Block force pushes*, *Require status checks to pass* (`aes`) with *Require branches to be up to date*.
   - **`approval-dev`** and **`approval-main`:** *Require a pull request before merging* with 1 approval, *Require review from Code Owners* and *Dismiss stale approvals*. Bypass: *Repository admin* in **For pull requests only** mode, so you can merge your own PRs. Allowed methods: on `main`, only *merge commit* (releases and hotfixes); on `dev`, *squash* (work branches) and *merge commit* (back-merges). If your plan does not allow limiting the methods, the script warns about it: choose carefully in each PR, because a back-merge merged with *squash* breaks the "main contained in dev" check of the next release.
   - Repositories set up before 2.0.0 have the same rulesets under their Spanish names (`ramas-ci`, `aprobacion-dev`, `aprobacion-main`); the script recognizes them and does not duplicate them.

   A single ruleset with a bypass allows merging with CI red: the bypass skips all its rules. It happened in the sandbox (FL-003).
8. **Labels** `aes:deps-approved`, `aes:markers-approved`, `aes:budget-approved`, `aes:review-dismissed` and `aes:verified` (only yours count; with `AES_APPROVALS="ends"` the flow puts the first and the third on as a record) and the **variable** `AES_APPROVERS`. The other variables are optional (*Settings → Secrets and variables → Actions → Variables*):
   - `AES_APPROVERS`: the authorized logins, comma-separated. CI accepts a label only if the last time it was put on by one of these people, never by a `[bot]`.
   - `AES_MINOR_LIMIT` (5 by default): open Minor defects allowed.
   - `AES_REQUIRE_VERIFIED` (`0` by default since 2.1): `1` requires `aes:verified` on tasks besides your merge.
   - `AES_SAST` (`0` turns it off) and `AES_SAST_CONFIG` (`p/owasp-top-ten` by default): the SAST step.
   - Configure OpenCode locally and run `bash .claude/scripts/aes-machine.sh setup` on each clone.
   - `AES_REVIEW_LIMIT` (800): added lines of a task's PR above which the guard warns; `AES_INLINE_TESTS_RE`: where your stack's unit tests start inside a code file (Rust's `#[cfg(test)]` by default), so they count as tests (2.3).
   - `AES_UI_DETECT`: the interface detector, if impeccable is installed. By default it only annotates the PR; `block` makes findings fail the task; `0` turns it off.
9. **The app's access** to the repository. GitHub only lets you add it on the web (*Settings → Applications → your app → Configure → Repository access*): it refuses the `gh` session. The script says it at the end if it is missing, and so do `aes-doctor.sh`, `aes-flow-setup.sh` and `aes-approvals.sh` (`gh-app-token.sh --reaches`: the app is on the list of repositories, not just able to read a public one).

## The flow of PRs (2.7)

You approve; the rest is mechanical (AES 07 §10):

- **Your approval is the acceptance.** A review "Approve" turns on automatic merge: GitHub merges the PR when `aes` is green and the branch is up to date. In personal mode (you open the PRs, so you cannot approve them), merging is still the acceptance.
- **Open PRs are updated only when it matters** (2.7.1): when `dev` moves, a PR whose files overlap what arrived (or a migration or a lockfile on both sides) is updated and its CI runs again; a PR with disjoint files keeps its green CI and merges as it is. GitHub's "up to date before merging" is off: with 10 PRs it meant 9 CI runs in a row. `dev`'s own CI checks every merge. Your approval holds across updates, since the PR's own changes are the same (`ci/aes-own-diff.sh`); a new change of the PR's own drops it.
- **A task waits for the verifier's PASS** (`aes/verifier`, which the orchestrator records with `aes-verified.sh`): approved before it, it merges by itself when the PASS comes. Since 2.7.2 `aes/verifier` is a required check, so not even a merge by hand gets past it; every other PR gets it as "not a task".
- **Conflicts are marked** with `aes:conflict` and a comment with the files; the item's orchestrator resolves them.
- **`Depends on: #N`** in a PR's description keeps it from merging before #N.
- **Only the two ends of each item, if you want** (2.26.0, 00 §8): see below.
- **Your queue:** `node .claude/scripts/aes-queue.mjs`, at the start of each orchestrator session, and the issue "AES · queue" every weekday.
- **Merge queue:** GitHub offers it only to organizations' repositories. `aes-flow-setup.sh` turns it on if the repository is an organization's (and the plan allows it), and `aes-flow.yml` detects it on each run and stops updating branches. To move a project to an organization: transfer the repository, then run `bash .claude/scripts/aes-flow-setup.sh` again.

Once per repository (`setup-repo.sh` does it for new ones; the 2.7.0 update asks you): `bash .claude/scripts/aes-flow-setup.sh`.

## Updating AES (2.6)

From the project's folder, on `dev` and with gh signed in:

```bash
bash .claude/scripts/aes-update.sh --check   # what it would do, without changing anything
bash .claude/scripts/aes-update.sh           # latest version; --to 2.6.1 for a specific one
```

It goes step by step like `aes-doctor.sh`: requirements, the project's version, the target version and its CHANGELOG notes, a `chore/aes-<version>` branch in a worktree (no backlog row: the backlog is the project's), the AES files, the files AES removed (only if you did not change them), the seeds you adapted (a three-way merge with the seed of your current version; what it cannot merge is left in `.aes/update/<version>/` with the command to finish it), the version migrations, the checks, the commits (the workflows in their own commit with your identity, because the app cannot push them), the labels and the PR. If a step fails, it says why and, when it can predict it, the command that fixes it; it can be run again. Your checkout is not touched: you review and merge the PR like any T0.

**Projects in another language.** What the update writes into the project goes in its language (`AES_LANG`): the documents a migration creates, the PR. A seed you translated, such as `CLAUDE.md`, cannot be merged by lines: with Claude Code on the PATH, it applies AES's change in the file's own language, in a temporary folder with only that file and the diff, and the result is checked (no conflict markers, the line count moves as the diff says). Without Claude Code, or with `--no-agent`, it is left to you with only what AES changed (`.aes/update/<version>/<file>.aes-diff`, also in the PR). The version line ("AES 2.5.0") is updated in any language without either.

In a project before 2.6 the script is not there yet: run it once from a copy of AES (`bash scripts/aes-update.sh <project>` from AES 2.21.1 or later).

## Branch convention

Work branches start from `dev` and go to `dev`. A hotfix's (`BUG-NNN`) start from `main` and go to `main`. CI rejects any other route to `main`.

| Branch | Who | What CI runs |
|---|---|---|
| `qa/<ID>` | orchestrator + QA | the story PR: gate (start), build/test, RED and traceability of the tests of `<ID>`, RED of the new commands |
| `spec/<ID>` | orchestrator | amendments and harness changes: build/test, RED of the new verification commands, regression |
| `task/<ID>/<TASK>` | programmer or mechanic | gate (Critical only), guard (surface, production budget), build/test, the task's criteria (`<TASK>.criteria`; without it, the whole item; `none`, only the technical tests), verification commands, regression |
| `spec/<ID>-close` | orchestrator | build/test, the whole item (it must run and pass), regression |
| `dev` → `main` (release) | the orchestrator opens it, you merge with a merge commit | gate (no exemptions), "main contained in dev", full regression |
| `main` → `dev` (back-merge) | the orchestrator opens it, you merge with a merge commit | full regression |
| push to `dev` or `main` | — | build/test, regression, gate report; on `dev`, a warning if a back-merge is missing |

`<ID>` is the backlog item: `US-`, `EN-` (they go through the gate), `BUG-`, `CH-`, `ST-`, `SP-` (they do not: they fix or maintain).

## Checkouts per role (worktrees)

The main checkout stays on `dev`. Each role works in its own worktree of the work branch, in `.aes/worktrees/` (since 2.4; in `.claude/worktrees/` the desktop app took them for other sessions' worktrees and denied writing in them):

```
orchestrator: git branch --no-track task/US-005/TASK-014 origin/dev
              bash .claude/scripts/aes-wt.sh delegate task/US-005/TASK-014
              → calls the programmer subagent (isolation: worktree)
WorktreeCreate hook: opens .aes/worktrees/task-US-005-TASK-014 on that branch
                     and copies .claude/settings.local.json (the app's identity)
programmer: works and commits in its worktree
WorktreeRemove hook: closes the worktree if it is clean; the commits stay on the branch
orchestrator: publishes the branch; for the verifier, another delegate → a clean worktree
```

- A branch can only be in one worktree at a time (a git rule): the orchestrator closes its own (`aes-wt.sh close`) before delegating on the same branch.
- **Acceptance under the lock, always:** put the lock in the acceptance package's own `test` script, so no run skips it: `"test": "bash ../../.claude/scripts/aes-lock.sh servers -- playwright test"` in `tests/acceptance/package.json` (QA's path; nested calls do not wait twice). `run-verify.sh` already takes it by itself locally.
- Since 2.2 roles can run **in parallel**, one worktree per task (the task graph, `aes-graph.mjs`). The machine has one set of ports, so the commands that start servers (acceptance, `with-servers.sh`) run inside the `servers` lock (`aes-lock.sh`) and take turns; the model's work does not wait. The end-of-role gate does not blame a role for ports held by that lock.
- Each worktree builds on its own: with Rust or .NET, parallel tasks multiply build time and disk. A shared build directory (for Rust, `CARGO_TARGET_DIR`) is a feedback rule the project can adopt (AES 05 §13).
- Each worktree needs its dependencies (`npm ci`, `dotnet restore`): each role's first run is slower.
- If you want more local files in each worktree (for example, an `.env`), add them to `AES_WT_LOCAL_FILES` in `aes-wt.sh`.

## Roles in OpenCode (binding, AES 06 §12)

The orchestrator stays in Claude Code; QA, the programmer, the mechanic and the verifier can run in [OpenCode](https://opencode.ai) with another provider (for example, DeepSeek) or in Codex CLI. A verifier on a family other than the programmer's is recommended, not required (2.19.0). All of it is optional: with the binding at `claude` (the default value), none of this is used.

### Getting started

1. **OpenCode** 1.18.30 or later (`opencode --version`). It asks for no account.
2. **Provider.** One of these:
   - **Paid DeepSeek:** create a key at platform.deepseek.com and top up the balance (PayPal or card; it is prepaid, so the balance is your cap). In OpenCode, `/connect` → `deepseek` → paste the key, or define `DEEPSEEK_API_KEY` in the environment. Model: `deepseek/deepseek-flash`.
   - **Free for a limited time:** OpenCode offers some models at no cost, with no account. `opencode/deepseek-v4.1-flash-free` declares zero retention and no training; other free ones (Big Pickle, MiMo, Nemotron…) do store or train on your data: do not use them with code you do not want to share. Check the terms at opencode.ai/docs/zen before choosing. The free plan cuts long sessions off at its usage limit: use it only for trying things out.
3. **Binding** in `.claude/aes.env`, per role:
   ```bash
   AES_BIND_QA="opencode:deepseek/deepseek-flash"
   AES_BIND_PROGRAMMER="opencode:deepseek/deepseek-flash"
   AES_BIND_MECHANIC="opencode:deepseek/deepseek-flash"
   AES_BIND_VERIFIER="claude"
   ```
   And the list price to estimate the cost (`AES_OC_LIST_PRICE`, `AES_OC_PEAK_UTC`): it already comes with `deepseek-flash`'s.
4. **Model levels** (06 §12.1): a task can ask for `**Model level:** high — <reason>`, which resolves to `AES_BIND_<ROLE>_HIGH` (for example `claude:sonnet` for the programmer and `claude:opus` for the verifier). The human approves the level with the tasks.
5. **Check:** `bash .claude/scripts/aes-doctor.sh`. It checks OpenCode's version and options and that each bound model answers.

### How the orchestrator delegates

`bash .claude/scripts/aes-oc.sh run <role> <branch> -- "<template with its data>"`, in the background. The script:

1. opens the branch's worktree and marks it as active;
2. runs `opencode run --agent <role> -m <model>` there, **without** the GitHub App's or `gh`'s credentials in the environment, with the project language in the prompt;
3. applies the end-of-role gate (`subagent-gate.sh`: servers, guard, `ci/validate.sh`, uncommitted changes); if it fails, it resumes the session **once** with the reason, like a `SubagentStop` hook;
4. stores the events and the session in `.aes/runs/<branch>/` and a row in `.aes/costs.csv`;
5. prints the status, the commits, the files, the cost and the role's report; it closes the worktree if it is clean.

`bash .claude/scripts/aes-oc.sh report [<ID>]` summarizes tokens and cost per item and role.

### Controls

| Layer | Claude Code (subagent) | OpenCode |
|---|---|---|
| Contract | `.claude/agents/<role>.md` | The same file, loaded with `{file:…}` in `opencode.json` |
| L1 | `permissions` in `settings.json` | `permission` per agent in `opencode.json`: protected paths, `git push`/`gh`, network, questions and subagents at `deny`; only the role's skills. In `opencode run`, whatever would be *ask* is rejected by itself |
| L2 | Hooks `role-guard.sh`, `bash-guard.sh` | `.opencode/plugin/aes-guard.js`, which runs **the same** hooks (`AES_ROLE` is set by the script) and removes credentials from the terminal's environment |
| End of role | `SubagentStop` hook | `aes-oc.sh` runs `subagent-gate.sh` and resumes once |
| L3 | CI | The same CI |
| Outside the repo | No sandbox on native Windows (FL-002) | OpenCode rejects reading or writing outside the project by default (`external_directory`) |

Tested first with a simulated model (an OpenAI-compatible server that requests scripted tools): writing in `tests/acceptance/`, redirecting the terminal to a protected path, writing outside the surface and `git push` are blocked with the hook's message, and the model receives it and continues; the gate resumes the session and the fix passes; the cost matches the list price and doubles in the expensive slot. Then in aes-todo with `deepseek/deepseek-flash` (see `docs/case-study.md` in the AES repo).

### Known limits

- **Estimated cost, not billed.** OpenCode only knows DeepSeek's cheap price; the script applies the time-slot surcharge (`AES_OC_PEAK_UTC`). The figure that counts is the one on the provider's *Billing* page.
- **First run in each worktree:** OpenCode installs the plugin dependency in `.opencode/` (it ignores it in git by itself). It takes longer the first time.
- **Windows:** the plugin runs the hooks with the same bash that runs `aes-oc.sh` (Git Bash, converted to a Windows path), not with the `bash` on the PATH, which with WSL installed may be WSL's. To use another one, define `AES_BASH`.
- **Personal skills:** OpenCode also sees your user's skills (`~/.claude/skills/`); `opencode.json` denies them all except the role's.
- **Parallel:** as with the subagents, one role at a time until the profile solves ports and data per checkout (06 §10).

## The code map, with Graphify (2.25.0)

Every role finds code with `aes-map.sh`, not by opening whole files:

```bash
bash .claude/scripts/aes-map.sh find create account        # where something is, by the words of its name
bash .claude/scripts/aes-map.sh file crates/store/src/lib.rs   # what a file declares, with lines and signatures
bash .claude/scripts/aes-map.sh symbol create_account      # where it is declared, and every place that uses it
```

[Graphify](https://github.com/Graphify-Labs/graphify) extracts the graph with tree-sitter: locally, without a model. AES uses it as a **tool** (06 §6.2), at a fixed version (`AES_GRAPHIFY_VERSION`) that `aes-doctor.sh` installs once per machine, apart from any Graphify of yours.

- **Always up to date.** Each call updates the graph first, uncommitted changes included, in about a second. There is no git hook to install and no `graphify watch` to leave running.
- **One per checkout.** It lives in the checkout's git directory. It adds nothing to the project, a worktree has its own, and it goes away with it.
- **Complete.** Graphify does not resolve every call: in Akashic_finance it said nobody used a function that two crates call. `symbol` adds an exact text search, and uses the graph to say which function each use is in.
- **Without Graphify** it answers by text only, and says so.
- **Is it used?** The item's metrics count its calls, and what the files it summarized would have cost whole.

Measured there: the 37 files over 2,000 characters take 86,555 tokens whole and 6,773 in the map. The saving is in not opening whole files. For the name of one symbol, a text search costs about the same.

Do not run `graphify install`, `graphify claude install` or `graphify hook install` in a project of AES: they write their own instructions and hooks over AES's, and nothing here needs them.

### You approve the contract and the close (2.26.0)

`bash .claude/scripts/aes-approvals.sh ends`, once per project, from its main checkout. It opens a small PR that your `gh` approves, and it lets GitHub Actions approve PRs. `… all` goes back; with no argument it says the mode and who approves each open PR.

| PR | Who approves it |
|---|---|
| `qa/<ID>`: story, criteria, tests, tasks, new dependencies | **you**: read it, return it if something is not right |
| `spec/<ID>-close`, after you try the demo and say `Accepted` | **you** |
| `task/<ID>/…` with the verifier's PASS and its report | the flow |
| `spec/` that changes only the technical plan, within the budget you approved | the flow |
| `chore/` with no behaviour (T0), and the train | the flow |
| the story, its tests or its `.verify` changed after you approved them | you: it is the contract again |
| `ci/`, `.github/`, `.claude/`: the rules that check everything else | you |
| `chore/` with code, which no verifier looks at; anything into `main` | you |

- **What you still see.** At the demo, one page with what those PRs would have told you (`aes-demo.mjs`). In a T3, also the sensitive code, which you read before you accept.
- **Labels.** Nobody asks you for one over a budget or a package, and CI does not run twice for them. Over the budget, the programmer reviews its own diff before it ends (`Budget-Review:` in a commit, counted by the guard) and the verifier checks it. Every package version that comes in is looked up in public advisories and registries (`ci/aes-vet.mjs`), and the orchestrator adds what the internet says of a new one to the PR (skill `aes-dependencies`). The flow puts `aes:budget-approved` and `aes:deps-approved` on as a record. You are asked only when a package has no safe version and no substitute, or comes from a source nobody can look up. `aes:markers-approved` and `aes:review-dismissed` are still yours, and `aes:human` on any PR keeps it for you.
- **If `dev` breaks,** the flow merges nothing on top until it is green or until a branch that already has `dev` passes its CI. What you approved goes on: it may be the fix.
- **What it does not protect from.** The verifier and the programmer are both models. What both miss, and CI too, now reaches `dev` before you see it, and the demo is where you find it. It never reaches `main` without you.

## Flow of a story

```
orchestrator ⇄ you: the story and its questions, in one round, in the conversation
PR qa/<ID>: story + decisions + acceptance tests (RED) + tasks   ← you sign all of it at once
by the task graph (3 tasks at most, each within its production budget; independent ones in parallel):
  programmer (reads its surface's review checklist first) → PR task/<ID>/<TASK>, one commit per criterion or piece
  CI green (+ second review, if configured) → verifier (file-by-file review with coverage) → PASS
  → the orchestrator publishes the report on the PR; meanwhile the next task is already being programmed
  you: read the report → approve  ← the approval is the acceptance; it merges by itself (merge commit) when CI is green (2.7)
     (with AES_APPROVALS="ends" the flow approves it, and you see it at the demo)
PR spec/<ID>-close: notes and metrics by script, retrospective, catalogue
```

With `AES_REQUIRE_VERIFIED=1`, CI also requires the `aes:verified` label on tasks (the 2.0 behaviour): you put it on after reading the report, and a new commit removes it.

## Maintenance in minutes (T0, 2.4)

A change with no behaviour (a dependency advisory, configuration, documentation) is **one PR**: `chore/CH-NNN-<slug>` into `dev`, with the backlog row already `Accepted`, the audit's output in the description, CI as the check and your merge as the acceptance (AES 04 §10). No story file, QA, verifier or close PR. In aes-todo, CH-002 (six lines of a lockfile) took about an hour through a story's cycle.

### Automatic merge of T0 (2.6; approved by the flow since 2.20.0)

T0 PRs start with your approval. When you trust the track record (`node .claude/scripts/aes-trust.mjs` recommends it after `AES_AUTOMERGE_T0_MIN` consecutive T0 merges without a revert or an escaped defect, 20 by default, but the decision is yours), `bash .claude/scripts/aes-flow-setup.sh --t0` turns it on. Then `aes-flow.yml` **approves** a `chore/` PR into `dev` by itself and it merges when CI is green, but only when its diff shows no behaviour:
- no production or test line, by the guard's own count (documentation and lockfiles count for neither);
- no manifest (`Cargo.toml`, `package.json`…): a lockfile alone is an update within the declared ranges, a new dependency is not;
- no protected path and no migration.

With only documents, its CI skips the build, the tests and the audit (2.25.0, "Before pushing"). Anything else gets a comment saying why, and waits for you; a later commit that breaks a rule takes the flow's approval back. The label `aes:human` keeps a PR for you. An AES update changes protected paths, which only you approve (CODEOWNERS): `aes-update.sh` approves it with your `gh` when you run it, unless something in it is left for a person (`--no-approve` to read it first). `aes-record.sh` already did the same. A revert or an escaped defect is the cue to turn it off (`--no-t0`).

## Evidence to look at (2.6)

On the close and specification PRs that are not only documents (2.25.0), CI runs the item's acceptance tests with a trace and publishes the Playwright report as the artifact `aes-evidence-<ID>` (traces, screenshots and the list of criteria), with a comment on the PR that links to it. It complements reading the code, it does not replace it: PRs stay small enough to be read (AES 05 §9).

## Code review (Open Code Review, 2.2)

[Open Code Review](https://github.com/alibaba/open-code-review) (OCR, Apache-2.0) does the deterministic part of a review: which files of the diff are reviewed and why the others are not, and which checklist applies to each one (its rules per language plus `.opencodereview/rule.json`). AES uses it in two ways:

- **Delegation mode, always** (`AES_OCR=1`, no key, no network, no extra cost): OCR calls no model. The programmer reads the checklist of its surface before coding (`aes-ocr.sh rules`) and the verifier reviews the diff file by file with it and reports coverage (`aes-ocr.sh plan`). The fixed version (`AES_OCR_VERSION`) is installed once in `.aes/tools/` by `aes-doctor.sh`, with `OCR_NO_UPDATE=1` (the npm launcher updates itself by default) and without telemetry.
- **Required local second review.** OpenCode must be on PATH and authenticated. The default model is `deepseek/deepseek-flash`. Override it with `git config --local aes.ocrModel provider/model`, and the ten-minute timeout with `git config --local aes.ocrTimeout 5`. OpenCode runs locally with tools denied. The provider receives the selected committed patch, rules, task context and relevant open findings. Provider charges and OpenCode session retention apply. Review only projects whose data policy allows this.

  `aes-ci.sh <n>` starts it on a task PR, so it runs while CI does (`aes-ocr.sh review --branch <branch>`, 2.26.0). After green CI the verifier runs `bash .claude/scripts/aes-ocr.sh review` in the task worktree: it shows the saved result, or waits for the review that is running, or makes it if there is none. It collects it before issuing one verdict. OCR selects files and rules. OpenCode reviews the first diff from the merge base, then changes since the last successful review. Use `review --full` for cross-cutting edits. A changed merge base, model, OCR version, rules or rewritten history also triggers a full review. An identical HEAD reuses the result. `status` reads it without inference. `aes-verified.sh` checks it before posting PASS. This is a local workflow check, not an independent GitHub check.

  State under the common Git directory in `aes-reviews/` records the branch, target, range, model, token counts when available and a history of open and resolved findings. A previously resolved ID that returns is flagged as a regression. IDs use path, symbol and category. Unmentioned findings stay open. Review proposed resolutions against the evidence. Exit 1 blocks on critical findings. Only a human who has checked a false positive may run `git config --local aes.ocrDismissed "$(git rev-parse HEAD)/<finding-id>"` (space-separated entries for several). Dismissals expire on commit change. Exit 2 indicates an incomplete review, including prompts over 320,000 bytes. Split oversized tasks. The lock of a review whose process died is taken over by the next one.

On upgrade, reconcile any customized workflow with the new seed and remove the old OCR job.

`.opencodereview/` is a protected path: the programmer cannot weaken the rules it is reviewed with.

## Before pushing: quick checks (2.25.0)

The pre-push hook refuses, in seconds, what CI would refuse first. It merges the commit into its target in a disposable copy and checks there: the route, the stack's declarations, the surface, the budget and the markers (`--preflight`: missing labels are `PENDING`), byte order marks, the stabilization gate and, for `qa/`, the tests' helpers. Then it runs the adapter's `stack_quick` in the checkout that holds the commit, if its packages are installed. It needs Git 2.38+, Bash and Python 3.9+, and no container.

It does not build or test. Each thing runs once, where it is cheapest:

| Where | What | When it fails |
|---|---|---|
| The role's gate | The task's tests: `<TASK>.checks`, or `stack_task` in `ci/stack.sh` (required), for 13 minutes at most (`AES_GATE_SECONDS`) | The role fixes it before ending |
| The pre-push | What takes seconds | The push stops |
| CI on the PR | Everything. For a PR with only documents, everything but the build, the tests and the audit | The PR does not merge |
| CI on `dev` | Everything, always | `dev` is red |

In three stories of Akashic_finance, the whole CI job ran before each of 57 pushes: 270 minutes, for 6 failures.

**Only documents.** CI marks a PR into `dev` as `docs_only` when it changes only `docs/**/*.md`, Markdown at the root or in the harness's folders, an item's story, plan, surface and criteria, or `specs/active/`. It never does for a task, a `qa/` branch, a hotfix or a release, nor when the product or a `.verify` names one of the changed documents by its path. A close is usually one: its acceptance already ran on its tasks' PRs, and it runs again on `dev` after the merge.

**The whole job locally.** `AES_PREFLIGHT="full"` in `.claude/aes.env` (or `git config aes.preflightMode full` on one machine) runs CI's own job in containers before each push. It is for private repositories whose CI minutes cost money. `python3 .claude/scripts/aes-preflight.py --full` does it once.

```bash
python3 .claude/scripts/aes-preflight.py            # check the current commit once, without pushing
python3 .claude/scripts/aes-preflight.py --mode     # quick or full
python3 .claude/scripts/aes-preflight.py --install  # repair the required hook
python3 .claude/scripts/aes-preflight.py --check-hook
python3 .claude/scripts/aes-preflight.py --plan     # full mode: the projected workflow, without running it
```

A run that is interrupted removes its containers, network and temporary folder. What a killed one leaves is removed by the next. The build caches (`aes-build-*` volumes) of branches that no longer exist are removed too.

### The full mode

It needs Linux, Python 3.9+, PyYAML, Docker and act (tested with 0.2.99), in a trusted, initialized project with both protected branches on origin. Installation, upgrade and machine setup install the hook for all worktrees. Every push runs checks even on a cache hit. Docker volumes named `aes-build-*` persist across retries including failed builds. Each clone, branch, target, image and stack configuration has a separate cache. Concurrent uses of the same cache serialize. Cargo outputs and downloads, Go builds and modules, npm, pip, NuGet, Gradle, Playwright and ccache use their own directories. The build tools decide which entries remain valid. It checks each proposed origin branch tip, including pushes from another checkout. It ignores deletions and tags. It preserves existing hooks and refuses custom hooksPath configurations. Run it only after deploying the script on the branches used to push. A failed check cancels the push. Fix the issue and retry. GitHub still runs the authoritative workflow.

For dev and main the hook simulates a push. For other branches it simulates a PR into dev, inferring main for BUG items present only there. For an initial hotfix or another exceptional target, set e.g. `git config --local aes.preflightTarget.spec/BUG-003.base main`. Use `--target main` from dev to test a release PR, or `--target dev` from main for a back-merge. Manual runs use local remote-tracking refs. The hook fetches both bases first.

Each run creates an independent temporary repository, merges the committed changes into the target, and uses a separate Docker job and bridge network. No working files, local environment files or Docker socket are mounted. The container has outbound network access. This executes the project's workflow and dependencies, so use it only on trusted projects. The default runner image is `catthehacker/ubuntu:act-latest`. Set `aes.preflightImage` in local Git config to use a compatible prebuilt image. The first pull and cold builds can be expensive. Projects requiring Docker inside the job or GitHub credentials need a compatible local adapter.

The projection uses the actual `checks` job from `.github/workflows/aes.yml`, including the stack action, branch context, conditions, verification, acceptance and audit. It omits GitHub API steps, publishing, OCR and other workflows. The local guard reports dependency, marker and budget exceptions as PENDING. Only GitHub validates human approvals. Technical failures still block the push. Mirror project variables as needed, e.g. `git config --local aes.preflight.AES-SAST 0` for a project where GitHub has AES_SAST=0. Supported keys are AES-SAST, AES-SAST-CONFIG, AES-UI-DETECT, AES-REVIEW-LIMIT, AES-INLINE-TESTS-RE, AES-MINOR-LIMIT and AES-RED-EXPECT-TIMEOUT.

## Verification commands

For criteria that are not checked with an acceptance test (configuration, tools, scripts): `specs/<ID>/<ID>.verify` or, in a batch, `specs/<ID>/BUG-NNN.verify`. It is a bash script that exits with 0 if the criterion is met. QA writes it and you approve it, like a test.

```bash
# specs/CH-002/CH-002.verify — example
set -euo pipefail
grep -q '<clear />' nuget.config
dotnet restore --configfile nuget.config --no-cache >/dev/null
```

If it is impossible for it to fail before the change, its first line is `# aes: no-red <reason>` and your approval must be explicit.

## Trying it locally

```bash
BASE_REF=origin/dev TASK_SCOPE_FILE=specs/US-005/TASK-014.scope bash ci/aes-guard.sh --preflight
BASE=origin/dev bash ci/defect-gate.sh start US-006
EVENT=pull_request HEAD_BRANCH=task/US-005/TASK-014 TARGET=dev BASE=origin/dev bash ci/aes-ctx.sh
bash ci/run-verify.sh green origin/dev specs/CH-002/CH-002.verify
git merge-base --is-ancestor origin/main origin/dev && echo "main contained in dev"
```

## Windows, Linux and a shared disk (2.21.0)

- The hooks are bash: install Git for Windows. Claude Code runs them with Git Bash, and `lib.sh` normalizes `H:\...` paths.
- `.gitattributes` with `* text=auto eol=lf` (AES's seed): with CRLF the scripts fail.
- **The same project folder from Windows and Linux** (a disk both mount) works, with what belongs to each machine kept out of the project. On the system you just switched to, once: `bash .claude/scripts/aes-machine.sh setup` (or `setup-repo.sh --local --dir <checkout>` from AES). It changes no versioned file. Then, whenever something looks off, `bash .claude/scripts/aes-doctor.sh --fix`:
  - worktrees linked by relative paths (git 2.48+), so that each system finds them where it mounts the disk;
  - files that differ only in line endings, or only in the executable bit (a disk without Unix permissions);
  - `node_modules` installed by the other system (native packages are per platform): reinstalled here;
  - Semgrep and Open Code Review are in this user's cache, per platform; the app's key is the one at `~/.aes/`.
  - A Rust `target/` shared by both works, but rebuilds: `CARGO_TARGET_DIR=target/<platform>` in each system's shell profile keeps them apart.
- **macOS** is not tested in AES's CI. AES's scripts need bash 4+ (`brew install bash`), and the doctor says so.
- Claude Code's terminal isolation (*sandbox*) **only exists in WSL 2**. On native Windows, nothing prevents an agent from writing outside the repo (FL-002 in the sandbox). If the disk has something sensitive, work in WSL 2 with the sandbox on, or declare it as an exception in the profile (AES 06 §9).

## Known limits

- Layers L1 and L2 are friction, not a guarantee: the terminal can write what the edit hook blocks. The guarantee is CI (L3).
- The permission classifier of Claude Code's automatic mode acts as an additional L1 layer, not configured by the project. In the sandbox it denied overly broad actions (stopping every `dotnet`/`node` process).
- Holdout tests are not implemented in this reference.

### PostgreSQL for local CI

When tests require PostgreSQL, declare the disposable service in `ci/preflight-postgres.json` during stack setup. Use only synthetic credentials matching the test clients. For example

```json
{"image":"public.ecr.aws/docker/library/postgres:17-alpine","port":55432,"user":"finanzas","password":"finanzas"}
```

The runner shares the database container's network namespace. Clients connect to 127.0.0.1 on the declared port. Probe that endpoint before attempting Docker startup. No host port, persistent data volume or Docker socket is needed. Each execution starts a clean service and removes it after success or failure. Remote CI retains its own setup.

### Retry decisions

Task launchers run `python3 .claude/scripts/aes-task.py check task/US-001/TASK-001`.
The orchestrator records one cause per failed attempt with
`python3 .claude/scripts/aes-task.py record task/US-001/TASK-001 code run-42`.
After three code failures or five incidents excluding approvals, stop. The owner
reviews the evidence and can resume at the exact count printed by the command,
e.g. `git config --local aes.resume.task/US-001/TASK-001.through 5`.
This local decision preserves history and never grants a GitHub approval.

### Reading local measurements

Run `node .claude/scripts/aes-metrics.mjs US-001` from any worktree.
The close records cumulative operation time across the item's worktrees.
Overlapping checks can add up to more than elapsed time. The local logs in
Git's common directory stay on this machine.

- OCR groups full and incremental attempts by model. Reusing a saved result
  increments reuse. Status checks are free and excluded. Errors count failed
  executions, including malformed responses. A valid critical finding is a
  completed review. The fraction after input/output tokens shows how many
  attempts supplied usage. Missing usage remains unknown.
- The code map counts its calls, and for `file` the tokens of the answer against
  those of the whole files (2.25.0).
- Pre-push runs in quick mode are counted apart, with their failures and their
  duration (2.25.0).
- Local CI (the full mode) groups act runs by whether the build volume already existed. This
  measures availability, not compiler hit rate. It includes service startup
  and cleanup, excludes queue time and Git snapshot preparation, and records
  failed runs. Remote CI durations remain separate.

### Docker-based verification in local CI

On Linux, Docker commands in specs/*/*.verify trigger a separate, digest-pinned
Docker 28 rootless engine for that run. The runner needs the Docker CLI. The host
needs user namespaces and /dev/net/tun. The sidecar needs relaxed seccomp,
AppArmor and system path restrictions for nested mounts. Its API is available
through a job-specific Unix socket. The host daemon socket stays outside the
runner. Use trusted project code only. Nested images are removed with the job.
Test the host with `bash tests/ci/docker-verify.sh` from the AES repository.

### Local usage and cost estimates

The item claim records AES_SESSION_ID in Git's common directory. At close,
aes-metrics.mjs reads linked Claude transcripts and subagents, Codex session IDs
from the costs ledger and OCR events from aes-reviews. For an older item pass
`--claude-session <id> --start "YYYY-MM-DD HH:MM" --end "YYYY-MM-DD HH:MM"`
in local time. Use one orchestrator session per item. Only aggregates belong
in the record. Account quota changes may include concurrent sessions.

Claude token counts are input/output/cache read/5-minute write/1-hour write.
Standard API estimates for Opus and Sonnet 5.6 use
[Anthropic pricing](https://platform.claude.com/docs/en/about-claude/pricing).
Override or extend them in the main checkout's untracked `.aes/model-prices.json`
with model IDs mapped to five USD-per-million rates in that order. Missing rates
remain unknown. DeepSeek Flash uses AES_OC_LIST_PRICE and AES_OC_PEAK_UTC.
Older reviews without timestamps or cache counters use base input/output rates.
Estimates exclude subscription charges and external tools.
