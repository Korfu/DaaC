---
name: distill
description: Use when undistilled decisions have accumulated in ~/.claude/syzygy/decisions.jsonl and SOUL.md needs updating — after a /ship run, after each syzygy loop ticket, when the Stop-hook nudge fires, or standalone via /syzygy:distill.
---

# distill — reflect & codify decisions into SOUL.md

Reads the decision log from the watermark forward and updates `~/.claude/syzygy/SOUL.md`, the user's decision profile. Act → reflect → codify: this is the reflect-and-codify step.

## Files

- Log: `~/.claude/syzygy/decisions.jsonl` (append-only, one JSON object per line)
- Watermark: `~/.claude/syzygy/.last-distill` (single integer: number of log lines already distilled)
- Profile: `~/.claude/syzygy/SOUL.md`

## Steps

1. **Read the watermark.** If `.last-distill` is missing or not a number, treat it as `0`.
2. **Read new decisions:** lines `watermark+1 .. total` of `decisions.jsonl`. If there are none, say so and stop.
3. **Read the current `SOUL.md`** (may not exist yet — then start from the skeleton below).
4. **Extract policies.** Group the new decisions by theme (testing, scope, dependencies, risk, code style, process…). A policy is worth writing when a *pattern* shows: the same kind of choice made ≥2 times, or one decision with an unambiguous general rule in it. One-off situational picks (e.g. "which of these 4 files is relevant") are noise — skip them.
5. **Merge into SOUL.md:**
   - New pattern → new policy entry under the matching section.
   - Repeats existing policy → increment its evidence count, update last-confirmed date, raise confidence (low → medium → high at 2 / 5 confirmations).
   - **Contradicts** an existing policy → recency wins: rewrite the policy to the new behavior at confidence low, and move the old rule to the `## History` section with its dates (demoted, never deleted).
   - `source: "soul"` records are the agent's own extrapolations — they are **evidence of usage, not of preference**. Never let them create or strengthen a policy; only `source: "human"` does that. A human decision that contradicts a recent soul answer is a correction — flag the policy involved.
   - Seeded policies (marked `seeded`) get confirmed or revised exactly like observed ones; drop the `seeded` marker on first human confirmation.
6. **Write SOUL.md**, then **advance the watermark**: write the new total line count to `.last-distill`. Order matters — watermark only moves after a successful write, and re-running over the same range must not double-count (idempotent: if nothing new, nothing changes).
7. **Report:** N decisions distilled, policies added/strengthened/revised/demoted.

## SOUL.md format

```markdown
# SOUL — decision profile

## Testing
- **Policy:** Always add tests for changed behavior; prefer the repo's existing runner.
  **Why:** chose "add tests" over "skip tests" 5×; rejected introducing new runners 2×.
  **Evidence:** 7 decisions · last confirmed 2026-06-10 · confidence: high

## Scope
- **Policy:** Extend existing modules rather than creating parallel new ones. `seeded`
  **Why:** seed interview; not yet confirmed by an observed decision.
  **Evidence:** seeded 2026-06-10 · confidence: low

## History
- ~~Prefer mocking external services in unit tests~~ — held 2026-04-01 → 2026-06-08, demoted: 3 recent decisions chose real test containers.
```

Sections are created as needed; keep them few and broad. Every policy MUST have all three lines (Policy / Why / Evidence).

## Rules

- Never delete history — demote.
- Never distill credentials, ticket contents, or anything that looks like a secret into SOUL.md; policies describe *how the user decides*, not *what they worked on*.
- The watermark is the only cursor. Never re-read below it, never advance it past lines you actually processed.
