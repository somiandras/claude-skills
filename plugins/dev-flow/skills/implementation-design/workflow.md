# implementation-design — from product spec to a buildable plan

## Requirements

- The `kata` CLI, with the repo bound to a kata project (`kata init`). kata
  holds the epic, its subtasks and the state the build restarts from. If the
  command or the binding is missing, stop and tell the user; do not plan in
  another tracker.
- The `code-review` plugin, which the build's checkpoints use.

## Launch the design session

The design runs in its own background session, `design-<KEY>`, started in
the repo the work is built in, so this skill can be invoked from anywhere,
a brainstorm session included. If the instructions that came with the
invocation contain "This is the design session.", you are that session: skip
this section and start at "Talking to the user". Otherwise your only job is to
launch it; you do not design, plan or check anything else yourself.

1. **Work out `<KEY>` and the repo.** `<KEY>` follows the rule under "Input";
   read only as much of the spec or ticket as that needs. The repo is the one
   the spec or ticket says the work is built in (for a ticket, a
   `CLAUDE.md` that applies to the session may say which repo its project
   belongs to). If either is unclear, ask
   the user.
2. **Check for a running design session.** Run `ListAgents`. If
   `design-<KEY>` is listed, do not launch a second one: send it the user's
   instructions, if any, with `SendMessage`, tell them to attach to it, and
   stop.
3. **Launch** from the repo's main checkout, never from inside a worktree
   (the session starts in the directory it is launched from, and Phase 0
   creates the worktree from there). Pass the spec as an absolute path, and
   escape double quotes, backticks, `$` and backslashes in the user's
   instructions:
   ```bash
   cd <repo main checkout> && claude --bg --permission-mode auto --autocompact 400k --name "design-<KEY>" "/dev-flow:implementation-design <spec path | ticket key> This is the design session. <the user's instructions, if any>"
   ```
4. **Report** to the user in a few lines: `design-<KEY>` is running; they can
   attach from `claude agents`; it sends a push notification each time it
   waits for them (the scope and limits, the decisions, any question). Then
   stop.

The design session sends a `PushNotification` whenever it stops to wait for
the user, with one line on what it needs.

The product spec says **what** to build and why. This skill works out **how**,
in this code and against the real data, before any work is split up: what the
code does today, what changes where, which data facts the spec relies on and
whether they hold, how the tools behave, and where the spec and reality
disagree. The user answers the open questions once, in one document, with the
whole picture in front of them. Only then is the work broken down.

Nothing is built here. The output is a committed design folder and a kata epic
that a build session can run without asking design questions.

## Talking to the user: plain English, always

The user does not memorize the spec, the design or kata. In everything you say
to them and everything you write for them to read (`index.md`, `decisions.md`,
questions, reports), never refer to something by a code, step label, ticket
or issue key, area name or number alone: not "C1", "P5", "D7", "ab12". Say what it is in plain words: "the clean-up that removes the old
code path once all callers use the new one". A code may follow in
parentheses when they need it to look something up, never instead of the
words. The same holds when you quote the spec: translate its labels.

## Input

