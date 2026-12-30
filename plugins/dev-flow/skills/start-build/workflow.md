# start-build — launch the build coordinator

Your only job is to launch the coordinator. You do not build, plan or check
anything else yourself.

Requires the `kata` CLI with the repo bound to a kata project (`kata init`),
and the `code-review` plugin for the checkpoints. If either is missing, stop
and tell the user.

1. **Find the kata epic.** The argument is a kata ref or a ticket key. For a
   key, search for the epic (`kata search "<KEY>" --label epic --agent`, with
   `--project` if the repo's kata use needs it). Read it
   (`kata show <ref> --agent`). It must come from `/dev-flow:implementation-design`:
   its body names a design folder, a worktree, the limits for this work, a
   definition of done, and it has children labelled `checkpoint`. If it does
   not, stop and say what is missing.
2. **Check for a running coordinator.** Run `ListAgents`. If `build-<KEY>` is
   listed, stop: it is already running. Two coordinators would run the same
   subtasks twice.
3. **Launch** from the repo's main checkout, never from inside a worktree (the
   session starts in the directory it is launched from):
   ```bash
   claude --bg --agent dev-flow:build-coordinator --permission-mode auto --autocompact 400k --name "build-<KEY>" "Build kata epic <ref> in kata project <project>."
   ```
   `--autocompact 400k` compacts the coordinator's context at 400k tokens,
   where a larger context starts to hurt more than it helps.
   A relaunch after a stopped coordinator uses the same command: it rebuilds
   its state from kata.
4. **Report** to the user in a few lines: `build-<KEY>` is running; they can
   attach from `claude agents`; it sends a push notification only when it
   needs them (a batch of questions, an approval, an environment problem it
   cannot fix, the PR being ready); it prints one progress line per finished
   subtask, and typing `status` in its session gives a short summary.
   Everything else is on the kata epic. Then stop.
