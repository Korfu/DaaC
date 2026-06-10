# DaaC — Development as Code

**The development *process* expressed as code.**

DaaC is a new software development paradigm. It turns yolo-prompting your agent into 
a deterministic workflow - that you yourself define. This is my example of it's implementation:
fetch the ticket -> find the repo -> plan -> implement -> test -> review -> commit & push — 
every step is a **skill** and the steps are wired into a **skill chain**. 
The process itself lives in code, and each step produces an artifact AI agent can reference.

Two ideas make it work:

1. **The skill chain** — `/ship` runs ten skills in sequence, each with a single
   responsibility and an **explicit human gate** where one belongs (plan approval,
   final sign-off). Swap a skill, reorder a stage, add a gate — you're editing
   the process, not re-explaining it.
2. **The handoff directory** — every stage writes a structured artifact to
   `~/.claude/daac/<TICKET-KEY>/`. The next stage reads it. The chain is
   resumable, auditable, and stateless between runs: the directory *is* the
   state.

> This is a public, genericized version - you need to define the steps for your own process.
> example config uses a fictional `acme` org — replace it with your own teams,
> repos, and project keys.

## Requires

DaaC builds on [**superpowers**](https://github.com/obra/superpowers) — its
skills invoke superpowers skills for brainstorming, writing/executing plans,
TDD, code review, and git worktrees. Install it first:

```
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
```

An issue tracker is **optional**. DaaC works with any tracker MCP (Jira,
Linear, GitHub Issues), a work-item URL, or details you paste in — see
`/fetch-ticket`.

## Install (Optional -  you can use it locally)

Once you have your own version you can distribute with your peers as a plugin.
There is boilerplate for a marketplace + skill inside marketplace in the repo.


## First-time setup (Optional - you can use it locally)

After installing, copy the config template and point it at where you clone your repos:

```bash
mkdir -p ~/.claude/daac
cp "$(claude plugin path daac@daac-marketplace)/daac/config.template.json" ~/.claude/daac/config.json
```

Then edit `~/.claude/daac/config.json`: replace the example teams/repos/project
keys with your own, and set `local_base` under each team to the directory where
you clone repos (e.g. `/Users/you/projects`).

## Skills included

| Skill | What it does | Artifact written |
|---|---|---|
| `/ship TICKET-KEY` | Full pipeline orchestrator | `status.json` |
| `/fetch-ticket` | Fetch the work item (any tracker, URL, or pasted) | `ticket.json` |
| `/locate-repo` | Route ticket to team + local repo(s) | `repo.json` |
| `/plan-solution` | Brainstorm + write plan (halts for approval) | `plan.md` |
| `/implement` | Execute plan (branch or git worktree) | `implementation.log` |
| `/unit` | Add + run unit tests (TDD gate) | `unit-results.json` |
| `/visual-test` | Screenshot changed UI with MSW mocking | `visual-test-results.json` |
| `/e2e` | Run + extend Playwright/Cypress e2e suite | `e2e-results.json` |
| `/agent-review` | Automated code review gate | `review.md` |
| `/output-summary` | Aggregate everything for human sign-off | `output.md` |

## The pipeline

```
fetch-ticket → locate-repo → plan-solution ⏸[approve]
    → implement → simplify → unit → visual-test → e2e → agent-review ⏸[ship it]
    → commit + PR (one per touched repo, correlated by branch name)
```

⏸ = Claude halts and waits for your explicit approval before continuing.

## The handoff directory

Per-ticket state lives in `~/.claude/daac/<TICKET-KEY>/` — `ticket.json`,
`repo.json`, `plan.md`, test result JSON, screenshots, `review.md`, and a
`status.json` the orchestrator reads to know where it is. Re-running
`/ship TICKET-KEY` resumes from the first incomplete stage; nothing is recomputed.

---

# Syzygy — the self-improving coding factory

**Syzygy** is the second plugin in this marketplace. It puts three pieces in
alignment (hence the name): **DaaC** (the pipeline), **the loop** (run ready
tickets unattended), and **self-improvement** (learn the human's judgment from
their decisions — Karpathy's "system prompt learning": act → reflect → codify).

```
/plugin install syzygy@daac-marketplace
```

Works **out of the box** — no config required. Requires the `daac` plugin.

## How it works

1. **Capture** — a hook records every question Claude asks you (the question,
   the options, your answer) to `~/.claude/syzygy/decisions.jsonl`. Installed =
   recording. Every `/ship` run becomes training signal.
2. **Distill** — `/syzygy:distill` (auto-nudged when enough decisions pile up)
   reads the log from a watermark forward and updates `~/.claude/syzygy/SOUL.md`:
   your decision profile, as policies with a *why*, evidence counts, and
   confidence. Contradictions are resolved by recency — old rules are demoted to
   history, never deleted.
3. **Loop** — `/syzygy` fetches your sprint board (via your `/todo` skill),
   takes the **unassigned** tickets in the ready status (default: a status named
   `syzygy` — your signal that the spec is good enough), and runs each through
   the full `/ship` pipeline. A hook physically blocks Claude from asking you
   anything mid-loop; every would-be question is answered from SOUL.md and
   logged with `source: "soul"` so you can audit what the soul decided in your
   name. Each ticket ends at an **open PR** — review moves to the PR; nothing
   is ever auto-merged.

First `/syzygy` with no SOUL.md auto-runs `/syzygy:init` — a ten-question
interview that seeds the profile (seeded policies start at low confidence;
observed decisions confirm or revise them).

## Stage overrides

The `/ship` pipeline is a template method: every stage is a virtual method you
can override without forking the plugin. Resolution order, first match wins:

1. `.claude/syzygy/overrides/<stage>.md` in the repo (project)
2. `~/.claude/syzygy/overrides/<stage>.md` (user)
3. the plugin's stage skill (default)

```yaml
---
stage: unit
mode: extend         # or: replace
position: after      # extend only: before | after the default
---
After the unit suite passes, also run `dotnet format --verify-no-changes`
and fail the stage on any diff.
```

`extend` wraps the default (the `super()` call); `replace` swaps the stage
implementation entirely. SOUL.md overrides *decisions* (data); stage overrides
override *behavior* (code).

## Configuration (optional)

Every setting has a baked-in default. To change one, copy
`syzygy/config.template.json` to `~/.claude/syzygy/config.json`:
`ready_status` (default `syzygy`), `task_source_skill` (default `todo`),
`distill_nudge_threshold` (default `20`), `loop_marker_ttl_hours` (default `24`).

## Privacy

Everything stays local: the decision log and SOUL.md live in
`~/.claude/syzygy/` and never leave your machine. Distill is instructed to
codify *how you decide*, never *what you worked on* — no ticket contents, no
credentials.

## Contributing

See [CLAUDE.md](CLAUDE.md) for contribution guidelines.

## License

MIT — see [LICENSE](LICENSE).