- The path to the approved product spec (in this repo, another repo or a
  notes folder). Read it in full. Record its path and, if it is in git, its commit.
  A ticket key instead of a path means the ticket is the spec: its
  description and comments, read in full; record that in `index.md` ("ticket
  ABC-123 description: the spec"). If they leave what to build unclear, ask
  the user before Phase 1 rather than designing around a guess.
- Anything else the user says. By default the whole spec is designed and built;
  follow what they say if they narrow it. If they point to earlier work on the
  same goal (old branches, specs, kata epics), treat it as research input
  only: facts it found are worth reusing, its code and its decisions are not
  binding. Tell every investigator about it.

`<KEY>` below names the work in the branch, the design folder, commit
messages and the kata epic: the one ticket the spec or the user names for the
work (for example `ABC-123`), else a short slug from the spec title. The work
is one ticket on one feature branch; it is not split into more tickets. If the
spec names several tickets, ask which one is the work's ticket. For a small
piece of work, expect one or two areas.

## The repo's specifics

This skill holds no rules of its own about a particular repo. Before Phase 0,
read the repo's committed `CLAUDE.md` (and the files it points to) for the
repo facts, and any other `CLAUDE.md` that applies to the session for the
user's tooling: the kata project, tracker and PR commands,
database connections. Collect:

| What | Used in |
|---|---|
| How to start work: ticket handling, branch naming, base branch, how to create the worktree | Phase 0 |
| The kata project and how to address it | Phases 0 and 6 |
| How to read production or shared data safely (read-only connections, tools) | Phase 2 |
| What a trial run can use (local stack, test databases) | Phase 3 |
| The fast checks (lint, types, unit tests) | Phase 6, subtask bodies |
| How the whole change is verified (test suites, builds, migrations, end-to-end runs) | Phase 6, checkpoints |

Look in the repo itself too (README, justfile or Makefile, scripts, CI
config) when `CLAUDE.md` does not say. Write the repo facts into `index.md`
(Phase 0), with where each came from. The design folder is committed and
teammates read it: the user's tooling (kata refs and project, tracker and PR
commands, connection names, their personal skills and agents) goes only into
the kata epic body, never into `index.md` or any other committed file. Say
"the read-only production connection", not its name. If something the work
needs cannot be found, ask the user; do not guess a connection or a command.

What agents must not do is not a repo rule: it depends on the work. It is
decided for each piece of work, in Phase 1 ("Limits for this work").

## Who does what

- **This session** (interactive) leads: splits the work, launches the
  investigators, merges their results, talks to the user, writes the decisions
  and the breakdown.
- **Investigators, trial runners and the cross-area checker** are subagents
  (Agent tool, `subagent_type: general-purpose`, model inherited). They run in
  this session's worktree (they inherit its working directory), write only
  their own output file and return a short summary. Full results live in the
  files, not in this session's context.
- **The user** confirms the scope and area split and answers `decisions.md`.
  Those answers are their sign-off: the breakdown follows without another
  approval.

## Phase 0 — Set up the branch and the design folder

1. If there is a ticket, read it through the tracker the repo uses. If it is
   not yet In Progress and the repo's start-work flow moves tickets there,
   move it. The ticket is where people outside these sessions follow the
   work: keep it current as "Keeping the ticket current" says.
2. Create the feature branch and worktree the way the repo starts work, from
   its base branch. Where the repo has `WorktreeCreate` / `WorktreeRemove`
   hooks, that is always `EnterWorktree(name=<branch>)`, so the repo's own
   setup steps run; never a plain
   `git worktree add`. Check first that no branch with that name exists; if one
   does, choose another name. All of the work is built on this one branch and
   worktree.
3. Create `docs/specs/<KEY>/` with `index.md`: the spec path and commit, the
   scope and what is out of scope, the prior material, the repo specifics you
   collected, and the area table (filled in Phase 1). Every design file of the
   work lives in this folder. If the repo keeps specs elsewhere, use that place
   and say so in `index.md`.

## Small work: the short path

Most standalone tickets are small: one area, a few files, nothing about the
data or the tools left to try. Decide after reading the spec and the code it
touches. If the in-scope work fits one area (a few modules in one app or
service) and you expect at most a few decisions, take this path and say so
when you show the user the scope:

- Phase 0 as written.
- Phase 1: one area. Show the user the scope, what is out of scope and the
  limits in one message, as written.
- Phase 2: investigate it yourself, no subagent, and write
  `design/<area>.md` from the same template and evidence rules.
- Phase 3: only trials whose answer changes the design; run them yourself
  under the same rules. If there are none, write no `trials.md`.
- Phase 4: skipped (one area has nothing to cross-check).
- Phase 5 as written: one batch of decisions, then straight on to Phase 6.
- Phase 6: one to three subtasks and one checkpoint at the end, before the
  PR. Add an earlier checkpoint only if a known risk needs one.

If the investigation shows the work does not fit one area, stop, tell
the user, and continue on the full path from Phase 1.

