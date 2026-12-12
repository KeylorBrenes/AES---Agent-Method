# AES diagrams

Two diagrams of how AES 2.13 works, drawn from the reference implementation (`profiles/reference/claude-code-subagents/`).

| Diagram | What it shows |
|---|---|
| [One item, end to end](aes-item-end-to-end.html) | The cycle of one backlog item as a sequence: you (the product owner), the orchestrator, QA, programmer, verifier, the agents' bot (`aes-agent[bot]`), CI and the repository, from the request to the release. |
| [Control layers](aes-control-layers.html) | The three layers that keep agents honest (L1 permissions, L2 hooks, L3 CI) and where the bot, `aes.yml` and `aes-flow.yml` sit. |

**How to view them.** The `.html` files are interactive (guided views, search, focus on a participant, light and dark mode, export to PNG/SVG): download them and open them in a browser. GitHub shows the code of an `.html` file, not the page, so the images below (light or dark, following your GitHub theme) are the quick look. The main README shows them too.

## One item, end to end

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="aes-item-end-to-end-dark.png">
  <img alt="Sequence of one backlog item: request and refinement, the contract in the qa/&lt;ID&gt; PR, each task with CI and the independent verifier, the close and the release" src="aes-item-end-to-end-light.png">
</picture>

What to read in it:

- **Your approvals.** The contract (criteria, acceptance tests and D-NN decisions) before any code; each task, only after the verifier's PASS; the demo (`Accepted` / `Rejected`); the release from `dev` to `main`.
- **Separation of roles.** QA writes the tests without seeing code; the programmer cannot touch them; the verifier re-runs everything and exercises the real app in a clean, read-only session; the orchestrator coordinates and designs but a hook stops it from writing code.
- **The bot.** The orchestrator publishes through the agents' GitHub App (`agent-gh.sh`, `git-credential-aes-app.sh`), so every PR is `aes-agent[bot]`'s and you approve it. `aes-verified.sh` writes the `aes/verifier` status on the verified commit: without it, an approval does not merge a task.
- **Failures.** A red CI or a verifier FAIL is an R2 cycle with the literal evidence; three FAILs on the same task trigger the circuit breaker; a BLOCKED goes to the human, never around a hook.

## Control layers

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="aes-control-layers-dark.png">
  <img alt="The three control layers: L1 permissions and L2 hooks on your machine, L3 CI and aes-flow on GitHub, and the agents' bot between them" src="aes-control-layers-light.png">
</picture>

| Layer | Where | What it enforces |
|---|---|---|
| L1 · permissions | `.claude/settings.json`, `opencode.json` | No force-push, no reading `.env` or `*.pem`; subagents get no GitHub credentials. |
| L2 · hooks | `.claude/hooks/` (and `.opencode/plugin/aes-guard.js`) | `role-guard.sh`: what each role may write (QA only tests, programmer only its `.scope`, orchestrator no code). `bash-guard.sh`: no push, `gh`, `stash`, `--no-verify` or writes to protected paths through the shell. `subagent-gate.sh`: guard, `validate.sh`, clean tree and free ports before a role may finish. `worktree-create.sh` / `worktree-remove.sh`: each role on the real branch, in its own worktree. |
| L3 · CI | `.github/workflows/aes.yml`, `ci/` | `aes-guard.sh` (surface, budget, deleted tests, markers, holdout), RED and traceability, SAST, second review; `ci/` and the acceptance suite are always taken from `dev`, never from the agent's branch. |
| Flow | `.github/workflows/aes-flow.yml` | Your approval turns on auto-merge; `aes/verifier` is a required check; open PRs are kept up to date and conflicts are marked. |

The agents' GitHub App has `contents`, `pull_requests` and `statuses`, never `workflows`: no agent can change the CI that judges it. Workflow changes are applied by you with `.claude/scripts/aes-workflow.sh`, and the `aes:*-approved` labels only count when a human puts them on (`ci/label-approver.sh`).

## Regenerating them

The sources are in `src/` and are rendered with [archify](https://github.com/tt-a1i/archify):

```bash
node bin/archify.mjs deliver sequence docs/diagrams/src/aes-item-end-to-end.sequence.json docs/diagrams/aes-item-end-to-end.html --quality showcase
node bin/archify.mjs deliver architecture docs/diagrams/src/aes-control-layers.architecture.json docs/diagrams/aes-control-layers.html --quality showcase
```

The images are screenshots of each page's diagram panel at 2x, once with the system in light mode and once in dark, with the viewer's controls hidden (`.no-print`).

Update them when the cycle, the roles or the controls they show change.
