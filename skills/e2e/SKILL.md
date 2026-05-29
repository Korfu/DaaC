---
name: e2e
description: Use when implementation is complete and end-to-end tests need to be run to check for regressions, and a new test needs to be added for the changed behavior. Called by /ship or standalone. Uses Playwright with existing project credentials.
---

# e2e

Runs existing end-to-end tests for regression, then writes and runs a new test for the changed behavior. Uses stored credentials — never writes them to logs or handoff files.

## Usage

```
/e2e TICKET-KEY
```

Prerequisites:
- `status.implement == pass`
- `repo.json` with at least one `repos[i].in_scope == true` carrying a `working_path`

## Steps

Loop over each repo in `repo.json.repos` where `in_scope == true`. Use that repo's `working_path` (fall back to `worktree_path` for older runs) as the working directory. Many tickets have the e2e suite living in only one repo (typically the front-end), so most loops resolve to a single runner repo — but loop unconditionally so multi-repo cases work.

### 1 — Detect e2e setup (per repo)

In the repo's `working_path`, look for:
- `playwright.config.ts` / `playwright.config.js`
- `cypress.config.ts` / `cypress.config.js`
- `e2e/` or `tests/e2e/` directory
- `selenium` keyword

Record per-repo. If **no** repo has an e2e suite: write `{ "skipped": true, "reason": "no e2e suite detected in any touched repo" }`, set `status.e2e = skipped`, exit. Otherwise continue with the repo(s) that have a suite.

### 2 — Trust the existing credential wiring

**Do not** read, open, cat, grep, or otherwise inspect any of: `appsettings*.json`, `.env*`, `~/.microsoft/usersecrets/`, OS keychains, CI secret stores, or any file that might contain a username, password, token, or connection string. Component policy prohibits this skill from accessing those values directly.

Assume the e2e suite is already wired to pick up its credentials through whatever mechanism the project uses (env vars in the shell, secret store, test fixture, login helper, etc.). The runner is the trust boundary — your job stops at invoking it.

When writing the new test in step 4, reuse the project's existing login helper / fixture / `beforeEach` pattern instead of writing literal credentials. If no login helper exists, follow the convention used by neighbouring tests in the same suite (e.g. `await loginAs('testuser')`, `test.use({ storageState: 'auth.json' })`).

If the regression run in step 3 fails with an authentication error (401, "invalid credentials", redirect to login loop): **halt** and ask the user "Auth failed in the existing e2e suite — please verify credentials are configured in your environment, then re-run." Do not try to diagnose by reading config files.

### 3 — Run existing suite (regression check, per runner repo)

In each repo with an e2e suite, run the full suite - you can check the end-to-end tests we run in the infrastructure as a code files., e.g.:
- Playwright: `npx playwright test`
- Cypress: `npx cypress run`

 Capture pass/fail counts and failure output per repo. If any repo's existing tests fail: set `status.e2e = fail`, halt with the failing repo's summary. Do not proceed to writing new tests on a broken baseline.

### 4 — Write new test

Decide which runner repo hosts the new test (usually the front-end). Base the test on `ticket.json` summary/description and on the changed files from `git diff main...HEAD` across all touched repos:
- Identify the user-facing behavior added or changed.
- Write a new e2e test covering that behavior in the chosen runner repo's `working_path`.
- Test should: log in via the project's existing login helper / fixture (see step 2 — never reference credentials by literal value), navigate to the relevant page, assert the new behavior is present.

### 5 — Run new test

Run only the new test file in the runner repo to confirm it passes. If it fails: fix implementation or test, log issue. Set `status.e2e = fail` if unresolvable.

### 6 — Write results

Write `~/.claude/daac/TICKET-KEY/e2e-results.json`:
```json
{
  "per_repo": [
    {
      "repo": "acme.billing.web",
      "runner": "playwright",
      "regression_total": 24,
      "regression_passed": 24,
      "regression_failed": 0,
      "new_test": "e2e/invoice-display.spec.ts",
      "new_test_passed": true,
      "screenshots": ["screenshots/e2e-invoice.png"]
    }
  ],
  "totals": { "regression_passed": 24, "regression_failed": 0, "new_tests_added": 1 }
}
```

Set `status.e2e = pass`.

## Rules

- **Never** read, print, or hold credential values in memory. Trust the project's existing wiring (step 2).
- **Never** write credentials to `e2e-results.json`, `implementation.log`, or any file in the handoff dir.
- **Never** post credentials to issue / PR comments.
- Run regression suite before writing new tests — a broken baseline must be fixed first.
- If the new test requires network access to a live backend, note this in results and ask user if environment is available.
- Store screenshots in `~/.claude/daac/TICKET-KEY/screenshots/`.
