# RFC-009 — AES 2.5.0: a stack contract that fails closed

**Status:** Accepted (2026-12-06).
**Base:** AES 2.4.1
**Expected change type:** MINOR, with a one-time migration per project (below). Upgrading has no effect until the project adapts the new seeds and applies the workflow seeds.

## Problem

The owner's words, after a week of fixing CI for Rust: *"the methodology is the insurance that stops the models' hallucinations and gives strict control; if it fails because of the stack, it is money and time lost… with Ruby and React Native, or assembly one day, or a new library halfway through, the CI must not fail because of it."*

What made the stack fragile was not that AES knew Rust:
- **The adaptation was spread over four places by hand:** `ci/validate.sh`, `ci/audit.sh`, the STACK section of `aes.yml` and that of `aes-audit.yml`. In aes-todo the last two disagreed: the weekly audit did not install `cargo-audit`.
- **When something was not adapted, it failed open.** The audit seed skipped lockfiles it did not know and tools that were missing, so a weekly job would have reported "no vulnerabilities" without auditing anything. With Ruby or React Native it would do so today: nothing would audit `Gemfile.lock`, `Podfile.lock` or Gradle.

## Decision

**AES's controls know no language.** Everything stack-dependent lives in one adapter of the project, with a fixed contract, checked by AES and closed by default.

- **`ci/stack.sh` (the project's seed).** It declares `ECOSYSTEMS`, `LANGUAGES` and `TOOLS`, and defines one `<eco>_audit` per ecosystem and `stack_validate`. `ci/validate.sh` and `ci/audit.sh` become aliases to it, so every role keeps its command.
- **`.github/actions/aes-stack` (the project's seed).** It is the only place where CI installs runtimes and tools, and `aes.yml` and `aes-audit.yml` both use it.
- **`ci/ecosystems.tsv` (AES's).** The 18 package ecosystems and 18 languages AES recognises, by the paths of their files. Libraries and frameworks are not in it on purpose, because they live inside an ecosystem.
- **`ci/stack-check.sh` (AES's, L3).** It discovers what the repository contains and compares it with the declaration. It fails on three things:
  - anything present that is not declared, nor exempted with a reason in `ci/stack.exempt`;
  - a declared ecosystem without an audit;
  - a missing tool.

  Each failure names an example file and the fix. It runs in CI right after the setup, and in `aes-doctor.sh`.
- **The guard and the CI context** take the dependency files from the same table, with the old list as fallback.
- **When the adapter is written and changed:**
  - at inception, from the stack ADR, proven by EN-001's first CI run (01 §2.3 item 13);
  - mid-project, **before** the code that brings a new ecosystem or language, in a `spec/` PR. The design note says so, the DoR checks it, and the programmer reports BLOCKED if it meets an undeclared one.
- **`aes-stack` skill (core, orchestrator).** It holds the contract, the non-negotiable rules (nothing optional in silence, the audit audits, the same commands locally and in CI) and recipes for Node, pnpm, Yarn, Rust, .NET, Python, Ruby, Go, PHP, Gradle/Android, Maven, iOS, SwiftPM, Flutter, Elixir, C/C++ and assembly, with OSV-Scanner as the fallback auditor.

### What it answers

| The owner's case | What happens |
|---|---|
| A new library (Material UI, Ant Design, Chakra…) | Nothing: the ecosystem's validate and audit already cover it |
| A new stack in a new project (Ruby + React Native) | The orchestrator writes the adapter at inception from the recipes. EN-001's CI proves it in the first hour |
| A new language mid-project (a Python script, a native iOS folder) | CI fails on the contract with the fix. The adapter changes first in a `spec/` PR, or the path is exempted with a reason |
| A stack AES does not know (assembly with a rare package manager) | The language is already in the table. A missing package manager is a proposed row for AES, never a silent gap |

## Checked on aes-todo

- **With the seed's adapter** (npm only): the check fails, naming `cargo` (`src/server/Cargo.lock`), `rust` and `sql`.
- **With aes-todo's adapter** (npm + cargo, typescript, javascript, rust, sql):
  - the contract is OK;
  - with `--tools`, it fails on the missing `cargo-audit`;
  - the audit runs npm in both folders and fails on `cargo audit` without the tool.
- **A Python file added mid-project:** the check fails. Exempted with a reason, it passes.

## Migration of an existing project (one T0, with the `aes-stack` skill)

1. Port `ci/validate.sh` into `stack_validate`, the audit into one `<eco>_audit` per ecosystem, and the STACK sections of both workflows into `.github/actions/aes-stack/action.yml`.
2. Replace `ci/validate.sh` and `ci/audit.sh` with the new aliases, from their `.aes-new` copies.
3. Run `bash ci/stack-check.sh --tools` until it is green, then apply `aes.yml.aes-new` and `aes-audit.yml.aes-new` with `aes-workflow.sh`.
4. Check the `.verify` files that read the old STACK section: `install-aes.sh --upgrade` lists them.

## Not adopted

- **Stack packs maintained as code inside AES**, one per framework. They would be the maintenance burden the owner wants to avoid, and a framework is never the stack. The recipes are a reference, and the contract is the rule.
- **Guessing the commands from the files** (an automatic `npm run lint` whenever a `package.json` exists). A guess that passes is the failing-open this version removes.
