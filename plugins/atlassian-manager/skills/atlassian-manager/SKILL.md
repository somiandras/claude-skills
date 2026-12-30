---
name: atlassian-manager
description: Manage Jira issues and Bitbucket pull requests using REST API CLIs. Use for fetching tickets, transitioning issues, creating/merging PRs, or any Atlassian operations.
model: sonnet
---

# Atlassian Manager Skill

Uses the `jira-api` and `bitbucket-api` CLIs from the **`atlassian-api-cli`** tool.

## Dependency: `atlassian-api-cli`

The CLIs are **not** bundled with this plugin — install them once as a global `uv` tool
(source lives at `tools/atlassian-api-cli` in the `somiandras/claude-skills` repo):

```bash
# From the repo (canonical):
uv tool install "git+https://github.com/somiandras/claude-skills.git#subdirectory=tools/atlassian-api-cli"
# …or from a local checkout:
uv tool install /path/to/claude-skills/tools/atlassian-api-cli
```

This puts `jira-api`, `bitbucket-api`, and `atlassian-api` on PATH. If they're missing,
that's the fix. Then bootstrap the config below with `atlassian-api config init`.

## Configuration

All IDs (cloud IDs, project keys, board/issue-type/transition IDs, Bitbucket
workspace, repo slugs, dest branches) live in a single config file at
`$XDG_CONFIG_HOME/atlassian-cli/config.yaml` (default
`~/.config/atlassian-cli/config.yaml`). Each org can hold its own credentials
(`email`, `jira_api_token`, `bitbucket_api_token`); any left out fall back to
the environment variables `ATLASSIAN_EMAIL`, `JIRA_API_TOKEN`,
`BITBUCKET_API_TOKEN`.

The file may contain tokens: **never read it directly** — use
`atlassian-api config show`, which masks them.

| Command | Purpose |
|---------|---------|
| `atlassian-api config show` | Print the resolved config (tokens masked) |
| `atlassian-api config path` | Print the config file location |
| `atlassian-api config init` | Write a blank template (`--force` to overwrite) |

Run `config show` for current values rather than duplicating them here.

The config supports multiple **orgs** (Atlassian sites + Bitbucket workspaces).
Commands **auto-route** to an org by JIRA ticket prefix (`ABC-123`) or Bitbucket
repo slug; `--org <name>` overrides, and `default_org` covers commands with no
prefix/slug (e.g. `search`, `link-types`, `release-version`).

The config maps each ticket prefix to its repo and destination branch, for example
`ABC-*` ↔ `example-repo` (dest `master`). A repo slug can differ from the local folder
name: take slugs from `config show` or the `CLAUDE.md` that applies to the session.
`ABC`, `XYZ`, `example-repo` and `other-repo` below are placeholders.

## Jira CLI Reference

```bash
# Get / Search
jira-api get ABC-1234                       # Shows parent, linked issues (with link IDs), attachments
jira-api search "project=ABC AND status='In Progress'"
jira-api search "project=ABC AND sprint in openSprints()" --limit 10

# Transitions
jira-api transition ABC-1234 in_progress    # or: done, 21 (by ID)
jira-api transitions ABC-1234               # List available transitions

# Sprint
jira-api active-sprint
jira-api set-sprint ABC-1234                # Add to active sprint
jira-api set-sprint ABC-1234 1575           # Specific sprint by ID

# Create (--project is required — routes to the org by prefix)
jira-api create-issue "Title" --project ABC --type Task
jira-api create-issue "Title" --project ABC --type Bug --labels "bug,urgent"
jira-api create-issue "Title" --project ABC --type Epic --description "..."
jira-api create-issue "Title" --project ABC --type Task --parent ABC-1234
jira-api create-issue "Title" --project XYZ --type Feature

# Update
jira-api update ABC-1234 --summary "..." --description "..." --labels "..." --assignee "..." --priority "High"
jira-api update ABC-1234 --description-file /tmp/desc.md   # Multi-line description from a file (also on create-issue)

# Assignees — no external lookup needed (token needs the read:jira-user scope)
jira-api whoami                            # Your account ID (for "assign to me")
jira-api find-user "Jane Doe"           # Resolve a name/email to account ID(s)
jira-api update ABC-1234 --assignee me       # Assign to the token owner (you)
jira-api update ABC-1234 --assignee "jane@example.com"  # Name/email → resolved to account ID
jira-api update ABC-1234 --unassign         # Clear the assignee (an empty --assignee is an error)

# Comments
jira-api comment ABC-1234 "Comment text"
jira-api comments ABC-1234

# Issue Links — reads as: <outward> <link_type> <inward>
jira-api link-types                                # List available link types
jira-api link ABC-1234 Blocks ABC-5678               # ABC-1234 blocks ABC-5678
jira-api link ABC-1234 Relates ABC-5678 -c "Note"    # With optional comment
jira-api unlink 12345                              # Remove by link ID (from `jira-api get`)

# Versions
jira-api versions ABC
jira-api create-version 2026-02-10 --project ABC --date 2026-02-10 --description "..."
jira-api release-version 12345
jira-api set-fix-version ABC-1234 2026-02-09        # Replaces existing
jira-api set-fix-version ABC-1234 2026-02-09 --add  # Adds to existing
```

