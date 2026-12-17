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

if [ -f "$project/.stratum/handoff.md" ]; then
  echo "# Session handoff"
  echo
  cat "$project/.stratum/handoff.md"
  echo
  echo "Stratum rule: in the first reply of a new session, right after the reply label, show the user a summary of this handoff in at most 3 lines: what was done, where the work stands, the next step. Do not show it again after a compaction."
fi
if [ -d "$project/.stratum" ]; then
  subj=
  [ -e "$project/.stratum/commit-standard" ] && subj="Write the subject as type(scope): what, like fix(019): handle empty list. "
  label=Orchestrator
  [ -f "$project/.stratum/worker" ] && label=Worker
  echo "Stratum rule: begin every reply with the label [$label]. A Stratum hook line on a prompt can name a different label for that reply; use that one instead. Write and change files with the Write or Edit tool, never with a Bash heredoc, echo or printf redirect. The git guard reads Bash text and stops on git words it cannot parse. Commit with git commit -m 'subject' -m 'body': single quotes, no heredoc, no backticks and no \$(. The git guard denies other forms. ${subj}Add no Co-Authored-By line. Full standard: $plugin/agents/st-git.md step 6. Set each Agent call's description to only the task, like \"US1 review\" or \"T004 test\". The panel already shows the agent's name and the reply label shows the lane. When you relay a subagent's report, keep its [tag]. Background: when the user asks to run st-impeccable (an audit), st-review, st-ponytail-audit or st-ponytail-debt in the background, note git rev-parse HEAD and git status --porcelain --untracked-files=all, then start the agent of the same name (stratum:<name>). Pass it the plugin root ($plugin), the project root and, for st-impeccable, the target. For st-review, pass the feature dir and the range, found as /stratum:st-review steps 1 and 2 say (stop where they stop), and check each finding against the source before you show it. When its report arrives, run both again: any difference is a finding to check, since the main session may also have changed files. Any other skill asked for in the background, except st-handoff: say in one line that it runs only in the main session. When the user ends the session or says they will continue later, run /stratum:st-handoff in the main session before the last reply. Do not use auto-memory in place of it."
fi
exit 0
