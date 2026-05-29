---
name: fetch-ticket
description: Use when starting work on a ticket / issue / work item and its details need to be fetched and saved to the daac handoff directory. Called by /ship or standalone with a ticket key. Tracker-agnostic — works with any issue tracker, or with details pasted by the user.
---

# fetch-ticket

Acquires a work item (ticket, issue, or task) from whatever source the user has, and writes a normalized `ticket.json` to the daac handoff directory.

This skill is **tracker-agnostic**. It does not require any specific issue tracker or MCP server. If a tracker integration is available it will use it; otherwise it falls back to a URL, a local file, or details the user pastes.

## Usage

```
/fetch-ticket TICKET-KEY
```

`TICKET-KEY` is just an identifier for the handoff directory and branch name. It can be a Jira key (`PROJ-321`), a Linear/GitHub issue id, or any short slug you choose (`add-csv-export`).

Or called by `/ship` as stage `fetch`.

## Steps

1. **Create handoff dir** if missing: `mkdir -p ~/.claude/daac/TICKET-KEY`

2. **Acquire the work item.** Use the first source that applies, in this order:

   1. **Connected tracker MCP (optional).** If an issue-tracker MCP server is connected (e.g. Atlassian/Jira, Linear, GitHub Issues), use it to fetch the item by `TICKET-KEY`. Example with the Atlassian MCP: call `jira_get_issue` with `fields: summary,description,issuetype,labels,components,priority,status,assignee,reporter,comment,parent,attachment` and `comment_limit: 5`. Map the tracker's fields onto the schema in step 6.
   2. **URL.** If the user provided a work-item URL (or `TICKET-KEY` is a URL), fetch it with `WebFetch` and extract title, description, type, and any visible metadata.
   3. **Local file.** If a file path was provided, read it and parse summary/description from its contents.
   4. **Paste / manual.** Otherwise, ask the user to paste the work item, or to provide at minimum a one-line **summary** and a **description**. Do not invent scope — if the description is too thin to plan from, ask follow-up questions before writing `ticket.json`.

   Record which source was used in `ticket.json` as `"source"` (`"jira"`, `"linear"`, `"github"`, `"url"`, `"file"`, or `"manual"`).

3. **Fetch parent / related context** *if the source provides it* (e.g. a Jira parent epic, a GitHub tracking issue). Capture the parent's summary, type, status, and description — it often holds the scope that frames this item. If the source has no concept of a parent, set `"parent": null`.

4. **Transcribe images** *if the source has attachments or the user supplies them*:
   - Download/collect each image (png, jpg, jpeg, gif, webp, svg) into `~/.claude/daac/TICKET-KEY/attachments/`. (With the Atlassian MCP, `jira_download_attachments` does this; otherwise ask the user to drop files into that folder, or skip.)
   - Use the Read tool on each image, then write a faithful transcription (all visible text verbatim) and a concise description (layout, UI elements, diagrams) into `images.md`.
   - Cross-reference each entry with its filename and where it appears in the description.

5. **Derive `branch_name`** so CI (which commonly only builds `feature/`, `bugfix/`, `release/` prefixes) accepts it:
   - If the item type is a bug/defect → prefix is `bugfix/`
   - Otherwise (story, task, feature, docs, …) → prefix is `feature/`
   - `branch_name = prefix + TICKET-KEY` (e.g. `feature/PROJ-321`, `bugfix/add-csv-export`). Sanitize the key for git refs (replace spaces/illegal chars with `-`).

6. **Write `ticket.json`** to `~/.claude/daac/TICKET-KEY/ticket.json`:
   ```json
   {
     "key": "PROJ-321",
     "source": "jira",
     "summary": "...",
     "description": "...",
     "issuetype": "Story",
     "branch_name": "feature/PROJ-321",
     "labels": [],
     "components": [],
     "priority": "Medium",
     "status": "In Progress",
     "assignee": "...",
     "reporter": "...",
     "parent": {
       "key": "PROJ-300",
       "summary": "...",
       "issuetype": "Epic",
       "status": "In Progress",
       "description": "..."
     },
     "images": [
       {
         "filename": "image-1.png",
         "path": "attachments/image-1.png",
         "description": "...",
         "transcription": "..."
       }
     ]
   }
   ```

   Fields the source doesn't provide should be `null` (or `[]` for lists). If there's no parent, set `"parent": null`. If there are no images, set `"images": []`.

7. **Write `images.md`** to `~/.claude/daac/TICKET-KEY/images.md` with one section per image: filename, where it's referenced, description, full transcription. Skip if no images.

8. **Update status.json**: set `status.fetch = pass`

9. **Print summary** to user: key, summary, type, status, source, assignee, parent (key + summary if present), image count, branch name.

## Rules

- **Never assume a specific tracker.** Jira/Atlassian is one optional source, not a dependency. The skill must succeed with nothing more than details the user pastes.
- `branch_name` is the authoritative branch every downstream skill must use. Bug/defect → `bugfix/<KEY>`, everything else → `feature/<KEY>`. Downstream skills MUST read `ticket.branch_name`, never recompute it.
- Never truncate the description — store full text; it drives repo routing and planning.
- Never truncate image transcriptions — capture every visible word, including labels, button text, error messages, and code shown in screenshots.
- If `TICKET-KEY` cannot be resolved from any source and the user provides nothing, halt with a clear error — do not create an empty `ticket.json`.
- If `ticket.json` already exists and `status.fetch` is `pass`, confirm with the user before overwriting.
- If a parent/related fetch fails (permissions, deleted), record `"parent": { "key": "...", "error": "..." }` and continue — don't halt the pipeline.
- If an image download or transcription fails, record `"transcription": null, "error": "..."` for that image and continue.
