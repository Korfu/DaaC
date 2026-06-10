# Syzygy — Design Spec

**Date:** 2026-06-10
**Status:** Approved for planning
**Repo:** `korfu/daac` (this repo hosts both plugins and the marketplace)

## What it is

Syzygy turns DaaC from a human-driven pipeline into a self-improving coding factory. Three pieces in alignment (hence the name):

1. **DaaC** — the existing ticket → PR pipeline (`/ship`).
2. **The Loop** — `/syzygy` iterates over ready sprint tasks and runs each through DaaC unattended.
3. **Self-improvement** — every human decision made during `/ship` runs is captured into a decision log; the log is distilled into `SOUL.md`, a per-user decision profile (Karpathy's "system prompt learning": act → reflect → codify). In loop mode the soul answers every question the pipeline would have asked the human.

## v1 scope

Everything: capture, distill, loop, **and** stage overrides. Decided 2026-06-10.

**Out-of-the-box requirement:** the plugin must work immediately after install with zero manual setup.

- `config.json` is optional — every setting has a baked-in default (ready status: `syzygy`, task source skill: `todo`, distill nudge threshold: 20 undistilled decisions, loop-mode marker TTL: 24h). The template documents how to override them.
- The capture hook is live from install; it creates `~/.claude/syzygy/` and `decisions.jsonl` on first write.
- `/syzygy` with no `SOUL.md` present auto-runs the `/syzygy:init` interview first (one-time), then proceeds into the loop — never a dead-end "not configured" error.
- A shipped **default SOUL.md** (generic sensible profile making even the interview optional) is a candidate for a later version, not v1.

## Architecture

### Repo layout — second plugin, same marketplace

```
daac/                          (repo root — daac plugin, as today)
├── .claude-plugin/
│   ├── plugin.json            (daac manifest)
│   └── marketplace.json       (+ new syzygy entry, relative source path)
├── skills/                    (daac skills, ship gains override resolution)
├── syzygy/                    (NEW — syzygy plugin subtree)
│   ├── .claude-plugin/plugin.json
│   ├── skills/
│   │   ├── syzygy/SKILL.md    (the loop orchestrator)
│   │   ├── distill/SKILL.md   (decision log → SOUL.md)
│   │   └── init/SKILL.md      (seed interview)
│   ├── hooks/
│   │   ├── hooks.json
│   │   ├── capture-decision.sh
│   │   ├── enforce-soul.sh
│   │   └── distill-nudge.sh
│   └── config.template.json
```

Syzygy plugin debuts at version `1.0.0`. The daac plugin takes a **minor bump** (override resolution in `/ship`); per CLAUDE.md all three version files move in lockstep (`plugin.json`, `package.json`, `marketplace.json`).

### Runtime state

```
~/.claude/syzygy/
├── decisions.jsonl       (append-only decision log)
├── SOUL.md               (the user's decision profile)
├── .last-distill         (watermark: last distilled line offset)
├── loop-mode             (marker file — exists only while the loop runs)
└── config.json           (ready-status name, todo source skill, distill nudge threshold)
```

## Component 1: Decision capture (hook)

A `PostToolUse` hook on `AskUserQuestion` appends one JSONL record per answered question to `~/.claude/syzygy/decisions.jsonl`:

```json
{"ts": "2026-06-10T14:03:11Z", "cwd": "/path", "session": "abc",
 "question": "...", "header": "...", "options": ["..."],
 "answer": "...", "source": "human"}
```

- Captures **every** decision in any session, not just `/ship` runs — richer signal; the distiller filters and weights.
- Soul-made answers in loop mode are logged to the same file with `"source": "soul"` (written by the loop skill, not the hook), keeping human profile and agent extrapolations auditable side by side.
- Because the hook fires on the *tool*, questions asked by override stages (Component 5) feed the log automatically.

## Component 2: `/syzygy:distill` — reflect & codify

Reads `decisions.jsonl` from the watermark forward and updates `SOUL.md`.

- Each policy entry carries: the rule, the **why**, evidence count, last-confirmed date, and confidence.
- New evidence merges into existing policies; repeated patterns generalize into broader rules.
- **Contradictions:** a new human answer that conflicts with an existing policy *revises* it — recency wins; the old rule is demoted (kept as history), not deleted.
- Seed-interview policies (Component 4) are marked `seeded`; observed decisions confirm or revise them.

**Triggers:**
1. Automatically after each ticket in the loop.
2. A `Stop` hook nudge: when undistilled decisions exceed the configured threshold at session end, instruct the agent to run distill — so manual `/ship` runs feed the soul without the user remembering.
3. Standalone `/syzygy:distill` on demand.

## Component 3: `/syzygy` — the loop

1. Invoke the user's `/todo` skill to fetch the current sprint board. Task sourcing is **delegated** — swapping trackers means changing `/todo`, not syzygy. The source skill name is configurable in `config.json`.
2. Filter to unassigned tasks in the ready status (reference: a Jira status named `syzygy` — the human's signal that the spec is good enough to start; name configurable).
3. Create the `loop-mode` marker file and load `SOUL.md` into context.
4. For each ticket, run the full DaaC `/ship` pipeline:
   - **Autonomy model — soul answers everything.** Questions with a matching policy use it; with no match, extrapolate from the closest policy. Every soul answer is logged with `source: soul`.
   - **Enforcement:** a `PreToolUse` hook on `AskUserQuestion` denies the call while `loop-mode` exists, returning "consult SOUL.md and decide yourself, then log the decision." The agent physically cannot ask a human mid-loop.
   - **Gates auto-pass:** the ready status counts as plan pre-approval; "ship it" ends at an **open PR** — human review moves to the PR. Never auto-merge.
5. After each ticket: run distill, then the next task. Pace via the `/loop` mechanism for the first iteration.
6. Remove the marker file when the loop ends (and on any abnormal exit — the loop skill must clean up so manual sessions regain the right to ask).

**Per-ticket failure:** mark the ticket (tracker comment via MCP; status untouched), continue to the next. Never retry a failed ticket within the same run.

## Component 4: `/syzygy:init` — seed interview

Bootstraps `SOUL.md` before any decisions exist. Asks ~10 onboarding questions (risk tolerance, testing philosophy, scope discipline, when to extend vs replace, PR conventions…) and writes initial policies marked `seeded`. The loop can run from day one; observed decisions later confirm or revise seeded policies via distill.

## Component 5: Stage overrides (template method pattern)

`/ship` is the base-class algorithm; each stage is a virtual method. Before invoking a stage skill, `/ship` resolves:

1. **Project override** — `.claude/syzygy/overrides/<stage>.md` in the repo
2. **User override** — `~/.claude/syzygy/overrides/<stage>.md`
3. **Plugin default** — the shipped daac skill

Override file frontmatter declares the mode:

```yaml
---
stage: implement
mode: replace | extend
position: before | after   # extend only
---
```

- `replace`: the override file IS the stage.
- `extend`: the plugin default runs, plus the custom steps before/after it (the `super()` call).
- Resolution lives in **daac's `/ship`** so overrides work in both manual runs and syzygy loops (this is the daac minor bump).
- Two customization layers, kept distinct: **SOUL.md overrides decisions (data); stage overrides override behavior (code).**

## Error handling

- Loop never auto-merges; terminal state per ticket is an open PR.
- Stale `loop-mode` marker is the dangerous failure (blocks questions in normal sessions): the loop cleans up on exit, and the enforce hook also ignores markers older than a configurable TTL.
- Distill must be idempotent over the watermark — re-running never double-counts evidence.
- Capture hook failures must never block the user's answer (hook exits 0 on its own errors).
- Standard daac rules hold: halt on stage failure, never log credentials, never amend published commits.

## Testing (per repo rules: RED → GREEN → REFACTOR)

Every skill needs a failing baseline before it ships:

| Skill/hook | RED baseline (without) | GREEN (with) |
|---|---|---|
| capture hook | answer a question → nothing logged | record appended to decisions.jsonl |
| enforce hook | loop-mode agent asks the human anyway | AskUserQuestion denied, soul consulted, `source: soul` logged |
| distill | decisions accumulate, SOUL.md never changes | policies created/revised, watermark advances |
| init | empty soul, loop has no profile to consult | seeded policies present |
| loop | ticket pipeline halts at first question | runs to open PR unattended |
| overrides | custom stage file ignored by /ship | project/user override resolved, extend wraps default |

Test evidence goes in the PR description.

## Endgame notes (beyond v1)

- Shipped default SOUL.md — a generic, conservative profile so the loop can run before any interview or observed decisions.
- Per-team souls / soul sharing.
- Confidence-gated autonomy (soul answers only above a confidence bar; below it, park the ticket) — revisit once real soul-answer accuracy data exists from v1.

## Decision log for this design

| Decision | Choice |
|---|---|
| v1 scope | Everything at once (capture + distill + loop + overrides) |
| Decision capture | Hook on AskUserQuestion |
| Soul scope | Global per user |
| Distill trigger | After each ship run (+ nudge + on demand) |
| Autonomy | Soul answers everything, extrapolating when no policy matches |
| Task source | Delegated to user's /todo skill |
| Soul enforcement in loop | PreToolUse deny hook + soul in context |
| Override resolution | In daac's /ship (project → user → plugin default) |
| Override modes | replace / extend(before|after) via frontmatter |
| Soul bootstrap | Seed interview (/syzygy:init), auto-run by the loop when SOUL.md is missing |
| Setup burden | Zero — works out of the box; config optional with baked-in defaults; default SOUL.md deferred to a later version |
