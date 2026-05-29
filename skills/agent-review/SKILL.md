---
name: agent-review
description: Use when implementation, simplify, and tests are complete and an automated code review is needed before human sign-off. Runs requesting-code-review, classifies findings, and gates on no blockers.
---

# agent-review

Performs an automated code review against the plan. Classifies findings and gates on zero blocker findings. Simplify runs as its own pipeline stage **before** the test stages — this skill no longer invokes it.

## Usage

```
/agent-review TICKET-KEY
```

Prerequisites:
- `status.implement == pass`
- `repo.json` with at least one `repos[i].in_scope == true` carrying a `working_path`
- `plan.md` exists

## Steps

Run step 1 in **each** repo where `in_scope == true`, using its `working_path` (fall back to `worktree_path` for older runs). Step 2 reviews the union of all diffs in one pass.

### 1 — Get the diff (per repo)

In each repo's `working_path`, run: `git diff main...HEAD`. Store each diff tagged with `repo.name`. The diff already reflects any simplify cleanup because `simplify` ran earlier in the pipeline (stage 5).

### 2 — Code review (across all repos)

Invoke skill: `superpowers:requesting-code-review` once with the combined context:
- The updated diff from every touched repo, each labeled with its `repo.name`.
- Contents of `plan.md`.
- Contents of every touched repo's `CLAUDE.md` (each labeled with its repo).
- Reviewer must consider cross-repo consistency (e.g. matching contract changes between front and back).

### 3 — Classify findings

For each finding from the review, assign severity:

| Severity | Meaning | Action |
|---|---|---|
| `blocker` | Correctness bug, security issue, data loss risk, violates CLAUDE.md conventions | Must fix before proceeding |
| `warn` | Code smell, missing test coverage, suboptimal pattern | Surface to human; may proceed |
| `acknowledge` | Style, nitpick, future improvement | Note in review.md; no action required |

### 4 — Fix blockers

For each `blocker` finding:
- Fix the issue in the `working_path` of the relevant repo (the finding must identify a repo + file).
- Re-run the affected unit/e2e tests in that repo to confirm fix doesn't regress.
- If a fix in one repo invalidates a contract used by another touched repo, update the dependent repo too and re-run its tests.

If a blocker cannot be fixed automatically: halt and explain to the user with full context.

### 5 — Write results

Write `~/.claude/daac/TICKET-KEY/review.md`:
```markdown
# Code Review — TICKET-KEY

## Summary
- Blockers: 0
- Warnings: 2
- Acknowledged: 3

## Findings

### [warn] Missing null check in InvoiceService.cs:42
...

### [acknowledge] Variable could be renamed for clarity
...
```

Set `status.agent-review = pass` if no unresolved blockers remain.
Set `status.agent-review = fail` if any blockers remain after fix attempts.

## Rules

- Never mark a correctness bug or security issue as `warn` to avoid blocking.
- If the review produces no findings, write `review.md` with "No findings." — do not skip the file.
- Blocker fixes require re-running tests — do not mark blocker resolved without test confirmation.
- Do not invoke `simplify` from this skill — it runs as its own pipeline stage before unit/e2e/visual tests.
