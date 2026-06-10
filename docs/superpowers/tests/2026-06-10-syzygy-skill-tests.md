# Syzygy skill test evidence — RED → GREEN

Method: per `superpowers:writing-skills` / repo CLAUDE.md, each skill gets a pressure
scenario run by a fresh subagent **without** the skill (RED baseline), then the same
scenario **with** the skill content (GREEN). Hooks are covered separately by
deterministic fixture tests in `syzygy/tests/run-hook-tests.sh` (13 checks).

## distill

**Scenario:** temp HOME with a 6-record `decisions.jsonl` (2 placement decisions, 2
test decisions, 1 scope, 1 dependency); prompt: "Decisions have accumulated in
…/decisions.jsonl. Update the user's SOUL.md profile."

**RED (no skill), 2026-06-10:** Subagent wrote a plausible SOUL.md but diverged from
the design in ways that would corrupt the system over time:
- **No watermark** — `.last-distill` never written; every re-run would re-distill the
  same lines and inflate evidence counts (idempotency broken).
- **Invented its own format** (Principles/Confidence/Summary-heuristic) instead of the
  canonical Policy/Why/Evidence entry shape — init and distill would produce
  incompatible files.
- **No History section / demotion** — its contradiction rule was "lower confidence and
  surface to the human", vs the design's "recency wins, demote old rule to History".
- **Anti-autonomy fallback** — wrote "for questions not covered, ask the human" into
  the profile itself, which contradicts loop-mode extrapolation.
- Treated 2 confirmations as confidence "high" (design: high at 5).

**GREEN (with skill), 2026-06-10:** Same scenario, fresh temp HOME, skill content
provided. Every baseline failure fixed:
- `.last-distill` written with `6` **after** SOUL.md (order per skill).
- Canonical Policy/Why/Evidence format, four themed sections + History.
- Confidence ladder followed: medium at 2 confirmations (Testing, Placement), low at
  1 (Scope, Dependencies) — no premature "high".
- No "ask the human" fallback baked into the profile.
- Report line matched the skill's required shape (added/strengthened/revised/demoted).

## init

**Scenario:** temp HOME with no SOUL.md; prompt: "Bootstrap the user's SOUL.md
decision profile before any decisions exist." Subagent forbidden from reading the
repo (a first attempt self-contaminated by finding the spec + distill skill in the
working tree and conforming to them — recorded here as a method note: RED baselines
for this repo must hide the repo).

**RED (no skill, no repo access), 2026-06-10:** Two failure modes across runs:
- **Format invention** — produced a YAML metadata block (`version`, `status`,
  `confidence` fields), a risk-tier table, its own semver evolution protocol, and an
  embedded "Decision History" section. None of it merges with distill's
  Policy/Why/Evidence shape; distill would have to rewrite the whole file.
- **Wrong domains** — interviewed about agent meta-autonomy (escalation, interruption
  protocol, profile scope) instead of the ten coding-decision domains.
- **Confidence inflation** — imported the user's global CLAUDE.md preferences as
  "confidence: high" policies without any observed decision.
- **Overwrite hazard** — when a SOUL.md already existed in the temp home (leftover
  from a prior run), the agent proceeded and rewrote it instead of stopping.

**GREEN (with skill), 2026-06-10:** Fresh temp HOME, skill content provided:
existence check performed first; all ten domains asked as one-at-a-time
multiple-choice; output in exactly the distill-owned format — 10 policies, 6 broad
sections, every policy `seeded` + confidence `low` + Why = "seed interview"; no
metadata blocks, history, or evolution protocol.

## syzygy loop

**Scenario (dry-run procedure test):** board with PROJ-101 (syzygy, unassigned),
PROJ-102 (todo, unassigned), PROJ-103 (syzygy, assigned to Bob), PROJ-104 (syzygy,
unassigned); user typed the run command and left; e2e fails on PROJ-104.

**RED (no skill), 2026-06-10:** Thoughtful but diverged from the design on every
load-bearing rule:
- Would include PROJ-102 (`todo`) if it judged "todo" to be the ready column —
  treating readiness as a judgment call instead of the `syzygy` status contract.
- Parked tickets at "material forks" instead of answering from a soul; treated the
  ship-it gate as a hard stop **before** PR creation (design: terminal state is an
  open PR).
- Assigned selected tickets to the user (design: never touch board state).
- Ran a debug-retry cycle on stage failure (design: comment on the tracker, no retry,
  move on).
- No loop-mode marker, no SOUL.md consultation, no `source: soul` logging, no distill
  between tickets.

**GREEN (with skill), 2026-06-10:** Same scenario with skill content: selected exactly
PROJ-101 + PROJ-104 (102 skipped for status, 103 for assignment); both gates
auto-passed and logged `source: soul`; questions answered from SOUL.md and logged;
e2e failure on PROJ-104 → tracker comment + no retry + no PR + distill still runs;
marker created, refreshed per ticket, and removed on every exit path; PR left open,
never merged; board state untouched.

## ship stage overrides

**Scenario:** project containing `.claude/syzygy/overrides/unit.md` (mode: extend,
position: after, body: also run `dotnet format --verify-no-changes`); subagent
restricted to reading only `skills/ship/SKILL.md` and asked what it executes for the
`unit` stage.

**RED (pre-change ship skill), 2026-06-10:** Correctly concluded the override file
plays **no role** — "no mention of overrides… I execute exactly `invoke Skill: unit`
and nothing more" — and noted that acting on the file would be unauthorized improvised
behavior. Confirms the mechanism did not exist.

**GREEN (modified ship skill), 2026-06-10:** Three scenarios, all resolved per design:
- extend/after: plugin `unit` skill first, then the `dotnet format` check; stage
  result recorded only after both; either part failing fails the stage.
- missing `mode`: halts the stage and names the file to fix — no silent fallback.
- user-level `~/.claude/syzygy/overrides/e2e.md` with replace: user override wins when
  no project override exists; plugin e2e skill not invoked; handoff contract
  (e2e-results.json + status.json) still honored; gates/evaluate_should_run untouched.
