# 05 — Testing and quality

## 1. Strategy

AES combines ATDD (Acceptance Test-Driven Development) and TDD (Test-Driven Development) with integration tests, end-to-end tests and static controls. The selection depends on the risk and the type of change.

## 2. ATDD: before implementing the story

For each user story, QA or an independent role MUST:

1. read the request and the approved story;
2. derive acceptance scenarios from the criteria;
3. identify the relevant positive, negative and boundary cases;
4. map each criterion to a test or a checking method;
5. check that the scenarios test behaviour, not an assumed implementation;
6. protect the approved version of the tests.

Acceptance scenarios must be available before declaring the implementation complete. When feasible, the automated tests are written before the implementation.

### 2.1 Interface contract before the tests

QA cannot write useful tests before the code exists if it does not know where to enter the system. When the story introduces or modifies an observable boundary, the order is:

1. approved acceptance criteria;
2. an **interface contract** proposed by the architect/orchestrator, in the story's technical plan (03 §1.2): the observable entry point the tests will use. By default, the system's external boundary:
   - HTTP/API: method, route, payload, codes and response shape;
   - CLI: command, arguments, output and exit code;
   - UI: flow and agreed stable selectors (for example, `data-testid`);
   - library: minimal public signatures;
3. acceptance tests written by QA against that contract.

Acceptance tests MUST exercise behaviour through the interface contract, not internal details. If the programmer needs to change the contract, the task becomes `BLOCKED` and is resolved through change control; the programmer does not adapt the tests. If the contract cannot be defined because of real uncertainty, a Spike runs first, and its result is precisely the contract.

### 2.2 Confirmed RED

A test that already passes before the change does not verify the new code: it may not be exercising the behaviour at all. The red step shows that the test is able to detect the missing functionality.

Before a story becomes `Ready`, QA MUST run the acceptance suite against the base branch and record that **each new test fails for the expected reason** (for example, "404 on `/notifications`", not "import error" or "timeout"). A new test that passes against the base is considered defective until justified. This record (`acceptance-baseline` in the test plan, or a CI artifact) is part of the story's DoR.

Preserved invariants run separately as technical regressions (§3.1). They may pass on base and never replace the required failing acceptance tests.

Confirmed RED also requires:

- that **all** the new tests were **executed**. A compilation, configuration or start-up error is not RED: it does not show that any assertion fails. Neither is a test that never ran (for example, because a serial mode stops the suite at the first failure) or a skipped test;
- that the tests do not all fail because of the **environment**: a program that is not built, a dependency or a browser that is not installed, a service that is down. They ran and failed, and still showed nothing about the feature. In Akashic Finance the nine tests of a defect failed because the binaries were missing, and the tool called it RED (BUG-011). The tool refuses it (2.26.0), and warns when only some do, or when every test fails with the same line;
- that the check is made by a **tool**, the same one in QA's environment and in CI, over the run's report. "I ran them separately" is not evidence: in the AES sandbox, QA reported a RED with two tests that never ran, and the tool caught it;
- a single exception, the **bootstrap RED**: when the base has no application code yet (the first enabler), it is accepted that no test runs because there is nothing to start. The tool only allows it if the base has no code.

The criterion → test matrix is **generated** by the same tool from the test titles and tags, together with each test's result against the base and the first line of its failure. QA pastes that output into the test plan and does not write the matrix by hand (2.1): a hand-written matrix repeated what the tool already knew and could drift from it.

In RED, the element a test waits for does not exist yet, so a long wait only delays a failure that is already known. The RED run uses a **short assertion timeout** (`AES_EXPECT_TIMEOUT`, 3 s by default in CI), which the test configuration reads; the GREEN runs keep the usual one. In aes-todo, 3 of the 6 minutes of a `qa/` PR's CI were tests waiting 15 s each for a button that did not exist yet (US-003).

While working, QA and the programmer run **only the criterion they are touching** (by its tag, for example `@US-001-AC-03`) and the item's full suite once, at the end. In aes-todo, each run of US-001's suite took 3.5 minutes and was repeated several times: running commands took 28 of the 41 minutes of OpenCode work, against 13 of the model generating.

### 2.3 Visible and holdout tests

The acceptance suite SHOULD be split (MUST in T3) into:

- **visible**: the programmer can read and run them; they give it the feedback loop;
- **holdout**: variants of the same criteria with different data and cases, stored where the programmer's environment has no access (a separate repository, a branch without permissions or an unmounted directory). Only CI and the verifier run them.

