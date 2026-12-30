# docker-guard — launch the Docker guard

Your only job is to launch the guard session. You do not coordinate or
diagnose Docker yourself.

Requires macOS with Docker Desktop running.

1. **Check for a running guard.** Run `ListAgents`. If a session named
   `docker-guard` is listed, stop and say so: two guards would give
   conflicting goes.
2. **Launch** from the current directory:
   ```bash
   claude --bg --agent docker-guard:docker-guard --permission-mode auto --name docker-guard 'Guard Docker Desktop for the sessions running on this machine. <notes from the user, if any>'
   ```
   Keep the single quotes, so the shell runs nothing inside the notes, and
   write each single quote in the notes as `'\''`.
3. **Report** to the user in a few lines: `docker-guard` is running; they can
   attach from `claude agents`; it sends a push notification only when they
   must act (restart Docker Desktop, close a window, kill an orphan); it
   removes unused Docker leftovers without asking, including those of deleted
   worktrees when the plugin's workspace folder and ticket prefixes are set;
   its queue and actions are in its session output. Sessions reach it by
   messaging `docker-guard` before an image build, a stack-up or a test run.
   Then stop.
