# AES integration tests

Run from the AES repository root on Linux. The tests create disposable repositories and use synthetic code. They never require a GitHub login, a provider key or a downstream checkout.

## Fast replay

```sh
python3 tests/ci/replay.py
python3 tests/ci/replay.py --rounds 10
```

Requires Git, Bash, Perl, Python 3.9+ and a working Rust toolchain with a linker. Cargo runs offline with a private home and a dependency-free crate. The default run checks 28 event and target combinations and repeats 22 changes twice. More rounds repeat the sequence against the same cache to catch stale state.

Each case commits a change, leaves a deliberate uncommitted edit behind, builds a fresh snapshot with the project's actual preflight code, restores timestamps and runs the stack declaration, BOM and task scope checks. A failure must occur at the expected step with the expected diagnostic. Valid snapshots reach Cargo. The tests check compiler reuse, type errors, behavioral regressions, fixes and reverts. The output identifies the round, case, expected stage and elapsed time. These times exclude downstream stack setup and remote CI.

To reproduce a new failure, add the smallest synthetic change to the case list in `replay.py` and specify its expected diagnostic. Each change starts from the approved baseline. Only history and the build cache persist between cases.

## Full mode of the pre-push hook

```sh
bash tests/ci/preflight.sh
```

Requires Docker, act 0.2.99, PyYAML and the Debian stable-slim image. This suite uses a bare local remote and real pushes. It covers parallel worktrees, stack changes and cache isolation, rejection and retry, multi-branch pushes, deleted bases, conflicts, tags and branch deletion. It interrupts and kills a run and checks that nothing of it stays. It removes temporary volumes and repositories on exit. It uses a small shell workflow to test container behavior. The separate replay above exercises Rust and AES controls.

## Other checks

```sh
bash tests/ci/run.sh
bash tests/ci/local-review.sh
```

These exercise the simulated GitHub API, workflow gates, legacy review adapter and required local review with fake model responses. None of these tests uploads application code to a provider.

```sh
bash tests/ci/images.sh
bash tests/ci/hooks.sh
bash tests/ci/prepush.sh
bash tests/ci/stack-task.sh
bash tests/ci/map.sh
python3 tests/test_mutate.py
bash tests/ci/lessons.sh
bash tests/ci/proof.sh
bash tests/ci/measure.sh
bash tests/ci/features.sh
bash tests/ci/learn.sh
bash tests/ci/red.sh
bash tests/ci/agree.sh
bash tests/ci/tools.sh
bash tests/ci/approvals.sh
bash tests/ci/seen.sh
```

`agree.sh` runs every command that a contract, a skill or `CLAUDE.md` asks for through the real hooks, as the role that reads it, and puts back each contradiction AES has had to see that `aes-agree.mjs` finds it. `tools.sh` covers the adversarial passes in one command (with fake models), the check of each commit, the ports, and what a check prints here and in CI.

`lessons.sh`, `proof.sh`, `measure.sh`, `features.sh`, `learn.sh` and `red.sh` (2.26.0) cover the learning loop, the proof of each kind of change, the before and after, the feature cards, the project's own skills (with an upgrade over them) and the false RED.

`approvals.sh` (2.26.0) covers who approves what around `tests/flow`: the dependencies the human approved with the item, the guard's budget with `AES_APPROVALS="ends"`, the switch, the queue and the page for the demo. It uses the simulated GitHub of `tests/flow/sim.py`.

`seen.sh` (2.26.0) covers the job that keeps a green result when only a PR's text or labels change: when it stands, and every case where everything runs again.

`hooks.sh` runs the hooks against the commands real roles ran, checks that every refusal names a way out, and follows a branch's reservation from delegation to the end of the role. A command that a hook refused by mistake, or let through, in a project becomes an `allow` or `block` line there. `prepush.sh` makes real pushes to a local remote and checks what the quick pre-push refuses, what the role's gate runs, which changes CI treats as only documents, and a task stacked on another. `stack-task.sh` runs real cargo on a small workspace: which crates a change tests, and the migration that adds `stack_task` to a project. `map.sh` runs the code map with the real Graphify, which it installs the first time. `test_mutate.py` checks the mutation runner with a fake test suite. Both need only Git, Bash, jq and Python.

## Parallel orchestration

Run from the repository root with Git 2.38+, Bash, Python 3, jq and Node.

- `bash tests/ci/parallel.sh` races ID allocation and session hooks, checks recovery, and exercises provisional, independent, conflicting and integrated edits across worktrees.
- `bash tests/ci/sync.sh` uses a temporary bare remote to check automatic backlog merges, incompatible rows and the absence of a push during preparation.
- `bash tests/ci/combined.sh` also needs act, Docker, PyYAML and the debian:stable-slim image. It checks that a wait starts no build and that two individually valid changes can fail combined validation, then pass after repair.

These fixtures use local Git repositories and synthetic hook events. They require neither GitHub credentials nor a model provider.
