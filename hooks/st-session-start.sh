#!/usr/bin/env bash
project="${CLAUDE_PROJECT_DIR:-$(pwd)}"
plugin="${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}"

top=$(git -C "$project" rev-parse --show-toplevel 2>/dev/null) && common=$(git -C "$project" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && main=$(dirname "$common") || main=
if [ -n "$main" ] && [ "$main" != "$top" ] && [ -d "$main/.stratum" ]; then
  for f in "$main"/.stratum/*constitution.md "$main/.stratum/lessons.md" "$main/.stratum/templates"; do
    t=$project/.stratum/${f##*/}
    [ -e "$f" ] && [ ! -e "$t" ] && [ ! -L "$t" ] && mkdir -p "$project/.stratum" && ln -s "$f" "$t"
  done
fi

limit=
command -v timeout >/dev/null && limit="timeout 5" # ponytail: no limit where timeout is missing (macOS), add one if a check hangs there
rules=$($limit python3 -I "$plugin/scripts/st-rules.py" check "$project" 2>/dev/null) || rules="Stratum git rules: the check failed. Tell the user this in your next reply."
[ -z "$rules" ] || printf '%s\n' "$rules"
push="Push only in three cases: to open the PR after the Approve of /stratum:st-pr, for fixes of that open PR, and when the user asks."
if [ -d "$project/.stratum" ]; then
  subj=
  [ -e "$project/.stratum/commit-standard" ] && subj="Write the subject as type(scope): what, like fix(019): handle empty list. "
  label=Orchestrator
  [ -f "$project/.stratum/worker" ] && label=Worker
  record="Each time the user answers a question in which you marked one option as recommended, in the chat or in a dialog, write one private record before you go on. $plugin/skills/st/record.md says how: read it before the first record, and again after a compaction. When you send your own choice as text to another main session, start it with \"Answer of an agent, not of the user:\". "
  { [ "$label" = Worker ] || [ -f "$top/.stratum/worker" ] || [ -e "$project/.stratum/approve" ] || [ -e "$top/.stratum/approve" ]; } && record=
  echo "Stratum rule: begin every reply with the label [$label]. A Stratum hook line on a prompt can name a different label for that reply; use that one instead. Write and change files with the Write or Edit tool, never with a Bash heredoc, echo or printf redirect. $push Commit with git commit -m 'subject' -m 'body': single quotes, no heredoc, no backticks and no \$(. The git guard denies other forms. ${subj}Add no Co-Authored-By line. Full standard: $plugin/agents/st-git.md step 6. ${record}Set each Agent call's description to only the task, like \"US1 review\" or \"T004 test\". The panel already shows the agent's name and the reply label shows the lane. When you relay a subagent's report, keep its [tag]. When the user asks to run a skill in the background, read $plugin/skills/st/background.md first. When the user ends the session or says they will continue later, run /stratum:st-handoff in the main session before the last reply. Do not use auto-memory in place of it."
elif [ -n "$top" ] && [ -d "$top/.stratum" ]; then
  echo "Stratum rule: $push"
fi

handoff=$project/.stratum/handoff.md
if [ -f "$handoff" ]; then
  echo "# Session handoff"
  echo
  text=$(LC_ALL=C awk '
    /^## / || /^<!-- st-facts:start -->/ { cut = fence = 0 }
    /^## Goal command[ \t\r]*$/ { cut = 1; had = 3; next }
    !cut { print; next }
    /^[ \t]*```/ { fence = !fence; next }
    fence && !/^[ \t\r]*(none)?[ \t\r]*$/ { goal = 1 }
    END { exit had + goal }' "$handoff")
  found=$?
  case $found in 3 | 4) printf '%s\n' "$text" ;; *) cat "$handoff" ;; esac
  echo
  if [ "$found" = 4 ]; then
    echo "Stratum rule: in a new session's first reply, after the label, show the user a summary of this handoff in at most 3 lines: work done, state, next step; say a goal is saved in .stratum/handoff.md. Do not repeat it after a compaction."
  else
    echo "Stratum rule: in the first reply of a new session, right after the reply label, show the user a summary of this handoff in at most 3 lines: what was done, where the work stands, the next step. Do not show it again after a compaction."
  fi
fi
exit 0
