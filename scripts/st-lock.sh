#!/usr/bin/env bash
set -u
usage() { echo "usage: st-lock.sh [--name <name>] [--timeout <seconds>] -- <command> [args...]" >&2; exit 2; }
name=test timeout=600 sep=0
while [ $# -gt 0 ] && [ "$sep" = 0 ]; do
  case $1 in
    --name) [ $# -ge 2 ] || usage; name=$2; shift 2 ;;
    --timeout) [ $# -ge 2 ] || usage; timeout=$2; shift 2 ;;
    --) sep=1; shift ;;
    *) usage ;;
  esac
done
[ "$sep" = 1 ] && [ $# -gt 0 ] || usage
[[ $timeout =~ ^[0-9]+$ ]] || usage
[[ $name =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,40}$ ]] || usage
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || { echo "lock: not in a git repo" >&2; exit 2; }
lock="$common/stratum-$name.lock"
waited=0 told=0 pid= since=
if command -v flock >/dev/null 2>&1 && [ ! -d "$lock" ]; then
  while :; do
    [ ! -e "$lock" ] || { [ -f "$lock" ] && [ ! -L "$lock" ]; } || { echo "lock: $lock is not a regular file; ran nothing" >&2; exit 2; }
    exec 9>>"$lock" || exit 2
    flock -n -E 75 9; rc=$?
    if [ $rc = 75 ]; then
      read -r pid since 2>/dev/null < "$lock"
      [ "$told" = 1 ] || [ -z "$pid" ] || { echo "lock: waiting for $name (pid $pid)" >&2; told=1; }
      flock -E 75 -w "$timeout" 9; rc=$?
      [ $rc = 75 ] && { read -r pid since 2>/dev/null < "$lock"; echo "lock: waited $timeout s for $name; held by pid $pid since $since; ran nothing" >&2; exit 75; }
    fi
    [ $rc = 0 ] || { echo "lock: flock failed on $lock (exit $rc); ran nothing" >&2; exit 2; }
    [ "$lock" -ef /dev/fd/9 ] && break
  done
  trap 'rm -f "$lock"' EXIT
  trap 'exit 1' HUP INT TERM
  echo "$$ $(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$lock" || { echo "lock: could not write $lock; ran nothing" >&2; exit 1; }
  "$@"
  exit
fi
free() { rm -rf "$lock"/* 2>/dev/null; rmdir "$lock" 2>/dev/null; }
until mkdir "$lock" 2>/dev/null; do
  pid=$(cat "$lock/pid" 2>/dev/null)
  if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
    # ponytail: without flock, two waiters that see a dead owner or an old empty folder in the same second can both remove the folder and both run, install flock if that bites
    free && continue
  fi
  if [ -z "$pid" ] && [ -n "$(find "$lock" -prune -type d -mmin +1 2>/dev/null)" ]; then
    free && continue
  fi
  [ "$told" = 1 ] || [ -z "$pid" ] || { echo "lock: waiting for $name (pid $pid)" >&2; told=1; }
  if [ "$waited" -ge "$timeout" ]; then
    echo "lock: waited $waited s for $name; held by pid $pid since $(cat "$lock/since" 2>/dev/null); ran nothing" >&2
    exit 75
  fi
  sleep 1
  waited=$((waited + 1))
done
trap free EXIT
trap 'exit 1' HUP INT TERM
echo $$ > "$lock/pid" || { echo "lock: could not write $lock/pid; ran nothing" >&2; exit 1; }
date -u +%Y-%m-%dT%H:%M:%SZ > "$lock/since"
"$@"
