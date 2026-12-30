---
name: implementation-design
description: Turn an approved product spec into an implementation design checked against the code and the real data, settle every open decision with the user in one batch, then break it into one kata epic with ordered subtasks and checkpoints, built on one feature branch for one ticket. Also changes that design and its kata epic when the build finds the plan is wrong. Sits between the product spec (brainstorming, reviews) and the build. The one planning step for all work, from a standalone ticket (short path) to a large build. Works in any repo bound to a kata project; the repo's own CLAUDE.md supplies its specifics. Runs in its own background session design-<KEY>, launched from wherever it is invoked (a brainstorm session included). Invoked as /dev-flow:implementation-design <spec path | ticket key> [instructions in plain words].
user-invocable: true
argument-hint: "<spec path | ticket key> [instructions]"
---

# Implementation design

Read `${CLAUDE_SKILL_DIR}/workflow.md` in full, then follow it. It starts by
deciding, from the input below, whether this session launches the design
session or is the design session.

Input from user: `$ARGUMENTS`
