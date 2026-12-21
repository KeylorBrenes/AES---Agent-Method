# AES flow audit

The maintainer of the project profile owns exceptions. The orchestrator records who requested a new control, a concrete failure it prevents, and which existing rule could cover it. Revisit a rule when two controls produce the same evidence.

| Risk observed in Akashic | Decision | Evidence |
|---|---|---|
| EN-001 blocked before dependency labels could exist | Defer approval decisions to the human on GitHub. Local checks still reject unrelated violations. | replay.py tests pending, rejected, approved and mixed changes |
| US-002 shared database startup race | One ready PostgreSQL service per run when the stack requires it | postgres.sh runs two branches on the same loopback port |
| BUG-003 and BUG-004 repeated full builds | Keep technical validation before push and on GitHub. Remove duplicate role-level builds where a focused check exists. | Check the affected behavior before release |
| US-002 missed keyboard and state regressions | Keep the independent verifier and require observable behavior | The verifier report links each criterion to its evidence |
| SP-001 prototype repeatedly built the product | Keep prototype checks outside the product workspace and require a time limit | Spike report records the experiment and decision |
