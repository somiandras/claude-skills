---
name: start-build
description: Start the build of a piece of work planned by /dev-flow:implementation-design. Finds its kata epic, checks no build coordinator is already running for it, and launches the dev-flow:build-coordinator agent as a background session build-<KEY>. Invoked as /dev-flow:start-build <kata epic ref or ticket key>.
user-invocable: true
argument-hint: "<kata epic ref | ticket key>"
---

# Start build

Read `${CLAUDE_SKILL_DIR}/workflow.md` in full, then follow it.

Input from user: `$ARGUMENTS`
