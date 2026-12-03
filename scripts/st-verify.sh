#!/usr/bin/env bash
[ $# -ge 2 ] || { echo "usage: st-verify.sh '<test command>' <file>..."; exit 2; }
cmd=$1; shift
out=$(bash -c "$cmd" 2>&1); rc=$?
if [ $rc -ne 0 ]; then
  printf '%s\n' "$out" | tail -n 20
  echo "FAIL test exited $rc: $cmd"
  exit 1
fi
export GIT_LITERAL_PATHSPECS=1
base=$(git rev-parse -q --verify HEAD || git hash-object -t tree /dev/null)
bad=0; files=()
for f in "$@"; do
  if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1 || [ -e "$f" ]; then
    case $f in *.md) ;; *) files+=("$f") ;; esac
  else
    git diff --quiet "$base" -- "$f" >/dev/null 2>&1
    [ $? -eq 1 ] || { echo "FAIL unknown path: $f"; bad=1; }
  fi
done
[ $bad -eq 0 ] || exit 1
hits=$(for f in "${files[@]}"; do
  if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then git diff -U0 "$base" -- "$f"; elif [ -e "$f" ]; then git diff --no-index -U0 /dev/null "$f"; fi
done | awk '/^\+\+\+ /{f=substr($0,7); next} (/^\+[ \t]*(\/\/|#[ \t]|\/\*|\*[ \t\/]|--[ \t]|<!--)/ || /^\+[ \t]*(#|\*|--)$/) && !/ponytail:/ {print f ": " $0}')
if [ -n "$hits" ]; then
  printf '%s\n' "$hits"
  echo "FAIL added comment lines"
  exit 1
fi
if [ "$cmd" = true ]; then
  echo "ok test skipped (command true), no added comments in ${#files[@]} files"
else
  echo "ok test green, no added comments in ${#files[@]} files: $cmd"
fi