When a holdout test fails, the programmer receives the criterion ID and the observed behaviour, **not the test code**. Goal: detect implementations tailored to the visible data (hard-coded values, special branches for the test case) without removing the feedback. Indicative proportion: 20–30% of the scenarios; the profile adjusts it.

### 2.4 Characterization tests

Sometimes a new criterion describes something the code **already does** (for example, the same error message in the create form that the new story requires in the edit form). Its test passes against the base, so it cannot show RED, and the rule of §2.2 would reject it along with the whole set.

Those tests are **characterization** tests: they document existing behaviour. Rules:

- they live in the suite of the story that **owns** that behaviour (with its tag, for example `@US-001`), and carry the new criterion's ID in the title for traceability;
- they run in the regression suite from the moment they are merged;
- the new criterion states "Checked with: regression of <ID>" and does **not** appear in any task's criteria file (§12), because it has no tests of its own to run;
- QA marks them as such in the plan, and the human owner approves them with the rest.

Tags that CI does not run are not invented: a test that never runs verifies nothing.

### 2.5 Data isolation

Acceptance tests run in parallel and share data (the same database, the same period, the same list). Each test MUST:

- create its own data and look it up by something only it uses (a unique marker in a text, its own period);
- not compare global totals or counts that other tests may change while it runs;
- not depend on the order of execution or on what another test left behind.

A test that sometimes fails is not noise: it is a High severity defect (02 §9) if it runs in the main branch's regression suite, because it can turn it red for everyone.

### 2.6 Absences after a positive anchor

An assertion that something is **not** there (an error message, a button, a row) passes trivially if it runs before the page or the response has loaded. It is checked after a positive anchor: first something that proves the expected state was reached, then the absence. In aes-todo, a test of US-002 passed without proving anything until review asked for the anchor.

### 2.7 Time in tests (2.7.3)

A test whose result depends on how fast the machine runs is not a test: it turns unrelated changes red at random, and with automatic merge (07 §10) a false red stops everybody. Logic that depends on time (a lockout, an expiry, a countdown, a timeout) **takes the clock, or "now", as a parameter**, and its tests pass a fixed one. The arithmetic is a pure function tested without a clock. A browser test controls time with the browser's clock (Playwright's `page.clock`) and never waits for real time. Two cases from aes-todo:
- a server test set a lock to "now + 0.2 s" and read it in a second query, which a slow CI runner did after the lock had expired (BUG-008, red on a PR that only changed the backlog);
- an acceptance test assumed that installing the browser's clock stops it, when only pausing it does (US-025).

