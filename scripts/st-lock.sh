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
id="$$.$RANDOM$RANDOM.$(date +%s)"
t="$common/stratum-$name.new.$id"
alive() { local p; p=$(cat "$1/pid" 2>/dev/null) && [ -n "$p" ] && kill -0 "$p" 2>/dev/null; }
mine() { [ "$(cat "$1/id" 2>/dev/null)" = "$id" ]; }
old() { local m; m=$(stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null) && [ $(($(date +%s) - m)) -ge 10 ]; }
take() {
  [ -e "$1" ] && return 1
  rm -rf "$t"
  mkdir "$t" && echo $$ > "$t/pid" && echo "$id" > "$t/id" && date -u +%Y-%m-%dT%H:%M:%SZ > "$t/since" || { rm -rf "$t"; return 2; }
  mv "$t" "$1" 2>/dev/null
  mine "$1" && return 0
  rm -rf "$t" "$1/${t##*/}"
  return 1
}
reap() {
  local g="$lock/reap"
  while [ -d "$g" ] && ! mine "$g"; do alive "$g" && return 1; g="$g/reap"; done
  [ -d "$g" ] || take "$g" || return 1
  alive "$lock" && return 1
  rm -rf "$lock"
}
waited=0 told=0
while :; do
  take "$lock"
  case $? in
    0) break ;;
    2) echo "lock: could not write $lock/pid; ran nothing" >&2; exit 1 ;;
  esac
  pid=$(cat "$lock/pid" 2>/dev/null)
  [ -d "$lock" ] && ! alive "$lock" && { [ -n "$pid" ] || old "$lock"; } && reap && continue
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
"$@"
