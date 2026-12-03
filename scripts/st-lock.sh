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
stale() {
  pid=$(cat "$lock/pid" 2>/dev/null)
  if [ -n "$pid" ]; then ! kill -0 "$pid" 2>/dev/null
  else [ -n "$(find "$lock" -prune -mmin +1 2>/dev/null)" ]; fi
}
reap() {
  local g="$lock.reap" freed=1
  until mkdir "$g" 2>/dev/null; do
    [ -n "$(find "$g" -prune -mmin +1 2>/dev/null)" ] || return 1
    g="$g/reap"
  done
  stale && rm -rf "$lock" && freed=0
  rm -rf "$lock.reap"
  return $freed
}
waited=0 told=0
until mkdir "$lock" 2>/dev/null; do
  stale && reap && continue
  [ "$told" = 1 ] || [ -z "$pid" ] || { echo "lock: waiting for $name (pid $pid)" >&2; told=1; }
  if [ "$waited" -ge "$timeout" ]; then
    echo "lock: waited $waited s for $name; held by pid $pid since $(cat "$lock/since" 2>/dev/null); ran nothing" >&2
    exit 75
  fi
  sleep 1
  waited=$((waited + 1))
done
trap 'rm -rf "$lock"' EXIT
trap 'exit 1' HUP INT TERM
echo $$ > "$lock/pid" || { echo "lock: could not write $lock/pid; ran nothing" >&2; exit 1; }
date -u +%Y-%m-%dT%H:%M:%SZ > "$lock/since"
"$@"
