#!/usr/bin/env bash
set -u
usage() { echo "usage: st-lock.sh [--name <name>] [--timeout <seconds>] -- <command> [args...]" >&2; exit 2; }
name=test timeout=540 sep=0 # ponytail: callers run a timed-out lock again at most 2 more times and the worker brief sets no deadline, so a worker can wait up to 27 min (3 x 540 s) past its deadline while st-worker.sh wait --deadline still ends with budget at the deadline, add a deadline to the retry if that bites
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
flk="$common/stratum-$name.flock"
dir="$common/stratum-$name.lock"
for p in "$flk" "$dir"; do [ ! -L "$p" ] || { echo "lock: $p is a symlink; ran nothing" >&2; exit 2; }; done
[ ! -e "$flk" ] || [ -f "$flk" ] || { echo "lock: $flk is not a regular file; ran nothing" >&2; exit 2; }
waited=0 told=0 pid= since=
if command -v flock >/dev/null 2>&1; then
  exec 9<>"$flk" || { echo "lock: cannot open $flk; ran nothing" >&2; exit 2; }
  holder() { [ -f "$flk" ] && read -r pid since 2>/dev/null < "$flk"; }
  flock -n 9 || {
    holder
    [ -z "$pid" ] || echo "lock: waiting for $name (pid $pid)" >&2
    flock -E 75 -w "$timeout" 9; rc=$?
    [ $rc = 75 ] && { holder; echo "lock: waited $timeout s for $name; held by pid $pid since $since; ran nothing" >&2; exit 75; }
    [ $rc = 0 ] || { echo "lock: flock failed on $flk (exit $rc); ran nothing" >&2; exit 2; }
  }
  echo "$$ $(date -u +%Y-%m-%dT%H:%M:%SZ)" >&9 || { echo "lock: could not write $flk; ran nothing" >&2; exit 1; }
  "$@"
  exit
fi
free() { rm -f "$dir/pid" "$dir/since"; rmdir "$dir"; } 2>/dev/null
until mkdir "$dir" 2>/dev/null; do
  pid=$(cat "$dir/pid" 2>/dev/null)
  if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
    # ponytail: without flock, two waiters that see a dead owner or an old empty folder in the same second can both remove the folder and both run, an owner paused more than 1 minute between mkdir and its pid write can lose the lock, callers with flock and callers without it on one machine do not exclude each other, and neither do callers on the released folder lock and callers on the flock file, so finish running locked tests before updating Stratum; install flock everywhere if that bites
    free && continue
  fi
  if [ -z "$pid" ] && [ -n "$(find "$dir" -prune -type d -mmin +1 2>/dev/null)" ]; then
    free && continue
  fi
  [ "$told" = 1 ] || [ -z "$pid" ] || { echo "lock: waiting for $name (pid $pid)" >&2; told=1; }
  if [ "$waited" -ge "$timeout" ]; then
    echo "lock: waited $waited s for $name; held by pid $pid since $(cat "$dir/since" 2>/dev/null); ran nothing" >&2
    exit 75
  fi
  sleep 1
  waited=$((waited + 1))
done
trap free EXIT
trap 'exit 1' HUP INT TERM
echo $$ > "$dir/pid" || { echo "lock: could not write $dir/pid; ran nothing" >&2; exit 1; }
date -u +%Y-%m-%dT%H:%M:%SZ > "$dir/since"
"$@"
