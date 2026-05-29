---
name: implement
description: Use when a plan has been approved and code changes need to be executed across the in-scope repos. Called by /ship or standalone after plan-solution. By default, branches and commits inside each repo's existing checkout; pass --worktree to use isolated git worktrees instead.
---

# implement

Executes an approved implementation plan across the repos listed in the plan's **In-scope repos** section. The branch name comes from `ticket.json` (`branch_name`, e.g. `feature/PROJ-321` or `bugfix/PROJ-450`) and is identical across every in-scope repo so the work is correlated across repos.

By default, the branch is created directly inside each in-scope repo's existing checkout (`local_path`). With `--worktree`, an isolated git worktree is created per in-scope repo instead — useful when the existing checkout is dirty or you want true isolation for parallel work.

## Usage

```
/implement TICKET-KEY [--worktree]
```

Prerequisites:
- `~/.claude/daac/TICKET-KEY/plan.md` exists
- `~/.claude/daac/TICKET-KEY/repo.json` exists with at least one entry in `repos`
- `status.plan == approved`

## Steps

1. **Load context**
   - Read `plan.md`, `repo.json`, and `ticket.json`.
   - Capture `branch_name` from `ticket.json`. Halt with a clear error if the field is missing — instruct the user to re-run `/fetch-ticket TICKET-KEY` first (older handoffs predate the field).
   - The plan's **In-scope repos** section is the authoritative list of repos to touch. Repos in `repo.json.repos` not on that list are context-only — leave them alone.
   - For each in-scope repo, re-read `[repo.local_path]/CLAUDE.md` for conventions. Each repo's CLAUDE.md governs work inside that repo.
   - Detect mode: `--worktree` flag → worktree mode; otherwise → default (in-place) mode.

2. **Prepare working trees (in-scope repos only)**

   For each repo named in the plan's **In-scope repos**:

   1. **Always — sync the local checkout against latest origin** (this happens in `repo.local_path` regardless of mode):
      - Detect the base branch: `main` if it exists locally, otherwise `master`.
      - `git fetch origin` in `local_path`.
      - `git switch <base>` then `git pull --ff-only origin <base>`.
      - **Halt** if any of the following:
        - The working tree has uncommitted or untracked changes (`git status --porcelain` non-empty) and the user did not pass `--worktree`. Tell the user: *"`<repo>` has local changes; commit/stash them or re-run with `--worktree` to keep this checkout untouched."*
        - The pull is not fast-forwardable (local base diverged from origin). Tell the user which repo and ask them to resolve.

   2. **Default mode (no `--worktree`)**:
      - From the just-pulled base branch in `local_path`, run `git switch -c <ticket.branch_name>` (or `git switch <ticket.branch_name>` if it already exists from a resumed run — verify it diverges from the base before continuing).
      - Set `repos[i].in_scope = true` and `repos[i].working_path = repo.local_path` in `repo.json`. Do **not** set `worktree_path`.

   3. **Worktree mode (`--worktree`)**:
      - Invoke skill: `superpowers:using-git-worktrees`.
      - Branch name: `<ticket.branch_name>` (e.g. `feature/PROJ-321` or `bugfix/PROJ-450`) — identical across in-scope repos.
      - Worktree path: `[repo.local_path]/../[repo.name]-<branch_name with / replaced by ->` (e.g. `acme.billing.web-feature-PROJ-321`).
      - Confirm the worktree is on a clean branch diverged from the just-pulled base.
      - Set `repos[i].in_scope = true`, `repos[i].worktree_path = <worktree path>`, and `repos[i].working_path = <worktree path>`.

   For each candidate repo **not** in scope: stamp `"in_scope": false` on its entry. Do not branch, do not worktree.

   If the plan's in-scope list is empty, halt — every plan must touch at least one repo or be marked as a no-op separately.

3. **Execute plan**
   - Invoke skill: `superpowers:executing-plans`.
   - Each plan step that touches code names its target repo. Work in that repo's `working_path`.
   - If a plan step names a repo that is not in the in-scope list, halt and ask — the plan is inconsistent.
   - If a plan step does not name a repo, halt and ask the user which repo it applies to.
   - Log every significant action (file created/modified/deleted, commands run, repo) to `~/.claude/daac/TICKET-KEY/implementation.log`. Prefix each line with `[repo.name]`.
   - Use `superpowers:verification-before-completion` before claiming any step done.

4. **Verify**
   - For each in-scope repo's `working_path`, run that repo's build/compile step (detected from CLAUDE.md or repo type: `dotnet build`, `npm run build`, etc.).
   - Confirm no build errors in any in-scope repo before writing `status.implement = pass`.

5. **Update status**
   - Write `status.implement = pass`.
   - Confirm every entry in `repo.json.repos` has an explicit `in_scope` flag. Entries with `in_scope: true` must have `working_path` set; in worktree mode they also have `worktree_path`. `in_scope: false` entries have neither.

## Rules

- Always branch from latest `origin/<base>` — fetch + ff-only pull before creating `<ticket.branch_name>`. Halt on divergence rather than guess.
- Default mode commits land directly on `<ticket.branch_name>` in each in-scope repo's checkout. Worktree mode (`--worktree`) keeps the original checkout untouched.
- The branch name comes from `ticket.json.branch_name` (`feature/<KEY>` or `bugfix/<KEY>`) and is identical across every in-scope repo. Never invent a different prefix — many CI/CD systems only build `feature/`, `bugfix/`, or `release/` branches.
- If a step in plan.md is ambiguous about which repo it targets, halt and ask — do not interpret silently.
- Log failures to implementation.log with `[repo.name]` prefix and full context before halting.
- Never commit inside this skill — commits happen only after human sign-off in `/ship`.
- Follow each repo's CLAUDE.md conventions strictly when working inside that repo.
