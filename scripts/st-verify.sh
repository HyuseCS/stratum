#!/usr/bin/env bash
[ $# -ge 2 ] || { echo "usage: st-verify.sh '<test command>' <file>..."; exit 2; }
cmd=$1; shift
pin=
if [ -n "${ST_VERIFY_BASE+x}" ]; then
  vb=$ST_VERIFY_BASE; unset ST_VERIFY_BASE
  pin=$(GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none git rev-parse -q --verify --end-of-options "$vb^{commit}") || { echo "FAIL bad ST_VERIFY_BASE: $vb"; exit 2; }
fi
out=$(bash -c "$cmd" 2>&1); rc=$?
if [ $rc -ne 0 ]; then
  printf '%s\n' "$out" | tail -n 20
  echo "FAIL test exited $rc: $cmd"
  exit 1
fi
export GIT_LITERAL_PATHSPECS=1 GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none
base=${pin:-$(git rev-parse -q --verify HEAD || git hash-object -t tree /dev/null)}
bad=0; files=()
for f in "$@"; do
  if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1 || [ -e "$f" ]; then
    case $f in *.md) [ -d "$f" ] && files+=("$f") ;; *) files+=("$f") ;; esac
  else
    git diff --quiet "$base" -- "$f" >/dev/null 2>&1
    [ $? -eq 1 ] || { echo "FAIL unknown path: $f"; bad=1; }
  fi
done
[ $bad -eq 0 ] || exit 1
hits=$(for i in "${!files[@]}"; do
  f=${files[$i]}
  if [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ] && head -c 8000 < "$f" | od -An -v -tx1 | grep -q ' 00'; then continue
  elif git ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then git diff --no-ext-diff --no-textconv --no-color -a --src-prefix=a/ --dst-prefix=b/ -U0 "$base" -- "$f" | LC_ALL=C tr -d '\000'; s=("${PIPESTATUS[@]}"); ok=0
  elif [ -d "$f" ]; then s=(2 0); ok=1
  elif [ -e "$f" ]; then git diff --no-ext-diff --no-textconv --no-color -a --src-prefix=a/ --dst-prefix=b/ --no-index -U0 -- /dev/null "$f" | LC_ALL=C tr -d '\000'; s=("${PIPESTATUS[@]}"); ok=1; [ -e "$f" ] || s=(2 0)
  else s=(2 0); ok=1; fi
  [ "${s[1]}" = 0 ] && [ "${s[0]}" -le $ok ] || { printf '\n\001%s\n' "$i"; exit 3; }
done | awk '/^\001/ {print; next} /^\+\+\+ /{f=substr($0,7); next} (/^\+[ \t]*(\/\/|#[ \t]|\/\*|\*[ \t\/]|--[ \t]|<!--)/ || /^\+[ \t]*(#|\*|--)$/) && !/ponytail:/ {print f ": " $0}'; s=("${PIPESTATUS[@]}"); [ "${s[1]}" = 0 ] || exit 4; exit "${s[0]}")
r=$?
[ $r = 4 ] && { echo "FAIL comment scan failed"; exit 1; }
[ $r = 3 ] && { m=${hits##*$'\n'}; [[ $m = $'\001'* ]] && { echo "FAIL git diff failed: ${files[${m#?}]}"; exit 1; }; }
[ $r = 0 ] || exit 1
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
