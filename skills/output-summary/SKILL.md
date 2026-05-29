---
name: output-summary
description: Use after all quality gates are complete to produce a human-readable summary of the entire /ship run for final review and sign-off. Called by /ship as the last stage before the human gate.
---

# output-summary

Aggregates all stage results from the daac handoff directory into a single human-readable summary.

## Usage

```
/output-summary TICKET-KEY
```

Prerequisites: All prior stages at `pass` or `skipped` in `status.json`.

## Steps

1. **Load all result files** from `~/.claude/daac/TICKET-KEY/`:
   - `ticket.json`, `repo.json`, `plan.md`
   - `unit-results.json`, `visual-test-results.json`, `e2e-results.json`
   - `review.md`, `implementation.log`

2. **Compute diff stats per repo**: in each `in_scope: true` repo's `working_path` (fall back to `worktree_path` for older runs), run `git diff main...HEAD --stat`. Aggregate into a per-repo block.

3. **Extract out-of-scope rationale** from `plan.md` — every candidate repo with `in_scope: false` in `repo.json` should have a one-line rationale in the plan's "Out-of-scope rationale" section. Carry these into the summary so reviewers don't have to open plan.md.

4. **Write `output.md`**:

```markdown
# DaaC Summary — TICKET-KEY

## Ticket
**[KEY] Summary text**
Type: Story | Priority: Medium | Assignee: Name

## Repos
Team: Team Beta | Branch: feature/TICKET-KEY (or bugfix/TICKET-KEY for bugs — value of `ticket.branch_name`)

### In scope (changed)

| Repo | Working path | Diff |
|---|---|---|
| acme.billing.api | …/acme.billing.api (or …-feature-TICKET-KEY in worktree mode) | 4 files, +120 −18 |

### Out of scope (context only)

| Repo | Rationale |
|---|---|
| acme.billing.web | FE renders API response as-is; no display change needed. |

(If every candidate is in scope, omit the second table.)

## Quality Gates

| Gate | Result | Details |
|---|---|---|
| Unit tests | ✓ 60/60 passed | 3 new tests across 2 repos |
| Visual test | ✓ 2 screenshots | UI changes in WebApp |
| E2e tests | ✓ 24/24 + 1 new | Suite in WebApp |
| Agent review | ✓ 0 blockers, 2 warnings | See review.md |

Per-repo gate breakdown is in `unit-results.json`, `e2e-results.json`, `visual-test-results.json` under their `per_repo` arrays.

## Screenshots
[list screenshot filenames — names are prefixed with repo]

## Review Warnings
[paste warn-level findings from review.md, each tagged with its repo]

## Next Step
Reply **ship it** to commit each in-scope repo's working tree and open one PR per touched repo (correlated by branch name `ticket.branch_name`, e.g. `feature/TICKET-KEY` or `bugfix/TICKET-KEY`), or describe any issues.
```

5. **Print `output.md`** to the user.

6. **Update status**: set `status.output = pass`.

## Rules

- Skipped stages show as `— skipped` in the gate table with the skip reason.
- Failed stages should not reach this skill — but if they do, show them as `✗ failed` and halt before the "ship it" prompt.
- Do not include credential values, raw passwords, or tokens anywhere in the output.
- Screenshots are listed by filename only — the user can open them from the handoff dir.