**Common JQL:**
- ABC: `project = ABC AND sprint in openSprints() AND status != Done`
- XYZ: `project = XYZ AND status != Done`

## Bitbucket CLI Reference

```bash
# Pull Requests
bitbucket-api prs example-repo --state OPEN
bitbucket-api pr example-repo 123

# Diff — prints to stdout, or use -o to save straight to a file (no shell redirect needed)
bitbucket-api diff example-repo 123
bitbucket-api diff example-repo 123 -o /tmp/pr-123.diff

# Create PR (auto-transitions linked JIRA ticket to Review).
# --dest is optional: defaults to the repo's configured dest branch.
# For a multi-line description, write the body to a file and use --description-file —
# inline newlines render as literal \n in the PR otherwise. This sets the full
# description at creation time, so no follow-up update-pr round is needed.
bitbucket-api create-pr example-repo feature/ABC-1234-add-feature "ABC-1234: Add feature" \
    --description-file /tmp/pr-body.md
bitbucket-api create-pr other-repo feature/XYZ-1234-add "XYZ-1234: Add feature"   # dest develop from config
bitbucket-api create-pr example-repo feature/ABC-1234-fix "Fix" --dest master --no-transition

# Update PR title/description (fix a botched description in place)
bitbucket-api update-pr example-repo 123 --title "ABC-1234: New title"
bitbucket-api update-pr example-repo 123 --description "## Summary\nSingle-line only"
# For multi-line descriptions, write to a file and use --description-file — inline
# newlines render as literal \n in the PR otherwise.
bitbucket-api update-pr example-repo 123 --description-file /tmp/pr-body.md

# Approve — signals the PR is good to merge, without merging it
bitbucket-api approve example-repo 123
bitbucket-api unapprove example-repo 123    # Remove your approval

# Merge (deletes the source branch by default; --no-close keeps it)
bitbucket-api merge example-repo 123
bitbucket-api merge example-repo 123 --strategy squash
bitbucket-api merge example-repo 123 --no-close

# Decline — closes the PR without merging
bitbucket-api decline example-repo 123

# Comments
bitbucket-api comment example-repo 123 "Comment text"
bitbucket-api inline-comment example-repo 123 "Needs null check" --file src/utils.py --line 42
# --line is the destination-side (post-change) line — use for added/context lines.
# For a removed line, use --old-line (source side). Pass both for a changed line.
bitbucket-api reply-comment example-repo 123 456 "Fixed"
bitbucket-api comments example-repo 123              # All comments except deleted ones
bitbucket-api comments example-repo 123 --active     # Unresolved only
bitbucket-api resolve-comment example-repo 123 456    # Only inline/diff comments can be resolved
bitbucket-api delete-comment example-repo 123 456     # Permanent — cannot be undone

# Branches
bitbucket-api branches example-repo
bitbucket-api create-branch example-repo release/2026-02-10 --source master
bitbucket-api delete-branch example-repo feature/old-branch
```

## Release Workflow

```bash
jira-api create-version 2026-02-10 --project ABC --date 2026-02-10
bitbucket-api create-branch example-repo release/2026-02-10 --source master
bitbucket-api create-branch other-repo release/2026-02-10 --source develop
```

## Python API

Available via `from atlassian_api_cli import JiraAPI, BitbucketAPI` for complex operations. See package docs.

## Error Handling

| Error | Solution |
|-------|----------|
| `No '<key>' in the org config and <ENV_VAR> is not set` | Add the credential to the org in the config file, or set the environment variable |
| 401 Unauthorized | Check API token validity and scopes |
| 404 Not Found | Verify issue key or PR ID |
| 429 Rate Limited | Wait and retry |
