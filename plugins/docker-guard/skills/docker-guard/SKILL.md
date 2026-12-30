---
name: docker-guard
description: Launch the Docker guard, a background session that coordinates the Docker Desktop work of parallel Claude sessions so they don't clog the machine, and keeps the Docker disk free. Invoked as /docker-guard:docker-guard [notes for the guard].
disable-model-invocation: true
user-invocable: true
argument-hint: "[notes for the guard]"
---

# Docker guard

Read `${CLAUDE_SKILL_DIR}/workflow.md` in full, then follow it.

Input from user: `$ARGUMENTS`
