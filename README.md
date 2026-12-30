# claude-skills

Personal Claude Code plugins, distributed via the marketplace mechanism so the
same versions run on my laptop and in CI (GitHub Actions, Bitbucket Pipelines)
without per-project drift.

## Plugins

| Plugin | What it does |
|--------|--------------|
| `code-review` | Review a PR or branch diff using 6 parallel specialized reviewers (logic, style, tests, security, logging, frontend) and a strict final filter that drops pedantic findings. |
| `atlassian-manager` | Manage Jira issues and Bitbucket pull requests via the jira-api/bitbucket-api CLIs (config-driven, multi-org). Requires the atlassian-api-cli tool. |
| `dev-flow` | Plan and build a piece of work in any repo: product spec, implementation design, kata epic, then a build to one PR. Requires the kata CLI and the `code-review` plugin. |
| `docker-guard` | Launch a background session that coordinates the Docker Desktop work of parallel Claude sessions on one Mac and keeps the Docker disk free. |
| `hurl` | Conventions for HTTP requests and API tests with [Hurl](https://hurl.dev): variable and secret syntax, file layout, credential handling and assert rules. Requires the hurl CLI. |

### dev-flow

| Step | Command | Result |
|------|---------|--------|
| 1 | `/dev-flow:brainstorming <idea>` | An approved product spec |
| 2 | `/dev-flow:implementation-design <spec path or ticket key>` | A committed design, a feature branch with its worktree, and a kata epic |
| 3 | `/dev-flow:start-build <epic or ticket key>` | A background build that ends in one PR |

Each repo it is used in needs a kata project (`kata init`) and a `CLAUDE.md`
that says where product specs go, how branches and worktrees are created, which
checks to run and how PRs are opened. The skills ask for whatever is missing.

The `brainstorming` skill is adapted from
[superpowers](https://github.com/obra/superpowers) by Jesse Vincent, under the MIT
license in `plugins/dev-flow/skills/brainstorming/LICENSE`.

### docker-guard

`/docker-guard:docker-guard [notes]` starts the background session `docker-guard`. Other
sessions message it before an image build, a stack-up or a test run and wait
for its go.

It removes unnamed unused volumes, day-old untagged images and week-old build
cache without asking. To let it also remove what deleted ticket worktrees left
behind, set its options at install:

```bash
claude plugin install docker-guard@somiandras-skills \
  --config workspace=/path/to/repos \
  --config ticket_prefixes=proj,ops \
  --config required_repos=api,web
```

| Option | Meaning |
|--------|---------|
| `workspace` | Folder that holds the git repos |
| `ticket_prefixes` | Ticket key prefixes that worktrees and Compose projects start with |
| `required_repos` | Optional: repos that must be found in the workspace, or the cleanup refuses to run |

## Local install (laptop)

```bash
claude plugin marketplace add https://github.com/somiandras/claude-skills.git
claude plugin install code-review@somiandras-skills
```

Updating: `claude plugin marketplace update somiandras-skills`.

After installing, remove the user-level copies under `~/.claude/skills/code-review/`
and `~/.claude/agents/*-reviewer.md` so there's no shadowing — the plugin owns
those now.

## CI install (GitHub Actions)

```yaml
- uses: anthropics/claude-code-action@v1
  with:
    claude_code_oauth_token: ${{ secrets.CLAUDE_CODE_OAUTH_TOKEN }}
    plugin_marketplaces: 'https://github.com/somiandras/claude-skills.git'
    plugins: 'code-review@somiandras-skills'
    prompt: '/code-review:code-review ${{ github.repository }}/pull/${{ github.event.pull_request.number }}'
```

## CI install (Bitbucket Pipelines)

Same pattern — clone this repo as a marketplace via HTTPS, no auth needed since
the repo is public.

## Layout

```
.claude-plugin/marketplace.json     # marketplace manifest
plugins/
  code-review/
    .claude-plugin/plugin.json      # plugin manifest
    skills/
      code-review/
        SKILL.md                    # entry — auto-triggers on review requests
        workflow.md                 # full procedure, read on demand
    agents/                         # plugin-scoped subagents
      logic-reviewer.md             # invoked as code-review:logic-reviewer
      style-reviewer.md
      test-reviewer.md
      security-reviewer.md
      logging-reviewer.md
      frontend-reviewer.md
      findings-filter.md            # final gate over all reviewers' findings
  dev-flow/                         # same layout: three skills, four build agents
  docker-guard/                     # one skill with its scripts, one agent
  hurl/                             # one skill, SKILL.md only
```

The `code-review` skill auto-triggers when the user asks to review a PR / branch / diff
(via the description match in SKILL.md), and is also explicitly invocable as
`/code-review:code-review <args>`.

## Versioning

Bump `version` in `marketplace.json` and the affected plugin's `plugin.json`
together. Installs track `main`, so a push is the release — no tagging step.
