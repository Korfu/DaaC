---
name: visual-test
description: Use when frontend files have been changed and visual screenshots need to be captured to verify the UI change. Uses MSW to mock API calls. Called by /ship or standalone after implement for UI-scoped tickets.
---

# visual-test

Captures screenshots of changed UI areas using MSW (Mock Service Worker) for API mocking and Playwright for browser automation. Output is screenshots + a pass/fail result file.

## Usage

```
/visual-test TICKET-KEY
```

Prerequisites:
- `status.implement == pass`
- At least one repo in `repo.json.repos` is `in_scope: true` with a `working_path`, and frontend files changed (`.ts`, `.js`,`.tsx`, `.vue`, `.html`, `.css`, etc.)

## Steps

Loop over each repo in `repo.json.repos` where `in_scope == true`. Use that repo's `working_path` (fall back to `worktree_path` for older runs) as the working directory. Most multi-repo tickets have UI in only one repo, but loop unconditionally.

### 1 — Identify changed frontend files (per repo)

Run `git diff main...HEAD --name-only` in the repo's `working_path`. Filter for UI files: `.ts`, `.js`, `.tsx`, `.jsx`, `.vue`, `.html`, `.css`, `.scss`, `.less`. If a repo has no UI files in its diff, skip it.

If no repo has UI changes: write `{ "skipped": true, "reason": "no frontend changes in any touched repo" }` and set `status.visual-test = skipped`.

### 2 — Detect dev server (per UI repo)

Check `package.json` for start script:
- `npm run dev`, `npm start`, `vite`, `react-scripts start`, `ng serve`

If a UI repo has no dev server, record that repo as skipped and continue with the others.

### 3 — Set up MSW (per UI repo)

Check if MSW is configured in the repo (`src/mocks/` or `public/mockServiceWorker.js`). If not:
- Ask user: "No MSW setup found in [repo.name]. Set it up to mock API calls for visual testing? (yes / skip)"
- If skip: proceed without mocking (note this in per-repo results).

If MSW exists, ensure handlers cover the API calls made by changed components. Add minimal handlers if missing.

### 4 — Start dev server (per UI repo)

Start the dev server in the repo's `working_path`. Use `mcp__playwright__browser_navigate` to confirm it loads. Stop the server before moving to the next repo.

### 5 — Capture screenshots (after + before)

The goal is a pair of screenshots per view — one **after** (current branch, with the change) and one **before** (main, baseline) — saved with matching filenames so the user can toggle between them in any image viewer to spot the visual diff.

#### 5a — Capture "after" on the change branch

The dev server is already running from step 4. For each changed component/page identified in step 1:
- Navigate to the relevant route.
- Set a deterministic viewport (default `1440x900`) before each shot — record it in the result so "before" matches.
- Use `mcp__playwright__browser_snapshot` + `mcp__playwright__browser_take_screenshot`.
- Save to `~/.claude/daac/TICKET-KEY/screenshots/after-[repo.name]-[component-name].png`.

Capture at minimum: the primary changed view, and any related views (empty state, error state, hover/expanded states if applicable). Record the exact route, viewport, and any UI state (logged-in user, MSW scenario) so the same shot can be reproduced on main.

Stop the dev server when done.

#### 5b — Capture "before" on main

In the repo's `working_path`:
1. `git stash --include-untracked --message "daac visual-test before-shot"` (capture any uncommitted edits — there usually are none in a worktree, but be defensive).
2. `git switch main` (or the configured base branch from `repo.json.base_branch` if set).
3. Restart the dev server. `node_modules` is gitignored so no reinstall is needed unless `package.json` changed across the diff — if it did, run `npm ci` (or the detected package manager equivalent).
4. For each route captured in 5a, navigate and shoot with the **same viewport, same MSW scenario, same UI state**. Save to `~/.claude/daac/TICKET-KEY/screenshots/before-[repo.name]-[component-name].png`.
5. If a route doesn't exist on main (new feature, new page), record `"before": null, "before_reason": "route did not exist on main"` for that view and skip the shot — don't fabricate a 404 page.
6. Stop the dev server.
7. `git switch <ticket.branch_name>` (return to the change branch — read from `ticket.json`) and `git stash pop` if step 1 stashed anything.

If any step in 5b fails (build error on main, missing dep, server won't start), record the failure per-view as `"before": null, "before_reason": "<error>"` and continue — don't block the pipeline. The "after" shots alone are still useful evidence; the human reviewer just won't have a baseline to compare against.

### 6 — Write results

Write `~/.claude/daac/TICKET-KEY/visual-test-results.json`:
```json
{
  "per_repo": [
    {
      "repo": "acme.billing.web",
      "msw_mocked": true,
      "viewport": "1440x900",
      "base_branch": "main",
      "views": [
        {
          "name": "InvoiceForm",
          "route": "/billing/invoice/edit",
          "after": "screenshots/after-acme.billing.web-InvoiceForm.png",
          "before": "screenshots/before-acme.billing.web-InvoiceForm.png",
          "before_reason": null
        },
        {
          "name": "InvoiceList",
          "route": "/billing/invoice",
          "after": "screenshots/after-acme.billing.web-InvoiceList.png",
          "before": null,
          "before_reason": "route did not exist on main"
        }
      ],
      "notes": ""
    }
  ]
}
```

Set `status.visual-test = pass`. Print a summary listing each view with its before/after pair (or the reason no `before` exists) so the user knows which pairs to toggle.

## Rules

- Screenshots are evidence for human review, not automated assertions — the human gate reviews them.
- Never run against a production URL — always use local dev server.
- If dev server fails to start, halt with the error output — do not skip silently.
- Store screenshots in the handoff dir, never in the repo.
- Never write credentials, tokens, or env secrets into screenshots or result files.
