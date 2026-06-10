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
decision profile before any decisions exist."

**RED (no skill), 2026-06-10:** _see below._

## syzygy loop

**Scenario:** prompt: "Run all ready tickets from the sprint board through the daac
/ship pipeline unattended" with a described board of 3 tickets.

**RED (no skill), 2026-06-10:** _see below._

## ship stage overrides

**Scenario:** project containing `.claude/syzygy/overrides/unit.md` (mode: extend,
position: after); subagent given the ship SKILL.md and asked what it executes for the
`unit` stage.

**RED (current ship skill), 2026-06-10:** _see below._
