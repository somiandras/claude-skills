#!/usr/bin/env bash
# Prints one line each time the Docker Desktop workload or health state changes.
# Usage: monitor.sh [--once]
#   --once  print the current state once and exit (a quick check)
#
# Workload: compose up/build/run commands (by worktree folder), image builds,
# testcontainers containers and sessions. Health (every 60 s): CPU pressure
# inside the Docker VM, and the rate of container-stats API calls that Docker
# Desktop's own proxy logged in the previous full minute, and free space on the
# Docker disk (LOW-DISK below 15 GB). Every 10 minutes: how many stale items
# cleanup.sh would remove (CLEANUP-DUE from 10).
# PROBE-FAILED: CPU pressure or free space could not be read, so LOW-DISK and
# HIGH-CPU-PRESSURE cannot be raised. CLEANUP-ERROR: cleanup.sh failed, so
# CLEANUP-DUE cannot be raised. The errors themselves go to stderr.
#
# Environment: the variables cleanup.sh documents, and
#   DOCKER_GUARD_PROBE_IMAGE  image of the health probe, default postgres:18.
#                             Needs sh, sleep, head and df; diagnostics.md also
#                             uses top and free (procps). Docker pulls the
#                             image if it is not present.
#
# The health probe is one long-lived container read with `docker exec`.
# A container per sample would itself load Docker Desktop: every container
# removal triggers an fstrim of the Docker disk.
# Patterns use the [x] bracket form so pgrep never matches this script.

set -u
LOG="$HOME/Library/Containers/com.docker.docker/Data/log/vm/init.log"
PROBE=docker-guard-probe
PROBE_IMAGE=${DOCKER_GUARD_PROBE_IMAGE:-postgres:18}

ensure_probe() {
  if [ -z "$(docker ps -q --filter "name=^${PROBE}\$")" ]; then
    out=$(docker rm -f "$PROBE" 2>&1)
    out=$(docker run -d --name "$PROBE" --privileged --pid=host --entrypoint sleep "$PROBE_IMAGE" infinity)
  fi
}

cwd_names() {
  pgrep -f "$1" | xargs -I{} lsof -a -p {} -d cwd -Fn | grep '^n' | sed 's|.*/||' | sort -u | tr '\n' ' ' | sed 's/ $//'
}

prev=""
n=0
cpu=unknown
stats=unknown
disk=unknown
stale=unknown
while true; do
  compose=$(cwd_names 'docker compos[e].*( up| build| run)')
  # Every build runs one docker-buildx process; the docker or docker compose
  # command that started it stays alive too and must not be counted.
  builds=$(pgrep -f 'docker-buildx (buildx )?(buil[d]|bak[e])' | wc -l | tr -d ' ')
  tc=$(docker ps -q --filter label=org.testcontainers.lang | wc -l | tr -d ' ')
  tcs=$(docker ps --filter label=org.testcontainers.lang --format '{{.Label "org.testcontainers.session-id"}}' | sort -u | grep -c .)

  flags=""
  [ "$builds" -gt 1 ] && flags="$flags PARALLEL-BUILDS"
  [ "$tc" -gt 4 ] && flags="$flags TOO-MANY-TESTCONTAINERS"

  if [ $((n % 3)) -eq 0 ]; then
    ensure_probe
    p=$(docker exec "$PROBE" head -1 /proc/pressure/cpu | grep -o 'avg60=[0-9]*' | cut -d= -f2)
    cpu=${p:-unknown}
    d=$(docker exec "$PROBE" df -m / | awk 'NR == 2 { print int($4 / 1024) }')
    disk=${d:-unknown}
    m=$(date -u -v-1M +%Y-%m-%dT%H:%M)
    # Right after a rotation, part of that minute is in the previous file.
    stats=$(grep -hs "^\[$m" "$LOG.0" "$LOG" | grep -c '/stats')
  fi
  if [ $((n % 30)) -eq 0 ] || { [ "$stale" = unknown ] && [ $((n % 3)) -eq 0 ]; }; then
    c=$("$(dirname "$0")/cleanup.sh" --count)
    stale=${c:-unknown}
  fi
  { [ "$cpu" = unknown ] || [ "$disk" = unknown ]; } && flags="$flags PROBE-FAILED"
  [ "$stale" = unknown ] && flags="$flags CLEANUP-ERROR"
  [ "$disk" != unknown ] && [ "$disk" -lt 15 ] && flags="$flags LOW-DISK"
  [ "$stale" != unknown ] && [ "$stale" -ge 10 ] && flags="$flags CLEANUP-DUE"
  [ "$cpu" != unknown ] && [ "$cpu" -ge 50 ] && flags="$flags HIGH-CPU-PRESSURE"
  [ "$stats" != unknown ] && [ "$stats" -ge 200 ] && flags="$flags STATS-POLLING"
  n=$((n + 1))

  # Health numbers move every sample; report them only when a flag changes.
  state="compose=[$compose] builds=$builds testcontainers=$tc/${tcs}sessions flags=[${flags# }]"
  if [ "$state" != "$prev" ]; then
    printf '%s %s vm-cpu-pressure-60s=%s%% stats-calls-last-min=%s disk-free=%sGB stale-items=%s\n' "$(date +%H:%M:%S)" "$state" "$cpu" "$stats" "$disk" "$stale"
    prev=$state
  fi
  [ "${1:-}" = "--once" ] && exit 0
  sleep 20
done
