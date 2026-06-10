---
name: ship
description: Use when the user types /ship [TICKET-KEY] to work a ticket end-to-end — fetch, route, plan, implement, test, review, and ship. Also use when resuming an interrupted /ship run or when the user asks to continue a ticket pipeline.
---

# /ship — Ticket → Shipped Change Orchestrator

Runs the full ticket-to-PR pipeline by invoking sub-skills in sequence. Resumable. Each stage can be skipped or forced.

## Usage

```
/ship TICKET-KEY [--worktree] [--skip-simplify] [--skip-unit] [--skip-e2e] [--skip-visual] [--force-e2e] [--force-visual] [--redo-STAGE]
```

## Handoff Directory

State for ticket `KEY` lives in `~/.claude/daac/KEY/`:

| File | Written by |
|---|---|
| `ticket.json` | fetch-ticket |
| `repo.json` | locate-repo |
| `plan.md` | plan-solution |
| `implementation.log` | implement |
| `unit-results.json` | unit |
| `visual-test-results.json` | visual-test |
| `e2e-results.json` | e2e |
| `review.md` | agent-review |
| `output.md` | output-summary |
| `status.json` | every stage |

## Stages

| # | Stage key | Skill | Human gate | Default skip condition |
|---|---|---|---|---|
| 1 | `fetch` | fetch-ticket | — | already `pass` |
| 2 | `locate` | locate-repo | — | already `pass` or repo.json confirmed by user |
| 3 | `plan` | plan-solution | **approval before implement** | — |
| 4 | `implement` | implement | — | — |
| 5 | `simplify` | simplify | — | no in-scope repo has non-test code changes |
| 6 | `unit` | unit | — | no test runner in any in-scope repo AND ticket is docs/config only |
| 7 | `visual-test` | visual-test | — | no frontend files changed in any in-scope repo AND no UI keywords in ticket |
| 8 | `e2e` | e2e | — | no e2e suite in any in-scope repo AND ticket is backend-only |
| 9 | `agent-review` | agent-review | **sign-off before commit** | — |
| 10 | `output` | output-summary | — | — |

## Control Flow

```
mkdir -p ~/.claude/daac/KEY
read status.json (create {} if missing)

for stage in [fetch, locate, plan, implement, simplify, unit, visual-test, e2e, agent-review, output]:
    if status[stage] in [pass, skipped, approved]:
        continue

    if --redo-STAGE flag present and stage matches:
        clear status[stage], proceed

    decision = evaluate_should_run(stage)
    if decision == skip:
        set status[stage] = skipped
        continue
    if decision == ask:
        ask user "Run [stage]? [reason for ambiguity] (yes / no / force)"
        if no: set status[stage] = skipped, continue

    if stage == plan AND status[plan] != approved:
        invoke Skill: plan-solution
        present plan.md
        say: "Plan ready — reply **approve** to start implementation, or describe changes."
        halt — wait for user

    if stage == agent-review AND invoke completes:
        present output-summary preview (per-repo diff stats, test results, screenshots)
        say: "Review complete — reply **ship it** to commit and open one PR per touched repo, or describe issues."
        halt — wait for user
        if user says ship it:
            for each repo in repo.json.repos where in_scope == true:
                git commit in that repo's working_path
                gh pr create from that working_path
                # branch name is identical (ticket.branch_name, e.g. feature/PROJ-321) across repos so PRs are correlated
            set status[human] = approved

    resolve stage implementation (see "Stage Overrides"):
        project override .claude/syzygy/overrides/[stage key].md
        else user override ~/.claude/syzygy/overrides/[stage key].md
        else plugin skill [stage skill name]
    if override with mode: extend → run plugin skill AND override steps in declared position
    if override with mode: replace → run override INSTEAD of plugin skill
    else → invoke Skill: [stage skill name]
    write result to status.json

    if result == fail:
        set status[stage] = fail
        halt: "Stage [stage] failed. See ~/.claude/daac/KEY/[result-file]. Fix or re-run with --skip-[stage]."
        stop

present output.md to user
```

## `evaluate_should_run` Logic

Run this check **before** invoking each stage. Read `ticket.json` for pre-implement stages; read git diff for post-implement stages.

