---
name: locate-repo
description: Use when a ticket has been fetched and the correct team and local repositories need to be identified before planning or implementing. Called by /ship or standalone after fetch-ticket.
---

# locate-repo

Routes a ticket to the correct team and local repositories. Writes `repo.json` with the full set of repos involved in the ticket. Tickets routinely span multiple repos (e.g. front + back); this skill returns all of them.

## Usage

```
/locate-repo TICKET-KEY
```

Prerequisite: `~/.claude/daac/TICKET-KEY/ticket.json` must exist.

## Routing Pipeline

### Step 1 — Load config

Read `~/.claude/daac/config.json`. It contains:
- `project_key_map`: maps project key → `{ team, repos: [...] }`. `repos` is always an array. A non-empty array lists every repo the change should target. An empty array means locate-repo must ask.
- `keyword_overrides`: same shape as `project_key_map` entries, checked first against summary + description + labels + components.
- `teams`: team → list of repo names + local base path.
- `keyword_to_repo`: secondary keyword → repo array map, used after a keyword override matches a team but not a specific repo set.

### Step 2 — Keyword overrides (highest priority)

Scan `ticket.summary + ticket.description + ticket.labels + ticket.components` for override keywords. If any keyword override matches:
1. Adopt its `team`.
2. If its `repos` is non-empty, use that list and skip Step 3.
3. If empty, look up `keyword_to_repo` for any matched keyword and use the union of those arrays. If still empty, proceed to Step 4.

### Step 3 — Project key table lookup

Map `ticket.key` prefix (e.g. `PROJ`) against `project_key_map`. Adopt `team` and `repos`. If `repos` is non-empty, use it as-is. If empty, proceed to Step 4.

### Step 4 — Resolve missing repos

Reached only when no repos have been resolved. The team's `repos` list is the candidate pool.
1. Print the candidate pool grouped by team.
2. Ask the user: **"Which repo(s) does this ticket span? List one or more, comma-separated."**
3. The user may pick one, several, or paste a name not in the candidate pool (custom repo).
4. Use the user's selection as the repos array.

### Step 5 — Validate local paths

For each repo in the resolved list:
- Compute `local_path = [team.local_base]/[repo_name]` (expand `~`).
- Confirm the directory exists. If missing for any repo, ask the user for the local path of that specific repo before continuing.

### Step 6 — Check for CLAUDE.md (per repo)

For each repo, check whether `[local_path]/CLAUDE.md` exists. If any repo is missing CLAUDE.md, warn the user with the full list of missing files:
> "No CLAUDE.md found in: [repo-a], [repo-b]. CLAUDE.md contains project conventions required for planning and implementation. Create them before proceeding? (yes / skip)"

If user says yes, halt — do not write `repo.json` until each missing CLAUDE.md is created or explicitly skipped.

### Step 7 — Write `repo.json`

```json
{
  "team": "Team Beta",
  "workspace": "acme",
  "repos": [
    {
      "name": "acme.billing.api",
      "local_path": "/Users/you/projects/acme.billing.api",
      "has_claude_md": true
    },
    {
      "name": "acme.billing.web",
      "local_path": "/Users/you/projects/acme.billing.web",
      "has_claude_md": true
    }
  ]
}
```

Each in-scope entry gains `in_scope: true` and `working_path` (and, in `--worktree` mode, also `worktree_path`) later, written by `implement`.

### Step 8 — Update status.json

Set `status.locate = pass`.

## Rules

- Never silently drop repos the user listed — every entry must be validated and written.
- If CLAUDE.md is missing in any repo, always warn. Never skip silently.
- Local paths must be confirmed to exist on disk before writing repo.json.
- The repos array preserves user-specified order. Order has no semantic meaning, but is preserved for log readability.
