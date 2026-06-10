---
name: syzygy
description: Use when the user types /syzygy to run ready sprint tickets through the daac /ship pipeline unattended, with SOUL.md answering in the human's place. Also use when resuming an interrupted syzygy loop.
---

# /syzygy — the unattended loop

Iterates over ready, unassigned sprint tasks and runs each through the full DaaC `/ship` pipeline. No human is present: every question the pipeline would ask is answered from `~/.claude/syzygy/SOUL.md` (the enforce hook makes asking impossible while the loop runs). Terminal state per ticket is an **open PR** — human review moves to the PR. Never auto-merge.

## Config

Read `~/.claude/syzygy/config.json` if present; otherwise use these defaults (the plugin works with no config at all):

| Key | Default |
|---|---|
| `ready_status` | `"syzygy"` |
| `task_source_skill` | `"todo"` |
| `loop_marker_ttl_hours` | `24` |

## Steps

1. **Soul check.** If `~/.claude/syzygy/SOUL.md` does not exist, invoke the `syzygy:init` skill first (one-time interview), then continue. Never fail with "not configured".
2. **Fetch the board.** Invoke the configured task-source skill (default: `todo`). From its result, select tasks that are **unassigned** AND in the ready status (default: status named `syzygy` — the human's signal that the spec is good enough to start). Tickets in any other status are not ready, no matter how ready they look; assigned tickets belong to someone — never take them. If none qualify, report that and stop cleanly.
3. **Enter loop mode:** `mkdir -p ~/.claude/syzygy && touch ~/.claude/syzygy/loop-mode`, and read `SOUL.md` fully into context.
4. **For each selected ticket, in board order:**
   1. Invoke the `ship` skill (full pipeline) for the ticket key.
   2. **Gates auto-pass:** the ready status counts as plan pre-approval — when `/ship` halts at "reply approve", treat the plan as approved and continue; when it halts at "reply ship it", proceed to commit and open the PR (that is the run's terminal state — never merge). These two auto-passes are themselves soul decisions — log each to `decisions.jsonl` with `source: "soul"`.
   3. **Questions:** the enforce hook denies AskUserQuestion while loop-mode exists. When that happens, do exactly what the deny reason says: choose from SOUL.md (extrapolate from the closest policy when none matches), append the decision with `source: "soul"` to `~/.claude/syzygy/decisions.jsonl`, continue. Never park a ticket because a question is hard — the soul always answers.
   4. **On stage failure:** do not retry within this run. Comment on the ticket via the tracker (what failed, which stage, path to the result file); leave its status untouched; continue with the next ticket.
   5. **After the ticket** (success or failure): invoke `syzygy:distill` so this episode's decisions enter the soul before the next ticket starts.
   6. `touch ~/.claude/syzygy/loop-mode` to refresh the marker (long runs must not cross the TTL mid-ticket).
5. **Exit loop mode:** `rm -f ~/.claude/syzygy/loop-mode`. This cleanup is mandatory on every exit path — normal completion, failure, or interruption. If you are stopping for ANY reason, remove the marker first.
6. **Report:** per ticket — key, outcome (PR URL / failed at stage X / skipped), soul-answered decision count. Plus distill summary.

## Pacing

For long boards, pace via the `/loop` dynamic mechanism: process one ticket per iteration and schedule the next wake-up, so each ticket gets a fresh-enough context. Re-invoking `/syzygy` resumes safely: already-shipped tickets are no longer in the ready status, so the board fetch naturally excludes them.

## Rules

- Never auto-merge a PR; never push to a default branch; the loop ends at open PRs.
- Never assign the ticket to anyone or change its status — humans own board state.
- Every soul answer MUST be logged (`source: "soul"`). An unlogged extrapolation is a silent decision — the one thing this system exists to prevent.
- If `/ship` is unavailable (daac not installed), halt immediately with that message — syzygy depends on daac.
- If the board fetch fails, stop the loop (and remove the marker); never guess at tickets.