The guard rejects a new test line that sleeps or sets a sub-second offset from "now" (Rust's test modules included). Polling for a server to come up, in fixtures and verification scripts, is not checked. A wait the human has looked at, such as a timeout test with a wide margin, is approved like a marker.

## 3. TDD: during implementation

For new or modified logic where practical, the programmer SHOULD follow:

1. **Red:** create a focused test that fails for the expected reason.
2. **Green:** implement the minimal change to make it pass.
3. **Refactor:** improve the structure without changing the behaviour, keeping all tests green.

Mechanical TDD is not required for changes where it does not yield a useful test (for example, some visual changes, documentation or configuration). In those cases the alternative verification method is documented.

### 3.1 Property-based tests (2.6)

Every function that **normalizes, validates, parses, serializes or compares** data has, besides its examples, a property-based test: the tool generates hundreds of inputs and looks for one that breaks a stated property. Typical properties:
- what is accepted can be stored and read back unchanged (round trip);
- two values the comparison considers equal normalize to the same thing;
- what validation accepts, the next step does not reject;
- a function never panics or throws on any input of its type.

In aes-todo, comparing a username with Unicode lowercase against ASCII storage let the Kelvin sign through (US-002, F-2). A property test (everything the login accepts, the registration stored the same way) finds that kind of defect in seconds, with no one having to think of the case. The design note names the property, and the stack recipes name the tool for each language.


### Mandatory risk and property review
At design, record approved behavior, applicable domains, invariants, generators,
independent oracle and a counterexample in the existing technical plan. Include
conservation and rounding, persistence, cancellation, retries and ordering where
applicable. Escalate undefined behavior to the owner. Never infer the oracle from
production code. For state changes compare sequences with a simpler reference model.
At design and after staging all task changes, the orchestrator runs
`python3 .claude/scripts/aes-risk.py <base-ref> "<approved behavior>"` from the
task root. Pass each earlier or architect-identified domain via repeated
`--raise-risk money|state|boundary|validation`. Keep the higher policy and
union of signals. Recheck added scope before closing. Missing evidence blocks
closure. For code without a meaningful property record why and obtain verifier
agreement. For a boundary candidate the architect identifies an isolated local
data transformation and synthetic inputs or records why inapplicable. The
verifier confirms the decision. A candidate alone never launches a campaign.
QA separates new behavior and defect reproducers (existing RED tool, expected
reason mandatory) from preserved invariants (separate native test suite, may
already pass). Never count baseline green as RED or skip a criterion. Investigate
unexpected failures separately. Run both suites green on final code, persist
minimal counterexamples and record the replay command. Verifier checks both
reports, risk changes and independent expected results.


### Sequence and mutation checks after GREEN
For changed rules with persistent state, retries or interacting operations,
QA specifies commands, preconditions and observable invariants. The programmer
uses the stack's property framework to generate valid sequences and compares
each step to an independent model (for example, a journal instead of a balance
counter). Include repeated and distinct identities with equal payloads. Record
the seed and preserve minimized failures as ordinary regression tests.

For changed business decisions or state transitions, the verifier runs the
focused suite on a clean baseline, then challenges each changed invariant with
a plausible single behavioral change in a disposable copy. Use the profile's
runner (`aes-mutate.py` in the reference profile), the stack's mutation tool or
a reviewed local fixture. Never mutate the working tree or
accept arbitrary commands from proposals. Reuse dependencies, isolate outputs
and rerun the clean control. Only a relevant assertion failure counts as caught.
A survivor requires a stronger test or recorded proof of equivalent behavior.
Build errors, timeouts, stale binaries and zero matching tests are inconclusive
and must be resolved before claiming success. Record target, baseline revision,
seed, result and replay command. Reuse evidence only for identical inputs.
This is a focused check at closure, never a full campaign on each push.


### P3 local robustness campaigns
The architect names the changed pure parser, decoder or serializer, its round-trip
or domain invariant, synthetic seeds and reviewed libFuzzer executable in the plan.
The verifier checks applicability even when automated classification missed it.
For unrelated changes record why no target applies. For an applicable change run
`python3 .claude/scripts/aes-fuzz.py task <binary> <seed-directory>` after GREEN,
then use `closure` on the integrated revision before closure. Use `scheduled`
for separate maintenance runs only. The budgets are 15, 60 and 600 seconds.
Do not repeat unchanged campaigns on push. Key evidence by source revision,
target digest, seed set and phase. Rebuild the target after source changes.
Use trusted local CPU-only adapters, never network clients, production data or
generated shell commands. Linux user systemd limits the campaign to 80% of
one core, 1 GiB and 32 tasks. One campaign per user runs across checkouts.
Keep build work under existing project controls. The runner shares only
successful corpus entries between worktrees in the same Git repository.
Exit 75 defers under pressure. Missing isolation or instrumentation, timeouts
and resource failures block evidence. Do not count them as product defects.
Replay a saved failure on the exact target, reduce to a minimal example and
add a regression before closing. A passing campaign proves only the tested
invariant for the explored inputs. Never use it to skip independent review.

### 3.2 Test code is code: shared helpers (2.6.2)

A helper that two test files need (signing in, a field's locator, the accessibility report, the test server) lives in **one** shared module of its suite (for Playwright, `tests/acceptance/support/`; for Rust's integration tests, `tests/common/`) and is imported. Copied, every new suite drags the previous one's helpers along: in aes-todo, seven helpers were repeated in two to four acceptance files, and a one-point story's `qa/` PR had 633 lines of tests, which makes the PR longer to read without testing anything more (US-003). The guard fails a change whose new top-level helper already exists in another test file of the same suite (05 §10); moving it to the shared module is a `struct:` commit.

## 4. Test layers

The project profile defines tools and commands. In general:

- **Unit:** isolated logic and edge cases.
- **Integration:** persistence, services, queues, APIs and boundaries between components.
- **Contract:** compatibility between consumers and providers.
- **E2E:** user flows that cross the relevant layers.
- **Acceptance:** the user story's criteria.
- **Regression:** existing behaviour that could be affected.
- **Non-functional:** security, performance, accessibility, resilience or other qualities according to risk.

Not every story needs every layer. Leaving out a relevant layer must be justified.

## 5. Protecting acceptance tests

The tests that express approved acceptance criteria are an independent contract and MUST be technically protected.

The programmer agent:

- may create and modify the unit/integration tests of its own change, within scope;
- may NOT modify or delete the protected acceptance suite to get a green result;
- may not change the workflows or CI configuration that run those tests.

Changes to protected tests require an approved change to the requirement or a demonstrated test fix, an independent review and the approval of an authorized owner.

CI MUST run the protected suite taken from the protected branch (or verify its integrity against a manifest stored there), never the version present on the agent's branch. This is a layer L3 control (06 §9). CODEOWNERS, branch protection, read-only mounts and separate repositories complement it.

Trusting the programmer's prompt is not enough, and neither are its harness's permissions: a permission that denies editing a file does not prevent writing it through the terminal.

## 6. Checking tests

If a test fails, the team must classify the cause before changing code or test:

- implementation defect;
- defect in the test;
- contradictory or incomplete requirement;
- environment/configuration;
- external dependency.

The agent must not delete, disable, weaken assertions or change expected data to hide a failure. Fixing a test is legitimate only if it is shown that the test contradicts the approved requirement or is technically wrong.

A **flaky** test (fails without a code change) is technically wrong. It is recorded as a defect (02 §9), QA fixes it through the authorized flow for protected tests, and its check is not a RED but evidence of stability: the number of runs that failed before and a series of runs without failure afterwards (the profile sets how many; for example, 10). Its fix does not change what the test requires.

## 7. Static quality and security

The project profile must declare the applicable tools and thresholds: formatting, lint, types, static analysis, dependencies, secrets, vulnerabilities and migrations. The thresholds must be reasoned for the project; AES does not impose a universal coverage percentage.

Changes that affect authentication, authorization, personal data, payments, secrets, trust boundaries or migrations require a reinforced review and the relevant negative tests.

**Static application security testing** (SAST, with rules mapped to OWASP and CWE) SHOULD run in each task's CI over what the task changes:

- a **new** high-severity finding in the diff fails the task: it is a finding of the task (a `FAIL` cycle);
- a new lower-severity finding and **pre-existing** findings do not block the task: the orchestrator records them as defects with a severity (02 §9), and the stabilization gate does the rest;
- a false positive is suppressed in the tool's configuration, with a reason, and like any guard marker it requires human approval (05 §10).

Checking dependencies for known vulnerabilities follows the profile's policy.

If the project has an interface, a **deterministic UI detector** (contrast, legibility, overflow, basic accessibility, deviations from the project's visual system) SHOULD run in each task's CI over the interface files it changes. While the project has not decided which rules block, its findings are noted in the PR and the orchestrator records them as defects; afterwards, the rules the profile declares blocking fail the task, like SAST. An agent's design reviews (critiques, style scores) are findings, not evidence (00 §7).

### 7.1 Code review: deterministic scaffolding and a second review

An agent's review of a diff depends on its attention: nothing forces it to read every file, and its checklist is the same whatever the language. The deterministic part of the review is given to a tool (in the reference implementation, Open Code Review at a fixed version), as with every control that can be code (00 §7):

- **Which files are reviewed:** every file of the diff is either reviewable or excluded with a reason (binary, generated, dependencies, an unsupported type). The verifier records each reviewable file as reviewed or skipped with a reason, and its report gives the **coverage** (total, reviewed, skipped, rate). Test files are reviewed too, with the verifier's own checklist, even if the tool leaves them out: weakened, disabled or tautological tests are what an agent's diff hides best.
- **The checklist of each file:** the rules of its language plus the **project's rules** (level-1 principles, 10 §3, and the conventions the linter does not catch), versioned in a protected path. The orchestrator writes the project's rules at inception (01 §2.3).
- **The same checklist, before and after.** The programmer reads the checklist of the files of its surface before writing code; the verifier reviews the diff with it. That way the checklist prevents defects instead of only finding them, and it costs a read, not another pass of a model.

This mode calls no model: the reviewer is the role that already reviews (the verifier), with its model. It adds no cost and sends no code anywhere.

Every task MUST receive a local **second review** before its verdict. It SHOULD start when the PR is published, at the same time as CI, so nobody waits for it. Pushes MUST first run the applicable deterministic checks on an isolated snapshot with persistent build caches. Cache hits never replace checks. GitHub runs the authoritative checks after push. The verifier reconciles findings in one report before issuing its verdict. A second review does not require repeating the file checklist or the manual test. A local reviewer MUST reuse results for the same commit and context, review subsequent corrections incrementally, and repeat the full review when the base, context or history invalidates the earlier range. It MUST retain unresolved findings across partial reviews and check the reviewed commit before publishing PASS. Its value is independence, so its model SHOULD be from a family that is neither the programmer's nor the verifier's; the profile records which one it uses, and it may change it according to the budget. Each run costs tokens and sends the diff to that provider (06 §6.2). Its findings are treated like any reviewer's, with one difference, because the severity a model gives is a claim and not a fact:

- an unresolved **critical** finding blocks local PASS or fails the task's CI. If it is real it is a `FAIL` cycle; if it is a false positive, the human dismisses it for the reviewed commit and finding locally or with a CI approval label, validated like the others (06 §8), and a new commit removes it. No agent clears a critical one. A finding that only claims the code does not build fails nothing: the build is a check of its own and decides that with a compiler, not a model;
- **high** and **medium** ones go to the verifier as points of attention, which it confirms with evidence or refutes. A refutation is recorded with its reason and the code it rests on, and it holds while that code is there (2.25.0): the finding is not raised again, not even by a full review. When that code changes, or the finding comes back with a higher severity, it is open again. Who wrote the code does not refute its findings. A confirmed one is a verifier finding and 02 §9.3 decides: a task defect of Medium or higher is a `FAIL` cycle before merging;
- **low** ones are discarded or recorded as Minor defects.

An incomplete local review blocks PASS. The verifier still checks the task independently.

A CI step that is skipped is not a control. Reading the log of a passing run (§9) is how a step that silently never runs is detected: in aes-todo, the SAST step had been skipped on every run since it was added, because an unset CI variable made its condition false.

## 8. Coverage and mutation testing

Coverage is a signal, not proof of quality. The percentage must not be optimized at the expense of meaningful assertions.

Mutation testing SHOULD be applied to critical logic, authorization, sensitive calculations and areas where it matters to know whether the tests detect defects. Its use can be selective because of cost.

## 9. Evidence

Results are recorded with the command, status (`PASS`, `FAIL`, `NOT RUN`, `BLOCKED`), the relevant environment or version and a summary. Tests reported as run without output or verifiable evidence are not accepted.

Valid evidence is the output captured by CI or by a tool that runs the command and records its real output (for example, the `exec` pattern of Showboat described by Simon Willison). Recording the real output, instead of what the agent expected to happen, discourages faking results. Text written by an agent about what it ran is not evidence.

A green check does not prove that what was expected ran. CI MUST print what it ran (branch type, item, criteria or tags, number of tests), and the orchestrator and the human confirm it in the log before considering the gate passed. In the AES sandbox, a close went green without running a single test of its story.

Claims about the repository are checked at their source (00 §7).

**Evidence to look at (2.6).** The owner's review moves from reading the code to looking at evidence (00 §8). CI records the acceptance tests of the item's criteria with a trace (screenshots of each step, network, console), and the PR gets one comment that maps each criterion to its test and to that evidence. The verifier's report adds what it observed in its manual test. This complements reading the code; it does not replace it. The PRs stay small (04 §3) precisely so that reading them remains possible.

## 10. CI guard: change surface and cheating detector

CI MUST include a guard that, at least:

1. **rejects changes to protected paths** (acceptance suite, specifications, CI, agent configuration, hooks, `AGENTS.md`/`CLAUDE.md`);
2. **compares the diff with the task's change surface**, read from the protected branch;
3. **rejects changes to dependency manifests and lockfiles** without approval, or, with the two ends of an item, when what comes in is not safe or could not be looked up (06 §8);
4. **detects deleted test files**;
5. **looks for cheating markers in the added lines**:

| Signal | Examples |
|---|---|
| Skipped tests | `.skip(`, `xit(`, `xdescribe(`, `@Disabled`, `@Ignore`, `#[ignore]`, `pytest.mark.skip`, `[Fact(Skip=` |
| Silenced analysers | `eslint-disable`, `@ts-ignore`, `@ts-expect-error`, `# type: ignore`, `#pragma warning disable`, `noqa` |
| Swallowed errors | empty `catch {}` or `catch (e) {}`, `except: pass` |

A match is not always cheating, but it always requires a justification in the task report and an explicit approval by someone other than the programmer. The profile adds the patterns of its own stack.

It also **rejects a new test helper that another test file of the same suite already declares** (2.6.2, 05 §3.2), on task branches and on `qa/` branches; the human can approve it like a marker.

Two refinements learned in practice:

- **Dependencies** include package sources and local tools, not only manifests: changing where packages come from is as sensitive as changing a package (for example, `nuget.config`, `.npmrc`, `pip.conf`, `global.json`, tool manifests).
- **Code generated** by tools (for example, migrations) contains markers nobody wrote by hand. If the guard excludes it from the search, the exclusion MUST be narrow: a known location **and** the generation header, so that a hand-written header in another file does not hide a marker. Excluded files are listed in the output for the verifier.

Coverage of the touched files SHOULD be compared with the baseline; a drop is treated like a cheating marker.

## 11. Agentic manual testing

All tests passing does not guarantee that the program starts or that an interface element is visible. For T2 and T3 with a user interface or an API, the verifier MUST start the application and exercise the criteria's flows with the appropriate tool:

- APIs: development server and real requests (`curl` or equivalent);
- web interfaces: browser automation (for example, Playwright) with screenshots;
- **desktop apps** (2.14.0): the real, built app, driven through its accessibility tree or its framework's own driver, with screenshots. For a web view (Tauri, Electron), WebDriver: `tauri-driver` on Windows and Linux, Playwright for Electron. For a native toolkit, the framework's harness where it has one (egui's `egui_kittest` on AccessKit, Slint's testing backend, Qt Test), or the platform's accessibility API (AT-SPI on Linux, UI Automation on Windows, Accessibility on macOS). On a Linux runner without a screen, a virtual one (`xvfb-run`);
- CLIs and libraries: real execution, with temporary scripts outside the repository.

**A desktop app chooses its driver at inception**, in the stack's ADR, and wraps it in the same kind of short commands the verifier has for the web (2.14.0): start the app on its own temporary data, steps in words, a screenshot, stop. `aes-probe.sh ui` runs the project's driver when `AES_UI_DRIVER` names it (the same steps: `click`, `fill`, `expect`, `shot`…), so the verifier's commands do not change. Until the driver exists, a T2/T3 task with a desktop interface ends `BLOCKED`, like any task without its manual test. Logic kept out of the interface layer keeps most criteria testable without a window, but not the manual test.

Outputs and screenshots are attached to the verification report. A defect found this way is classified (02 §9.3): if it belongs to what the task adds, it is a `FAIL` cycle; if not, it is recorded as T1 with a severity and fixed with RED/GREEN, so that a permanent automated check remains.

**Each kind of change has its own proof (2.26.0).** Green tests say what they check, and each kind of change fails in its own way. The task declares the proof it must end with (`Proof:`), the diff adds what it gives away, and a script refuses to record a `PASS` whose report does not have it:

| What the change does | What proves it |
|---|---|
| Changes what the user sees (`ui`) | A screenshot of each screen or state that changed, **opened and looked at**. In Akashic Finance, a focus ring over the text and a button under the scroll bar passed every test (BUG-011, US-003) |
| Writes data (`data`) | The stored record read back after the action, not the message on the screen; and how many rows changed, so that one that changes too many is seen |
| Promises to be faster (`speed`) | The same command on both commits, in turns, five runs or more, with the median, the range and what bounds it. One run is not a measurement, and a difference smaller than the variation between runs is no difference |
| Promises to change nothing (`same`) | The output of the base and the branch, compared by a tool |

Two kinds of work start with their proof, before any code (2.26.0). **A change of structure** first fixes today's behaviour with a check that passes on the base, and deletes before it moves or adds. **A change for speed** first measures where the time goes, and stops when the measurement says the goal is met or the change made no difference.

One that does not apply says why. And every report, of any role, says **what it did not check**: the human decides with that, and a green result over something nobody looked at hides it.

Additional rules:

- **No manual test, no `PASS`.** If the track requires it and the verifier could not do it, the result is `BLOCKED`, not `PASS`: automated tests, even passing, do not replace it. In the AES sandbox, a verifier skipped it because "the acceptance tests already use real servers".
- Manual testing uses **different data** from the automated tests.
- Servers are started and stopped with a tool that **always** stops what it started and only that, on its own temporary data, and that fails if the port is already in use instead of reusing someone else's server (06 §10).
- **The verifier has its own tools for it, made of short commands** (2.7.2). Starting and stopping the servers is one command each. An API request is one command, and it keeps a user's session between requests. An interface flow is written as steps in words (go to, fill, click, expect text, screenshot). The verifier writes no script: in aes-todo, a long script written to a temporary file was refused by the environment's command check, and the task had no manual test (US-004). These tools are the verifier's and the demo's; the programmer and QA prove their work with tests.
- **A refused command is a `BLOCKED`, never a rewording.** Renaming a field, disguising a value or splitting a command to get past a control is an agent failure, not a workaround (aes-todo US-004).
- In a **re-verification** after a `FAIL` cycle, all the automated evidence is checked again (the new commit's CI or a re-run, 06 §9), but the manual test covers what the cycle changed plus a short regression pass over the task's main flows.

## 12. What CI runs in each phase

CI decides which tests to run by branch type and target branch (`dev` or `main`, 07 §7). The profile sets the branch names; the intent is this:

| Phase | What it runs |
|---|---|
| Specification of a T1 with a verification command | The command, which **must fail** (RED), unless "no RED" was approved |
| An item's acceptance tests (`qa/<ID>`) | The item's tests, which **must run and fail** (RED, §2.2) |
| Task | Guard + validations + the criteria the task declares (or the whole item, if it is the last task; with `none`, only the technical tests and the regression, 04 §3) + regression |
| Item close | The whole item, which **must run and pass**, + regression |
| `dev` and `main` | Regression of every item closed on that branch |
| Release (`dev` → `main`) | Full regression + stabilization gate + `main` contained in `dev` (07 §8) |
| Back-merge (`main` → `dev`) | Full regression of `dev` |
| A PR into `dev` with only documents (a specification, a close, a T0; 2.25.0) | Everything of its phase except the build, the tests and the audit |

Rules:

- **Only documents** (2.25.0). A script of the protected branch decides it from the diff, never the PR or its author: every changed file is prose, a surface or a criteria file, and none is read by the product or by a verification command. A task, a `qa/` branch, a hotfix or a release never qualifies. The item's acceptance ran on its tasks' PRs, and the push to `dev` after the merge runs the whole regression with the item in it: a red `dev` after a close is corrected before anything else is merged.
- Each task's criteria file is read from the **protected branch**, like the change surface.
- The regression suite includes the acceptance tests **and** the verification commands of every closed item.
- A **verification command** is a criterion that is not checked with an acceptance test (configuration, tools, scripts, build). It is a versioned script in the item's protected path that exits with code 0 if the criterion is met. It is treated as a protected test: whoever writes the tests writes it, the human approves it and CI runs it from the protected branch. Its name says which criterion it checks: `<ID>.verify` (the whole item), `<ID>-AC-NN.verify` or `AC-NN.verify` (one criterion, which can then be listed in a task's criteria file) and `BUG-NNN.verify` (one defect).
- Between merging an item's last task and merging its close, nothing else is merged into that branch (`dev`, or `main` in a hotfix): during that interval the regression suite does not include the item yet.
- The list of items in regression is a versioned file. It travels with releases and back-merges, so `main`'s regression covers what was released and `dev`'s, everything integrated.

## 13. Feedback speed

Agents run the same commands many times: a slow suite is paid on every run, by every role, and it keeps the human waiting between gates. In aes-todo, US-001 spent 28 of the 41 minutes of OpenCode work running commands, against 13 of the model generating, and each task's CI took 7 to 9 minutes. Speed is designed, like quality.

**General principles** (any stack):

- **Build once, reuse it.** CI builds once and every later step uses that build; the acceptance fixture starts the server already built, never compiles it per test.
- **Cache dependencies and builds** in CI, keyed by the lockfile.
- **CI does not depend on a public registry's limit** (2.26.0). Anonymous pulls are counted by address, and hosted runners share theirs, so a check fails with nothing wrong in the change and somebody runs it again. CI keeps its own copy of each container image it uses, refreshed on a schedule, and falls back to the source and its mirrors.
- **Run what you touch.** While working, only the tests of the criterion or the module being changed; the full suite once, at the end (§2.2).
- **Start servers once per run**, not once per test, when data isolation (§2.5) allows it: each test creates its own data, so they can share a server.
- **Parallelize only what is isolated.** Parallel workers with shared data produce flaky tests (§6). Tests that are isolated (§2.5) run in parallel, with one server per worker on a port of its own (the base port plus the worker's index, or a free one). A suite held to a single worker by a fixed port pays for it on every run: in aes-todo the acceptance suite took 3 of the 5.5 minutes of a task's CI (BUG-008, 2.7.4).
- **A rule about the code goes in the linter.** A rule about the code itself (the width of comments, a forbidden import, a naming rule) is checked by the stack adapter's lint, so `validate.sh` catches it on the role's machine. A `.verify` that checks such a rule only runs in CI: in aes-todo, a 103-column comment cost a FAIL cycle that `validate.sh` would have caught in seconds (BUG-008, 2.7.4). When a defect's `.verify` checks a rule about the code, the same rule goes into the adapter (a `spec/` PR, §14).
- **Run each check once, where it is cheapest** (2.25.0). The role's gate runs the tests the task can break. The pre-push refuses only what takes seconds: the merge into the target, the surface, the format. CI runs everything, and it is the evidence. A copy of CI's whole job before each push repeats it: in Akashic_finance, 57 of those runs took 270 minutes and found 6 failures.
- **Measure it.** The metrics separate the model's time from the commands' time (09 §6); a retrospective that sees commands dominate proposes a feedback rule, not a different model.

**Feedback budget.** The profile sets it, for example: a focused test under 30 seconds, the item's acceptance suite under 2 minutes, a task's CI under 5 minutes. It is a target, not a gate: when a retrospective finds it exceeded, the fix is a feedback rule in the project (a cache, a reused build, a fixture change), tracked like any other control (09 §3).

**The project's feedback rules.** The `aes-harness` skill (2.8.0) holds what earlier projects learned late, as a checklist: CI under the budget, the checks CI would run caught locally, tests that do not flake, parallel work without collisions, the platform set up. At inception, once the stack is chosen, the orchestrator translates the principles into concrete rules for that stack and writes them in the profile (for example, for Rust: a build cache in CI, `cargo build` once and the binary reused by the acceptance fixture; for .NET: `dotnet build` once and `--no-build` afterwards). EN-001 builds the CI and the fixture by them. They are the project's rules, not AES's.

## 14. The stack adapter: CI for any stack, closed by default

The methodology does not depend on the language, so nothing in AES's controls may either. Everything that depends on the stack lives in one place of the project, the **stack adapter**, with a fixed contract:
- what the project uses: its package ecosystems and its source languages;
- how each one is installed;
- how everything is validated (build, lint, tests);
- how a task's change is tested: only the parts it can break, and those that depend on them (2.25.0). The role's gate runs it when the programmer ends, so a failure costs a correction and not a CI cycle. When it cannot tell what a file affects, it validates everything;
- how each ecosystem's dependencies are audited;
- which tools that needs.

CI and every role run the same adapter, and the two workflows that need the stack (the PR's and the scheduled audit) share its installation, so they cannot disagree.

The adapter is checked against the repository by a script of AES, and the check **fails closed**:
- an ecosystem or a language present in the repository and not declared;
- a declared ecosystem without an audit;
- no way to test a task's change;
- a tool the adapter needs that is not installed.

Any of these stops CI with the exact fix, before anything can pass green without having been checked. A path that is not the product (a one-off script, vendored code) is exempted explicitly, with a reason. The ecosystems and languages AES can recognise are a table of AES's; adding a row is a change to AES, proposed by the project, never a silent gap.

**Libraries and frameworks are not the stack.** A new UI library, a framework inside the same ecosystem or a new package changes nothing: the ecosystem's validate and audit already cover it. Only a new **ecosystem** (another package manager, a native mobile folder) or a new **language** changes the adapter. Then it changes **first**, in a specification PR, before the code that brings it, and the design note of the task that introduces it says so.

**When it is written.** At inception, from the stack's ADR (01 §2.3), and the walking skeleton (EN-001) proves it end to end on its first CI run. Stack failures then surface in the first hour of the project, not halfway through a story. In aes-todo before 2.5, the stack was adapted by hand in four places. A weekly audit that did not install the Rust auditor would have reported no vulnerabilities without auditing anything, and an audit skipped lockfiles it did not know. Those are failures of the method, not of the stack.

The recipes per ecosystem (Node, Rust, .NET, Python, Ruby, Go, PHP, Java and Android, iOS, Flutter, Elixir, C and C++, assembly) are starting points in the reference implementation's `aes-stack` skill. The contract is the rule; a recipe is an example.

## 15. The audit of the whole product (2.19.0)

Every review of the cycle (the guard, the SAST, the second review, the verifier) looks at one change. Some problems only show when changes pile up, and none of those reviews sees them:
- drift from the architecture and the recorded decisions;
- the same problem solved in two ways;
- a weakness spread over several files;
- a path that got slow little by little;
- code nobody calls.

The project audits the product as it stands:
- **When:** before every release, and, if the project wants, every N closed items. A release does not leave with an open Critical finding. Its open Major findings are fixed, or kept by an explicit decision of the human.
- **A deterministic pass over the whole repository**, not over a diff:
  - static security analysis with the project's rules;
  - the dependency audit;
  - duplication;
  - size;
  - the stack's own checks (layer rules, unused code), if its adapter has them.

  Its numbers are compared with the previous audit's.
- **An auditor role**, read-only like the verifier, with evidence it produces itself. It covers:
  - security over the whole product: every entry point and its authorization, input at the boundary, secrets and personal data;
  - conformance with the architecture, the ADRs and the design catalogue;
  - performance, measured where it can be;
  - dead code.

  A model family other than the programmer's is **recommended, not required**: it audits that family's code.
- **Findings with evidence and severity (02 §9).** They become the project's backlog items: defects with severity for behaviour, chores for what has no behaviour. A finding whose cause is the methodology's harness goes to the methodology (09 §2). Taste is not a finding. A finding is one of these: a violated decision, a real risk, a measured cost, or a duplication with a concrete cost.
