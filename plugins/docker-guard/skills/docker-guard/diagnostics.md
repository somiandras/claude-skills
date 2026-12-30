# Docker guard diagnostics

Read this when the monitor raises a flag, or a session reports a hang,
timeouts, or a build step that does not move. Work down the sections in
order: find the owners, measure the VM, then find what is using it. Each
answer is a measurement, never a guess; say "not verified" for anything you
could not measure.

## 1. Who owns what

- **Compose and build commands**: the process's working directory names
  the worktree, and the worktree names the session (`PROJ-123` → sessions
  named `*-PROJ-123`).
  ```bash
  pgrep -fl 'docker compos[e]|buildx (buil[d]|bak[e])' | cut -c1-200
  lsof -a -p <pid> -d cwd
  ps -o pid,ppid,etime,%cpu,command -p <pid> | cut -c1-160
  ```
  Walk up the parents (`ps -o ppid= -p <pid>`) to the recipe or the
  shell that started it. A parent of `launchd` (PID 1) means the owner died:
  the process is an orphan.
- **Running containers by project**:
  `docker ps --format '{{.Names}}\t{{.Status}}\t{{.Label "com.docker.compose.project"}}'`.
  The compose project is usually the lowercased worktree name.
- **Test containers**: testcontainers labels each container with a
  session id; the `testcontainers-ryuk-<id>` container cleans that session
  up when the test process exits.
  ```bash
  docker ps -a --filter label=org.testcontainers.lang --format '{{.Names}}\t{{.CreatedAt}}\t{{.Label "org.testcontainers.session-id"}}'
  ```
  Find the test runner by its command line (`pgrep -fl 'jes[t]|pytes[t]|vites[t]'`)
  and its working directory (`lsof -d cwd`).
- **Sessions**: `ListAgents`. Match worktree names to session names, then
  ask the session; it knows its own state better than any process listing.

## 2. Measure the Docker VM

Use the monitor's probe container (`docker-guard-probe`, started by
`monitor.sh`); `docker exec` adds no container churn.

```bash
docker exec docker-guard-probe sh -c 'cat /proc/loadavg; cat /proc/pressure/cpu /proc/pressure/io /proc/pressure/memory'
docker exec docker-guard-probe sh -c 'top -b -n 2 -d 5 -w 180 -o %CPU | grep -A 10 "PID USER" | tail -n 11'
docker exec docker-guard-probe sh -c 'df -h /; free -m'
```

- Read current CPU from `top`'s second iteration. `ps` %CPU is an average
  over the process's lifetime and hides what is busy now.
- CPU pressure `avg60` above about 50 means work is queuing for CPU; I/O or
  memory pressure above about 20 points at disk or memory instead.
- A quick end-to-end test: time `docker run --rm <local image> true`. About
  1 s is healthy; tens of seconds means the daemon is starved.
- `docker ps` itself can take over a minute when Docker is starved. Run
  slow checks with `run_in_background` rather than letting them hit the
  Bash timeout. macOS has no `timeout` command.

## 3. Find the cause

| What `top` shows | Usual cause | Next step |
|---|---|---|
| `init` (`/init services`) at hundreds of % | Docker Desktop's API proxy flooded with API calls | Count the calls (below) |
| `dockerd` / `containerd` high | Many container creates, removes, execs | Count the calls; check testcontainers |
| A build tool (`uv`, `pip`, `npm`) busy for a long time | A real build step | Ask the owner; one build at a time |
| Low CPU everywhere, but a build is stuck on downloads | Starved daemon or the network | Test the network from a container: `getent hosts pypi.org` and a TCP connect |

**Count the API calls Docker Desktop's proxy is handling.** The log is in
UTC and rotates every few minutes when busy; `init.log.0` is the previous
full file.

```bash
L=~/Library/Containers/com.docker.docker/Data/log/vm/init.log.0
grep 'apiproxy' $L | grep -oE '(GET|POST|HEAD|DELETE|PUT) /[^ ?"]*' | sed -E 's/[0-9a-f]{12,}/ID/g' | sort | uniq -c | sort -rn | head -12
```

- **`/containers/ID/stats` by the thousand**: something polls live stats for
  every container. Usually the Docker Desktop dashboard window (its
  Containers view polls about once a second per container), or VS Code's
  Docker/Containers panel. Also look for orphaned
  `docker stats --all --no-trunc --no-stream` processes from Docker Desktop
  (`pgrep -fl 'docker stat[s]'`); they ignore SIGTERM. The fix is the user
  closing the window or panel (or `kill -9` on the orphans, their call).
  Measured in one stall: about 15 stats calls a second put
  `init` at 450-580% CPU on an 8-CPU VM. Closing the window dropped it to 2%.
- **`/exec` create/start/json at several per second**: testcontainers
  wait strategies polling inside test containers. Lower the run's worker
  count.
- **`init.trim` lines** (`grep 'init.trim' $L`): Docker Desktop runs
  `fstrim` on its disk after every container or volume removal. Frequent
  test-container churn means trims back to back.

## 4. Gotchas in your own commands

- `pgrep -f 'jest-integration'` also matches your own monitor shell, whose
  command line contains the pattern. Write patterns as `jes[t]-integration`.
- A user's Bash hook may reject `>`, `2>` and even the text `>>` inside a grep
  pattern. Capture output in a variable or use `grep -c` instead.
- `kill -9` on another session's process may be denied by the permission
  check; then the owner or the user does it.