For multi-repo tickets, evaluate signals across **all** repos in `repo.json` — a "no test runner" decision applies only when **every** touched repo lacks one.

**simplify:**
- SKIP if: no in-scope repo has any non-test code changes in `git diff main...HEAD` (purely-doc / config tickets gain nothing from simplify)
- RUN otherwise

Simplify must run **before** the test stages so unit/visual-test/e2e validate the simplified code. Any behavior regression simplify introduces is then caught by the test suite — never silently shipped.

**unit:**
- SKIP if: no `*.csproj`, `package.json`, `requirements.txt`, or `pyproject.toml` in **any** touched repo AND (ticket issuetype is "Documentation" OR all changed files across all repos are `.md`/`.json`/`.yaml`/config)
- ASK if: at least one touched repo has a test runner but all changed files look like config
- RUN otherwise

**visual-test:**
- SKIP if: combined git diff across touched repos has no `.tsx`, `.vue`, `.html`, `.css`, `.scss` files AND ticket summary + description + labels contain none of: UI, frontend, design, component, page, view, visual, screen
- ASK if: ticket mentions layout/style but no frontend diff yet (pre-implement call)
- RUN otherwise

**e2e:**
- SKIP if: no `playwright.config.*`, `cypress.config.*`, or `e2e/` directory in **any** touched repo AND ticket has no UI keywords and no HTTP surface keywords
- ASK if: e2e config absent but ticket has UI scope
- RUN otherwise

**Override flags:** `--skip-simplify/unit/e2e/visual` force skip; `--force-e2e/visual` force run regardless of conditions; `--worktree` is forwarded to `implement` so it creates isolated worktrees instead of branching inside each in-scope repo's existing checkout.

## Stage Overrides

Each stage is a virtual method with the plugin skill as the default implementation. Before invoking a stage, resolve in this order (first match wins):

1. **Project override** — `.claude/syzygy/overrides/<stage key>.md` in the repo being worked on
2. **User override** — `~/.claude/syzygy/overrides/<stage key>.md`
3. **Plugin default** — the daac skill from the Stages table

`<stage key>` is the Stage key column from the Stages table (`fetch`, `locate`, `plan`, `implement`, `simplify`, `unit`, `visual-test`, `e2e`, `agent-review`, `output`).

Override files declare their mode in frontmatter:

```yaml
---
stage: implement
mode: replace        # or: extend
position: after      # extend only: before | after the plugin default
---
```

- `mode: replace` — the override file IS the stage. The plugin skill is not invoked. The override must still honor the stage's handoff contract (write the same result files and `status.json` entry the Stages table expects).
- `mode: extend` — the plugin default runs, plus the override's steps `before` or `after` it (the `super()` call). The stage result is recorded only after both have run; if either part fails, the stage fails.
- An override with missing/invalid frontmatter is an error: halt the stage and tell the user which file to fix — never silently fall back to the default.
- Multi-repo tickets: the project override is read from each in-scope repo's checkout; a repo without one uses the user override or default. Stage-level overrides apply per repo.
- Overrides change *behavior*; they do not bypass human gates, `evaluate_should_run`, or error handling — those belong to the orchestrator.

## Human Gates

**Plan approval** — After plan-solution writes `plan.md`, present it and halt. On "approve": set `status.plan = approved` and continue. On revision request: re-invoke plan-solution, do not advance to implement.

**Final sign-off** — After agent-review, present: per-repo diff stat, unit pass/fail (per repo), e2e pass/fail (per repo), screenshots list, review findings. Halt. On "ship it": for each in-scope repo, commit staged changes in its `working_path` and run `gh pr create` (branch name is identical across repos: `ticket.branch_name`, i.e. `feature/<KEY>` or `bugfix/<KEY>`). Set `status.human = approved`. Never auto-push.

## Error Handling

- Halt immediately on any stage failure — never silently continue.
- Surface the result file path and a suggested fix or skip flag.
- Never log or post credentials to the tracker or any file.
- Never amend published commits; always create new ones.

## Resuming

Re-run `/ship KEY` to resume from first incomplete stage. Use `--redo-STAGE` to force re-run a completed stage (e.g. after manual fix).
