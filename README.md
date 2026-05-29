# DaaC — Development as Code

**The development *process* expressed as code.**

DaaC is a Claude Code plugin that turns "work this ticket" into a deterministic,
inspectable pipeline. Instead of a developer holding the workflow in their head —
fetch the ticket, find the repo, plan, implement, test, review, ship — every step
is a **skill** (a small, versioned markdown spec) and the steps are wired into a
**skill chain**. The process itself lives in the repo, in code, reviewable like
any other code.

Two ideas make it work:

1. **The skill chain** — `/ship` runs ten skills in sequence, each with a single
   responsibility and an explicit human gate where one belongs (plan approval,
   final sign-off). Swap a skill, reorder a stage, add a gate — you're editing
   the process, not re-explaining it.
2. **The handoff directory** — every stage writes a structured artifact to
   `~/.claude/daac/<TICKET-KEY>/`. The next stage reads it. The chain is
   resumable, auditable, and stateless between runs: the directory *is* the
   state.

> This is a public, genericized version prepared for a conference talk. The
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

## Install

```
/plugin marketplace add korfu/daac
/plugin install daac@daac-marketplace
```

## First-time setup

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

## Contributing

See [CLAUDE.md](CLAUDE.md) for contribution guidelines.

## License

MIT — see [LICENSE](LICENSE).
