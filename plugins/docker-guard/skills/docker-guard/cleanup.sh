#!/usr/bin/env bash
# Frees Docker disk space held by things nothing can use any more.
# Usage: cleanup.sh [--apply | --count]
#   (none)   list what would be removed, remove nothing
#   --apply  remove it
#   --count  print only the number of stale items (for monitor.sh)
#
# Removed:
#   - containers, volumes and images of a ticket's Compose project (proj-123*)
#     when no worktree folder or checked-out branch in any workspace repo
#     carries that ticket key; only with the workspace and prefixes set
#   - unnamed volumes no container uses
#   - untagged images older than a day, build cache unused for a week
# Never removed: anything of a main checkout or a live worktree, and any other
# named volume. Projects it cannot match are listed as "unknown".
#
# Matching is by ticket key, not by folder name: a Compose project may be
# named after the branch, so the two can differ.
#
# Environment:
#   DOCKER_GUARD_WORKSPACE        folder that holds the git repos
#   DOCKER_GUARD_TICKET_PREFIXES  comma-separated, e.g. proj,ops
#   DOCKER_GUARD_REQUIRED_REPOS   optional, comma-separated repo folders that
#                                 must be in the workspace

set -uo pipefail
mode=${1:-list}
case "$mode" in list | --apply | --count) ;; *) echo "usage: cleanup.sh [--apply | --count]" 1>&2; exit 2 ;; esac
fail() { echo "cleanup.sh: $*, nothing removed" 1>&2; exit 1; }
lower() { tr '[:upper:]' '[:lower:]'; }

ROOT=${DOCKER_GUARD_WORKSPACE:-}
prefixes=$(printf '%s' "${DOCKER_GUARD_TICKET_PREFIXES:-}" | tr -d ' ' | lower)
required=$(printf '%s' "${DOCKER_GUARD_REQUIRED_REPOS:-}" | tr -d ' ' | lower)
# KEY stays empty without settings; then nothing counts as stale by ticket.
KEY=""
repos=()
if [ -n "$ROOT" ] && [ -n "$prefixes" ]; then
  printf '%s' "$prefixes" | grep -qE '^[a-z][a-z0-9_]*(,[a-z][a-z0-9_]*)*$' || fail "bad ticket prefixes '$prefixes'"
  [ -d "$ROOT" ] || fail "workspace $ROOT not found"
  KEY="(${prefixes//,/|})-[0-9]+"
  repos=("$ROOT"/*/)
elif [ -n "$ROOT$prefixes$required" ]; then
  fail "set both the workspace and the ticket prefixes, or no setting at all"
fi

# An incomplete list of live worktrees would make live data look stale, so any
# failure here stops the script.
live=""
names=""
for repo in ${repos[@]+"${repos[@]}"}; do
  [ -e "$repo/.git" ] || continue
  out=$(git -C "$repo" worktree list --porcelain) || fail "cannot list the worktrees of $repo"
  while read -r field value; do
    case "$field" in
      worktree)
        present=""
        [ -d "$value" ] || continue
        present=1
        tree=$value
        names="$names $(basename "$value" | lower)"
        live="$live $(basename "$value" | lower | grep -oE "$KEY" | tr '\n' ' ')"
        ;;
      branch) [ -z "$present" ] || live="$live $(printf '%s' "$value" | lower | grep -oE "$KEY" | tr '\n' ' ')" ;;
      detached)
        # A rebase or bisect detaches HEAD; git keeps the branch name in a file.
        [ -n "$present" ] || continue
        gitdir=$(git -C "$tree" rev-parse --absolute-git-dir) || fail "cannot read the worktree $tree"
        for f in rebase-merge/head-name rebase-apply/head-name BISECT_START; do
          [ -f "$gitdir/$f" ] || continue
          head=$(cat "$gitdir/$f") || fail "cannot read $gitdir/$f"
          live="$live $(printf '%s' "$head" | lower | grep -oE "$KEY" | tr '\n' ' ')"
        done
        ;;
    esac
  done <<< "$out"
done
[ -z "$KEY" ] || [ -n "$names" ] || fail "no git repo found in $ROOT"
for repo in ${required//,/ }; do
  case "$names " in *" $repo "*) ;; *) fail "repo $repo not found in $ROOT" ;; esac
done

containers=$(docker ps -a --format '{{.Names}}|{{.Label "com.docker.compose.project"}}|{{.Label "com.docker.compose.project.working_dir"}}') || fail "docker ps failed"
volumes=$(docker volume ls --filter label=com.docker.compose.project --format '{{.Name}}|{{.Label "com.docker.compose.project"}}') || fail "docker volume ls failed"
images=$(docker images --format '{{.Repository}}:{{.Tag}}') || fail "docker images failed"
unused=$(docker volume ls -q --filter dangling=true) || fail "docker volume ls failed"

# A stack whose folder still exists is live even if git does not know the folder.
while IFS='|' read -r _ proj dir; do
  if [ -n "$KEY" ] && [ -n "$dir" ] && [ -d "$dir" ]; then live="$live $(printf '%s' "$proj" | grep -oE "^$KEY") "; fi
done <<< "$containers"

# stale <project or image name>: it starts with a ticket key that is not live.
stale() {
  local key
  [ -n "$KEY" ] || return 1
  key=$(printf '%s' "$1" | grep -oE "^$KEY") || return 1
  case " $(printf '%s' "$live" | tr '\n' ' ') " in *" $key "*) return 1 ;; esac
}

old_containers=()
old_volumes=()
old_images=()
unknown=()
while IFS='|' read -r name proj _; do
  if stale "$proj"; then old_containers+=("$name"); fi
done <<< "$containers"
while IFS='|' read -r name proj; do
  [ -n "$name" ] || continue
  if stale "$proj"; then
    old_volumes+=("$name")
  elif [ -z "$KEY" ] || ! printf '%s' "$proj" | grep -qE "^$KEY"; then
    case "$names " in *" $proj "*) ;; *) unknown+=("$name") ;; esac
  fi
done <<< "$volumes"
while read -r ref; do
  case "$ref" in */* | *'<none>'*) continue ;; esac
  if stale "$ref"; then old_images+=("$ref"); fi
