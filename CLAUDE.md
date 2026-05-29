# Contributing to DaaC

This repo is **both** a Claude Code plugin (the `daac` plugin lives under `skills/` and `daac/`) **and** a marketplace (`.claude-plugin/marketplace.json` registers the plugin for distribution). Both roles ship from the same `main` branch.

## Skill authoring

All skills follow the [agentskills.io specification](https://agentskills.io/specification).

Key rules:
- Frontmatter `name`: letters, numbers, hyphens only — no special characters
- Frontmatter `description`: starts with "Use when..." — describes triggering conditions only, never the workflow
- Every skill change requires testing per the `superpowers:writing-skills` skill before merging
- No skill ships without a failing baseline test first (RED → GREEN → REFACTOR)

## Adding a new skill

1. Create `skills/your-skill/SKILL.md`
2. Run a pressure scenario without the skill (document baseline)
3. Write the skill to address the baseline failures
4. Test that an agent now complies with the skill present
5. Open a PR — include test evidence in the description

## Versioning

Because this repo is both a plugin and a marketplace, **every version bump must update all three files in lockstep**:

1. `.claude-plugin/plugin.json` — the plugin manifest itself.
2. `package.json` — the npm-style version (kept in sync).
3. `.claude-plugin/marketplace.json` — the registry entry Claude Code reads to detect upgrades. **Without bumping this, `/plugin update daac@daac-marketplace` is a no-op** even after the new commit is on `main`.

Use semver: patch for fixes, minor for new skills, major for breaking changes.

## Config template

`daac/config.template.json` is the example list of teams, repos, and routing rules. It ships with a fictional `acme` org — users replace it with their own when they install. Keep it illustrative: enough entries to demonstrate every routing path (direct project-key map, empty-repos→ask, keyword overrides, keyword-to-repo secondary map, multi-repo spanning).