## Phase 1 — Split into areas

Read the spec end to end, then cut the in-scope work into **areas by code
location and component, not by ticket**. An area is what one investigator can
hold in mind: a few modules, one service, one slice of a data model. Usually
3–8 areas for a large piece of work.

For each area, write a row in `index.md`: name, the spec sections it covers,
the code paths it will read, and the questions you already expect.

Out-of-scope parts are not designed, but they are constraints. Where in-scope
work produces something an out-of-scope part will use (a table another team's
app reads, an API a later phase calls), or depends on something it will
change, the spec's description of it is treated as fixed: the interface is
designed to fit it, and any mismatch goes to Conflicts. List these
connections in `index.md` next to the out-of-scope list.

**Limits for this work.** Draft the list of what every agent working on this
work (in this skill and in the build) must never do, and what needs the user's
approval each time. Start from these, which hold for almost all work:

- merging into the base branch (`main`, `master`, `develop`) or any shared
  branch, pushing to it, force-pushing. The build's own PR is the expected
  exception: after their review, the user tells the build coordinator to merge
  and clean up, and that instruction is the approval. Write this limit so
  the agent merges when told and does not ask them again;
- deploying to any shared environment (production, staging, a shared dev
  server);
- writing to, migrating, restoring or deleting production or shared
  databases, storage or infrastructure;
- spending money or quota: paid or rate-limited external APIs, cloud
  resources;
- reading or printing secrets.

Then add what this repo and this spec make dangerous: scripts that deploy,
restart services or wipe data (find them in the justfile, Makefile and
scripts folder and name them), shared local resources other worktrees depend
on, production connections that are not read-only, external services the code
calls. For each, say whether it is never allowed or needs approval each time,
and in one line why. If the spec itself calls for one of these (the work
includes a deploy step, a production backfill), it stays a step for the user or
needs their approval, and the item says so.

Show the user the area table, what is out of scope and the limits in one message,
and wait for their OK or corrections. This is their only stop before the
decisions. Record the confirmed limits in `index.md`; they go verbatim into
every subagent prompt (see "Never" below) and into the kata epic body
(Phase 6), so build sessions get them too.

## Phase 2 — Investigate each area

Launch one investigator per area, in parallel (one message, several Agent
calls). Each prompt gives: the spec path and the sections for this area, the
scope, the prior material, the other area names (so it knows what it does not
own), the output path `docs/specs/<KEY>/design/<area>.md`, the template below,
the evidence rules, the repo's safe ways to read data, the never-list and the
shell rules. It returns at most 15 lines: counts of conflicts, trial runs and
choices made, and the most important finding.

**Template for `design/<area>.md`** (at most 150 lines; an area that needs
more is two areas):

1. **Current state.** What the code does today for everything this area
   changes, cited by file and function, model or setting name (line numbers
   go stale within days; use them only where one line is the point). Every
   reader and writer of each table, field, endpoint, function or setting the
   area changes (search the whole repo, and any other repos
   available to you that use the same data or interfaces).
2. **Changes.** File and function level: what is added, changed or removed,
   and why, tied to the spec section. Precise enough that an implementer
   chooses only how to write it, never what it should do. Rules that hold
   only for this work (keep the old table's types, match an existing
   contract, a naming scheme) are written here, not left to general
   instructions.
3. **Data facts.** Every assumption the spec makes about data, checked:
   counts, how often a field is empty, how well two sources match, value
   ranges, duplicates. Each fact: the number, the query, where it was run and
   the date. If the area has no data assumptions, say so.
4. **Interfaces.** What this area produces for others and what it consumes
   from them: tables and fields with types, endpoints and payloads, events,
   function signatures, configuration and environment variables, migrations,
   schedules.
5. **To try by running.** Assumptions about how a tool, library, service or
   environment behaves that reading the code and docs cannot settle. For each:
   the question, why the design depends on it, and the smallest run that
   answers it.
