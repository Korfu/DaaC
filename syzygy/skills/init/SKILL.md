---
name: init
description: Use when SOUL.md does not exist yet and the user's decision profile needs bootstrapping — run standalone as /syzygy:init or auto-invoked by the syzygy loop on first run.
---

# init — seed the soul

One-time interview that writes the first `~/.claude/syzygy/SOUL.md`. Seeded policies are starting hypotheses; observed decisions later confirm or revise them via `syzygy:distill`.

## Steps

1. If `~/.claude/syzygy/SOUL.md` already exists, stop: tell the user to use `/syzygy:distill` (or edit the file) instead — never overwrite an existing soul.
2. Ask the interview questions below **one at a time** with AskUserQuestion (the capture hook logs every answer to the decision log automatically — the interview is itself signal). Adapt option wording to the user's context, but cover all ten domains.
3. Write `~/.claude/syzygy/SOUL.md` in **exactly the format defined in the distill skill** (`syzygy/skills/distill/SKILL.md` → "SOUL.md format"): every policy gets the three Policy / Why / Evidence lines, marker `seeded`, confidence `low`, Why = "seed interview".
4. Report: file created, N seeded policies, and that `/syzygy` can now run.

## The ten domains

1. **Risk tolerance** — ship fast & iterate vs. conservative & verified?
2. **Testing philosophy** — tests for every change vs. risk-based vs. only on request?
3. **Scope discipline** — fix adjacent issues encountered en route, or strictly the ticket?
4. **Extend vs. replace** — prefer extending existing code or replacing with cleaner implementations?
5. **Dependencies** — add a library when it helps, or stdlib/zero-dep bias?
6. **Code style** — match surrounding code always, or modernize as you touch?
7. **PR conventions** — small stacked PRs vs. one complete PR per ticket?
8. **When uncertain** — pick the conservative option and note it, or the ambitious one?
9. **Performance vs. readability** — default winner when they conflict?
10. **Documentation** — update docs/comments proactively, or only when asked?

## Rules

- One question per message; multiple-choice with 2–4 options each.
- Never invent answers — every seeded policy must trace to an actual answer given.
- Seeded policies always start at confidence `low`, regardless of how emphatic the answer was.
- SOUL.md holds policies only — no metadata blocks, no decision history, no evolution protocol. The log is `decisions.jsonl`; the update mechanism is `syzygy:distill`. Do not reinvent either inside the file.
