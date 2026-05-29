---
name: plan-solution
description: Use when a ticket and target repo have been identified and an implementation plan needs to be created and approved by the user before any code changes. Called by /ship or standalone after locate-repo.
---

# plan-solution

Creates an implementation plan for a ticket and halts for human approval before any code is written.

## Usage

```
/plan-solution TICKET-KEY
```

Prerequisites: `ticket.json` and `repo.json` in `~/.claude/daac/TICKET-KEY/`.

## Steps

1. **Load context**
   - Read `~/.claude/daac/TICKET-KEY/ticket.json`.
   - Read `~/.claude/daac/TICKET-KEY/repo.json` — `repos` is the **candidate set**: every repo that *might* be relevant to this ticket. The plan does not have to touch all of them. Treat the full set as available context for understanding cross-repo behavior.
   - For each candidate repo, read `[repo.local_path]/CLAUDE.md`. This is mandatory context for planning conventions, test patterns, and architecture. If a candidate repo's CLAUDE.md is missing, halt: "CLAUDE.md missing from [repo.name]. Cannot plan without it."

2. **Explore the candidate repos**
   - For each candidate repo, use the Explore agent (or Bash/Read/grep) to locate files relevant to the ticket scope.
   - Understand existing patterns in each repo and the cross-repo touchpoints (shared contracts, API call sites, generated clients) — even repos you may end up not touching, so the scoping decision in Step 4 is informed.

3. **Brainstorm**
   - Invoke skill: `superpowers:brainstorming`.
   - Focus brainstorming on: what the ticket requires, design options, risks, edge cases.
   - **Scope decision**: explicitly decide which candidate repos actually need code changes. A backend-only API change may need the back-end repo only; a UI tweak may need the front-end only; a contract change may need both. Justify the scope in the plan.

4. **Write plan**
   - Invoke skill: `superpowers:writing-plans`.
   - The plan must include:
     - **Objective**.
     - **In-scope repos**: explicit list (subset of `repo.json.repos`). Repos in `repo.json` not on this list are context-only and will not be touched.
     - **Out-of-scope rationale**: one line per candidate repo not chosen, explaining why no change is needed there.
     - **Files to change**, each annotated with its in-scope repo.
     - **Step-by-step implementation** — every step that touches code must name the target repo (use `name` from `repo.json`). `implement` halts on ambiguous steps.
     - **Test strategy** per in-scope repo.
     - **Rollback notes**.
   - Write plan to `~/.claude/daac/TICKET-KEY/plan.md`.

5. **Present and halt**
   - Print the full plan to the user.
   - Say: "Plan ready — reply **approve** to start implementation, or describe changes to revise."
   - Update `status.plan = draft`, then halt.

6. **On approval**
   - When user replies "approve" (or equivalent): set `status.plan = approved`.
   - Return to `/ship` orchestrator to continue with `implement`.

7. **On revision**
   - Re-enter Step 3 with the user's feedback as additional context.
   - Do NOT advance to implement until status is `approved`.

## Rules

- Never start implementation without `status.plan = approved`.
- Each repo's CLAUDE.md content takes precedence over general conventions for code in that repo.
- If the ticket description is ambiguous, ask clarifying questions during brainstorming — not after the plan is written.
- Write `plan.md` in a format that `implement` can execute step by step.