6. **Conflicts.** Where the spec and reality disagree, the spec is ambiguous,
   or the spec leaves a choice open. Each: what is at stake, the evidence, the
   options with their consequences, and a recommendation. When an option adds
   machinery the spec did not ask for, it states the estimated lines and
   upkeep next to the smaller alternative; the recommendation defaults to the
   smaller one. Changes to how the project runs locally that the spec did not
   ask for are separate work.
7. **Choices made.** Choices the investigator made itself because they are
   reversible and inside the spec (naming, file placement, test layout). One
   line each with the reason. The user can overrule any.
8. **Work units.** A proposed split of this area's changes into units of about
   one focused session each, in order, with the files each touches and what
   proves it done.

**Evidence rules** (give these to every investigator verbatim):

> - Every statement about code cites `file:line`. Every data fact gives the
>   number, the query, where it was run and the date.
> - Read production or shared data only in the ways listed in your prompt.
>   If none is listed, do not read it: write the question under "not
>   verified".
> - What you could not check is written as "not verified: <what>, because
>   <why>", never stated as fact.
> - Prior material is a lead, not evidence: re-check any fact you take from it.
> - Do not decide anything listed under Conflicts. Recommend, with reasons.
> - Your file is committed and shared: name a data source by its role ("the
>   read-only production connection"), never by connection name or host, and
>   include no personal or customer identifiers.
> - Write only your own output file. Change no code, commit nothing.

## Phase 3 — Trial runs

Collect every "To try by running" item. Run only the ones whose answer changes
the design; list the rest as known risks in `trials.md`. An item that would
need something the limits put under approval, or anything outside this
worktree, goes to `decisions.md` instead of running.

Run them one at a time (they share the worktree), each in a subagent with the
never-list and shell rules. A trial may edit files and use what the repo
specifics name for trial runs, within the limits, but it must leave
`git status` as it found it
and commits nothing. It appends to `docs/specs/<KEY>/trials.md`: the question,
exactly what was run, the result, and what it means for the design. That file
is committed and shared too: give the runner the evidence rule on naming data
sources by role and leaving out personal or customer identifiers. If the
environment is broken, record the trial as not run with the error and put it on
the user's list; do not work around it.

Update the affected area files with the results.

## Phase 4 — Check across areas

One subagent reads every area file and `trials.md` and checks:

- every interface one area consumes is produced by another, with the same
  names, types and keys;
- no two areas change the same function, file, table or setting in different
  ways;
- the order of changes works: migrations, dependencies between components,
  deploy steps, schedules;
- no two choices or recommendations contradict each other;
- every in-scope spec section is covered by some area.

It writes each problem into the Conflicts section of the area that should
change (with options and a recommendation, as investigators do) and returns a
list of what it added.

## Phase 5 — Decisions

Write `docs/specs/<KEY>/decisions.md` from every area's Conflicts, the trial
items that need the user, and the cross-area findings:

- Group by topic, not by area. Number the items D1, D2, …
- Each item, readable on its own by someone who has not followed the work: what
  is being decided in plain words; why it matters (what breaks or changes);
  the evidence, with a link to the area file section; the options with their
  consequences; your recommendation.
- Merge duplicates. Drop items that are not decisions (things you can settle
  from the evidence alone: settle them, and they stay as one-line "Choices
  made" entries in their area file, where the user can overrule them). No
  separate list of choices in `decisions.md`.
- If an answer would apply beyond this work (how strict tests are, what to do
  with existing lint errors, a recurring environment problem), say so in the
  item: the answer also goes into the repo's `CLAUDE.md` conventions.

Commit the design folder with the repo's message format and push, so
the user can read it in their editor too. Then print the decision list in the
session: one line per item with its number and the recommendation, and the
path to `decisions.md` for the detail. They answer by number ("D3: option b,
D7: as recommended", or a free-text answer).

Write each answer back: the area files change to match, and the item in
`decisions.md` is reduced to its title and "Decided: <answer> (<date>)"; the
What, Options and Recommendation text is deleted once answered (the area file
holds the evidence). `decisions.md` ends up as a list of decisions, not a
record of the discussion. If an answer changes an
interface or the area split, re-run the investigator of each affected area
(and Phase 4) on the changed part only. New open items form a second, short
batch in the same format. Commit and push after each round.

**The design is done when:** no item is open, every trial is run or listed as
an accepted risk, Phase 4 finds nothing, and every in-scope spec section is
covered. Then go straight on to Phase 6. Do not ask the user to approve the
design: they settled it item by item in the decision rounds, and they do not
re-read it as a whole. Stop before Phase 6 only for an open question you
cannot settle from the evidence, asked as one more decision item.

## Phase 6 — Break down into kata

Build one ordered list of work from the areas' Work units: merge units that
touch the same files, order by interfaces (producers before consumers) and by
any required order of migrations or deploy steps, and keep each unit to one
focused session.

**Checkpoints** are points where the whole branch is verified for real, the
way the repo specifics say a whole change is verified, instead of verifying
every unit. Place one:

- **first, after the units that put the riskiest unproven assumptions to
  work in real code**: the known risks left in `trials.md` and the interfaces
  between areas that have not yet run together. Order those units first and
  keep them as small as possible; the rest of the work extends what they
  built. What this is depends on the work: one record taken through every
  stage of a pipeline, one user action from the UI to the database, one real
  call to an external API, one caller moved to a new interface. In
  `index.md`, name the risks this checkpoint covers and why these units cover
  them. If nothing unproven is left, there is no such checkpoint; say so;
- after each group of units that can be verified together;
- at the end, before the PR.

Each checkpoint names what it runs, what to compare (expected results, old
versus new output), and any use of paid or external services with the budget
the user approved in `decisions.md`.

Create in the repo's kata project, writing the body of each issue to a file in
a temporary directory outside the repo (`mktemp -d`) first:

1. **The epic** (`--label epic`, an idempotency key derived from `<KEY>`).
   Body: the ticket key; the kata project; the spec path and commit; the
   design folder; branch, worktree path and base branch; how a PR is opened
   in this repo; the limits for this work, verbatim; the
   fast-check commands for what the work touches; the list of checkpoints; the model per subtask; how a fresh
   session works through it (show the epic, take the next ready child, claim
   it, implement it, commit, push, close it); and this definition of done for
   every subtask, verbatim:

   > Every acceptance criterion is met and shown by evidence. The tests the
   > subtask names pass. The change is committed with the pre-commit hooks
   > passing, and pushed. Only the files the subtask names are changed, or the
   > close message says why another one was. Choices made along the way are
   > recorded in a kata comment. The subtask is closed with `--commit` and
   > `--test` evidence. A subtask that cannot be finished without a decision
   > the design does not make is labelled `needs-review` with the question.
2. **One subtask per unit**, `--parent <epic>`, `--label model:opus` (or
   `model:sonnet` for purely mechanical units) and `--blocked-by` the units it
   needs. Body: what to do, the design section it implements (path and
   heading), the files, acceptance criteria, the fast-check commands for those
   files. Write each acceptance criterion as something evidence can prove: a
   named test passing, a command and its expected output, a count. Not "works
   correctly" or "handles edge cases". No whole-change verification in a subtask body: that belongs to
   checkpoints.
3. **One issue per step only the user can do** (changing a setting in
   a hosted service, running a command that needs their credentials, anything
   the limits keep for the user that the work needs), `--parent <epic> --label human`, with
   `--blocked-by` what must come first and blocking what needs it. Body:
   exactly what to do (commands, where to run them) and how they can tell it
   worked. They report the result to the build session, which records it;
   never ask them to edit kata. Build sessions never do these steps.
4. **One issue per checkpoint**, `--parent <epic> --label checkpoint`,
   `--blocked-by` every subtask it covers. Body: what it runs, comparisons,
   budget for paid services, and what a pass means.

Commit and push any remaining design changes. Comment on the ticket (see
"Keeping the ticket current"): the design is complete, where it lives (design
folder, branch), the main decisions the user made, and the planned order of
work and checkpoints in plain words. Release the worktree
(`ExitWorktree(action="keep")`) so the build session can adopt it.

## Changing the design during the build

When the user asks for a change to work whose design and kata epic already
exist (usually because the build coordinator found that the plan is wrong
and opened an issue labelled `design-change`), skip Phases 0–6 and do this
instead:

1. **Read** the design folder, the kata epic and every child, the open
   `design-change` issues, and the branch's commits since the design. Know
   what is already built before discussing anything.
2. **Adopt the worktree** from the epic body with `EnterWorktree(path=...)`,
   unless your working directory already is that worktree (the build
   coordinator starts this session there; `EnterWorktree` then refuses, and
   at the end there is nothing to release). The build may be running in it: change only the design folder, and commit
   only that folder (`git commit -m "<message>" -- <design folder>`, in the repo's
   message format), so a worker's unfinished changes stay out of your
   commit. Push.
3. **Settle the change with the user.** Say what is decided today, what was
   found, and what is already built on it. Where the new requirement depends
   on code or data facts, send an investigator (Phase 2 rules) on the
   affected part only before they decide. The decision is theirs; put open
   points to them as in Phase 5.
4. **Update the design**: the affected area files, `index.md` if the scope
   changes, and in `decisions.md` a new item marked "Changed: <what and why>
   (<date>)"; where it replaces an earlier decision, mark that one "Replaced
   by D<n>". If interfaces between areas change, run the Phase 4 check on the
   changed parts.
5. **Update kata** (bodies through `kata edit <ref> --body`):
   - open subtasks the change affects: rewrite their bodies and acceptance
     criteria;
   - closed subtasks whose work no longer fits: one new rework subtask each
     (or one per shared cause), with what to change and why;
   - new work: new subtasks, as in Phase 6;
   - checkpoints: every new or rewritten subtask is covered by an open
     checkpoint (`--blocked-by`); if its body no longer says what to verify,
     rewrite it.
   Then close the `design-change` issue with what changed, the decision
   item, and `--commit` of the design commit. Comment on the ticket what
   changed in the plan and why, in plain words.
6. **Release the worktree** (`ExitWorktree(action="keep")`) if you entered it. Report what
   changed in the design and in kata, in plain words, and tell the user that
   if the build session is waiting with nothing to do, a one-line message
   to it restarts it.

## Keeping the ticket current

If the work has no ticket, skip every ticket step in this skill. Otherwise
write to the ticket through the tracker tooling the repo uses (its
`CLAUDE.md` says which). Comments are for people who do not read kata or the
design: plain words, no kata refs or area codes alone, a few lines each. Name
data sources by role, never by connection name or host, and include no
personal or customer identifiers.
Comment at the points this skill names, not on every step. Never create new
tickets here; work that needs its own ticket goes to the user.

## Report

End with: the epic ref; subtasks and checkpoints in order (ref, title, model);
the branch, worktree path and design folder; the number of decisions the user
made and the choices made without them; known risks from `trials.md`; anything
not verified. Then stop. Do not start building.

## Never (give this to every subagent verbatim)

Before Phase 1 is confirmed, use the starting list from "Limits for this work"
(Phase 1) as is. After that:

> - The limits for this work, from `index.md`: <paste them>. Anything listed
>   as needing approval is not done: report it and stop that step.
> - Never read any env file or other secrets file, and never print a secret.

## Shell rules (give these to every subagent verbatim)

> - Never include `#` characters after a newline in shell commands — this
>   triggers a security approval prompt that blocks autonomous execution.
> - Read files with the `Read` tool. Search with `Grep` / `Glob` if you have
>   them, otherwise `grep` / `rg` through Bash. Never slice files with
>   `sed`/`head`/`tail`/`awk`.
> - Never use `python3 -c` or `bash -c` to parse/inspect files.
> - Never combine `cd` with `git` using `&&`. If the repo is the cwd, run
>   `git` directly; only for a different repo use `git -C <path>`.
> - No output redirection (`>`, `2>`).