done <<< "$images"
unnamed=$(printf '%s\n' "$unused" | grep -cE '^[0-9a-f]{64}$')

if [ "$mode" = --count ]; then
  echo $((${#old_containers[@]} + ${#old_volumes[@]} + ${#old_images[@]} + unnamed))
  exit 0
fi

show() { printf '%s: %s\n' "$1" "$2"; shift 2; [ $# -eq 0 ] || printf '  %s\n' "$@"; }
show "containers of removed worktrees" "${#old_containers[@]}" ${old_containers[@]+"${old_containers[@]}"}
show "volumes of removed worktrees" "${#old_volumes[@]}" ${old_volumes[@]+"${old_volumes[@]}"}
show "images of removed worktrees" "${#old_images[@]}" ${old_images[@]+"${old_images[@]}"}
show "unnamed unused volumes" "$unnamed"
show "unknown volumes, kept" "${#unknown[@]}" ${unknown[@]+"${unknown[@]}"}
if [ "$mode" != --apply ]; then
  echo "nothing removed; --apply removes these except the unknown volumes, plus untagged images older than a day and build cache unused for a week"
  exit 0
fi

rc=0
run() { "$@" | tail -n 1; [ "${PIPESTATUS[0]}" -eq 0 ] || { rc=1; echo "FAILED: $1 $2 $3" 1>&2; }; }
[ ${#old_containers[@]} -eq 0 ] || run docker rm -f "${old_containers[@]}"
[ ${#old_volumes[@]} -eq 0 ] || run docker volume rm "${old_volumes[@]}"
# No -f: Docker then refuses an image a container still uses.
[ ${#old_images[@]} -eq 0 ] || run docker image rm "${old_images[@]}"
# Without --all this removes unnamed volumes only.
run docker volume prune -f
run docker image prune -f --filter until=24h
run docker buildx prune -f --filter until=168h
docker system df
exit $rc
