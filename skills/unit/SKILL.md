---
name: unit
description: Use when implementation is complete and unit tests need to be added and run as a quality gate. Called by /ship or standalone after implement. Detects the test runner and follows TDD to verify new behavior.
---

# unit

Detects the test runner, adds unit tests for changed behavior (TDD), runs the suite, and gates on pass.

## Usage

```
/unit TICKET-KEY
```

Prerequisites:
- `status.implement == pass`
- `repo.json` with at least one `repos[i].in_scope == true` carrying a `working_path`

## Steps

Run steps 1–5 **for each repo** in `repo.json.repos` where `in_scope == true`. Use that repo's `working_path` (set by `implement`) as the working directory; for older runs that predate `working_path`, fall back to `worktree_path`. Repos marked `in_scope: false` are context-only and skipped here.

### 1 — Detect test runner (per repo)

In the repo's `working_path`, look for:

| Signal | Runner | Run command |
|---|---|---|
| `*.csproj` with xUnit/NUnit/MSTest | dotnet test | `dotnet test` |
| `package.json` (JS/TS) | see JS table below | `npm test` if `scripts.test` is set, otherwise the engine's CLI |
| `playwright.config.*` (unit mode) | Playwright | skip (handled by e2e) |

#### JavaScript / TypeScript engines

When a `package.json` is present, scan **`dependencies`, `devDependencies`, `peerDependencies`, AND `scripts.test`** (and other `scripts.*test*`) for any of the following — a project may have more than one (e.g. `jest` for unit + `playwright` for e2e); pick the one that matches the changed source files. Also check the package manager (`packageManager` field, lockfile: `package-lock.json` → npm, `pnpm-lock.yaml` → pnpm, `yarn.lock` → yarn, `bun.lockb` → bun) and use the matching `<pm> test` command when `scripts.test` is set.

| Marker (dep name or script token) | Engine | Direct CLI fallback |
|---|---|---|
| `jest`, `ts-jest`, `babel-jest`, `@swc/jest` | Jest | `npx jest` |
| `vitest`, `@vitest/*` | Vitest | `npx vitest run` |
| `mocha`, `mocharc*` | Mocha | `npx mocha` |
| `jasmine`, `jasmine-core` | Jasmine | `npx jasmine` |
| `ava` | AVA | `npx ava` |
| `tap`, `@tapjs/*`, `node-tap` | node-tap | `npx tap` |
| `tape` | Tape | `npx tape "test/**/*.js"` |
| `uvu` | uvu | `npx uvu` |
| `@web/test-runner` | @web/test-runner | `npx wtr` |
| `karma`, `karma-*` | Karma | `npx karma start` |
| `qunit` | QUnit | `npx qunit` |
| `cypress` (component testing only) | Cypress component | `npx cypress run --component` |
| `node --test` token in any script, or `*.test.{js,ts,mjs}` with `node:test` import | Node built-in test runner | `node --test` |
| `bun test` token in any script, or `bun.lockb` + `*.test.ts` | Bun test | `bun test` |
| `deno test` token in any script | Deno test | `deno test` |

**Resolution order when multiple match:**
1. Use `scripts.test` (or the most specific `scripts.*test*` matching the changed area, e.g. `test:unit`) via the project's package manager — the project's wiring is authoritative.
2. If no `scripts.test`, use the direct CLI for the engine that owns the changed files (look at config files: `jest.config.*`, `vitest.config.*`, `.mocharc*`, `ava` block in `package.json`, etc.).
3. If still ambiguous, prefer the engine whose config file globs match the changed test files.

If no test runner found in this repo: record `{ "skipped": true, "reason": "no test runner detected" }` for the repo and continue to the next.

### 2 — Identify changed code

Run `git diff main...HEAD --name-only` in the repo's `working_path`. Focus on non-test production files.

### 3 — Write failing tests first (TDD)

For each changed unit of behavior in this repo:
- Invoke skill: `superpowers:test-driven-development`
- Write tests that describe the expected behavior and **currently fail** (RED)
- Do not write implementation yet — tests must fail first

### 4 — Confirm RED on main

Run tests against the main branch to confirm they fail there. This validates tests are actually testing new behavior. In worktree mode the original checkout is still on main, so run tests there. In default mode the in-place checkout is on `<ticket.branch_name>` (read from `ticket.json`), so verify by `git stash`-ing any pending edits, `git switch <base>`, running the tests, then switching back to `<ticket.branch_name>` and `git stash pop`.

### 5 — Confirm GREEN on branch

Run tests in the repo's `working_path`. All new tests must pass. Existing tests must not regress.

### 6 — Write results

After looping through every touched repo, aggregate results into `~/.claude/daac/TICKET-KEY/unit-results.json`:
```json
{
  "per_repo": [
    {
      "repo": "acme.billing.api",
      "runner": "dotnet test",
      "total": 42,
      "passed": 42,
      "failed": 0,
      "skipped": 0,
      "new_tests": ["Tests.Billing.InvoiceServiceTests.CalculatesTotal"],
      "output_snippet": "..."
    },
    {
      "repo": "acme.billing.web",
      "runner": "vitest",
      "total": 18,
      "passed": 18,
      "failed": 0,
      "new_tests": ["src/views/__tests__/Invoice.test.ts"]
    }
  ],
  "totals": { "passed": 60, "failed": 0, "skipped": 0 }
}
```

### 7 — Gate

- If **any** repo has a test failure: set `status.unit = fail`, halt with the failing repo's test output.
- If every repo passes (or skipped with reason): set `status.unit = pass`.

## Rules

- Tests must fail on main and pass on the branch — if they pass on both, the test is not verifying the change.
- Never skip writing new tests for new behavior, even under time pressure.
- Follow TDD strictly — tests first, then confirm behavior. No exceptions.
- Do not modify existing tests to make them pass — fix the implementation instead.
