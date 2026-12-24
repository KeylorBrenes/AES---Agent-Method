Run the plain prompt first and the constrained trace second in separate empty
sessions without repository access. Keep the same prompt across providers.
Use synthetic inputs only. Save OpenCode JSON event streams outside the repo.
Run `python3 score.py /path/to/trace/*.jsonl` against constrained outputs only.
Do not execute generated code. Replay field data using a trusted adapter on both
historical snapshots. Require a relevant assertion failure then a pass.
The ledger oracle requires repeated identical IDs and sufficient funds under
every ordering, since overdraft handling is unspecified. Ambiguous batches need
review. The refresh check requires the later read to finish first. Record
timeouts, unsupported assumptions, extra tests on the control and provider cost
separately. Repeated samples of the same prompt measure consistency only.

## P1 bounded local cycle

Run `python3 -B tests/adversarial/cycle.py` from the AES root. This offline
replay uses saved responses to `task` and a reviewed programmer fixture.
The samples are raw text, including a deliberately retained malformed response.
The harness creates its own temporary Git repository without a remote, runs the
risk policy and report merger, checks the protected verifier against baseline,
incomplete and complete implementations, and rejects malformed evidence.
It never executes a model's replay instructions. For per-model coverage run
`python3 tests/adversarial/benchmark.py tests/adversarial/samples/*.raw`.
The labels describe observed input classes, not a general ranking. A zero
cursor is an important boundary because truthiness can disable filtering.
This exercise does not invoke external providers, PR automation or live CI.

## P2 stateful Rust example
From the AES root, prepare dependencies with
`cargo fetch --locked --manifest-path tests/adversarial/state/Cargo.toml`.
Run `python3 tests/adversarial/state/check.py` offline. Three fixed seeds exercise
256 sequences each on the unchanged implementation. Four local variants should
pass the isolated example but fail the sequence property on each seed. The
runner prints the reduced witnesses and deletes the temporary build directory.
This fixture illustrates a method. Consumer projects supply their own domain
models and targeted mutations.

## P3 local libFuzzer verification
From a project checkout, pass the built coverage-instrumented libFuzzer executable
and a folder of synthetic seeds to the installed aes-fuzz.py. The first positional
argument is task, closure or scheduled. Use the same relative executable path in
each worktree. The final JSON line contains the report directory under the
common Git directory. Inspect run.log there. Preserve failure artifacts, and
replay a reviewed input with the matching build before reporting a finding.
Counters are target-local feedback, not statement coverage. Campaigns need a
Linux systemd user manager with network namespace and cgroup support. This
limits trusted adapters, not arbitrary untrusted code. Scheduling an external
timer is separate from running the scheduled budget.
