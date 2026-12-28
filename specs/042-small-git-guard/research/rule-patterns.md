# Research: which rules work, tested live

2026-12-28, Claude Code 2.1.358, `claude -p` with Sonnet 5.6 in throwaway repos with a local fake remote. No Stratum plugin was loaded. Each test session had `"allow": ["Bash"]` in Manual mode, so only a rule can stop a command, and the auto mode judge cannot hide a rule that does not work.

## Results

| Test | Cases | As expected |
|---|---|---|
| First short list, each form of FR-001 and FR-002, and harmless commands | 94 | 94 |
| List with S15 and S18, the same and 40 more | 134 | 134 |
| Final list, with the three tag patterns of S24 (0 hits in the saved commands) | 14, and 14 with no rules | 14, and 14 ran |
| Control: 45 of the same commands with no rules | 45 | 45 ran |
| Rules for the old settings, and for a default branch `develop` | 42 | 42 |
| Which settings file reaches which session | 7 | see F5 |

## The rules that were tested

Each pattern goes into a rule as `Bash(<pattern>)`. Each pattern that starts with `git ` is written two times: as it is, and with `git -* ` in place of `git `, which catches `git -C <folder> ...` and `git -c <key>=<value> ...`.

Deny:

```
git* --no-verify*          git* -c core.hooksPath*  git* -c core.hookspath*
git add* -A*               git add* --all*          git add* .        git add* . *
git commit -n*             git commit -an*          git commit* -n    git commit* -n -*
git push*--delete*         git push* -d*            git push* :**     git push*--mirror*   git push*--prune*
```

Ask:

```
git push*--force*          git push* -f*            git push* -uf*    git push* +*
git push*main              git push*main *          git push*master   git push*master *
git push                   git push -q              git push* origin  git push* HEAD
git push*--all*            git push*--tags*         git push* @       git push*$*
git push*--follow-tags*    git push* origin -*      git push* HEAD -*
git push -u                git push -v              git push --quiet
git push* v*.*             git push* tag *          git push*/tags/*
```

Rules for the old settings (ask or deny, as the guard file says):

```
reset_hard       git reset* --hard*
clean            git clean* -*f*
discard          git checkout* .   git checkout* . *   git restore* .   git restore* . *   git checkout* -f*
                 git checkout* --force*   git switch* -f*   git switch* --force*   git switch* --discard-changes*
branch_delete    git branch* -d*   git branch* -D*   git branch* --delete*
worktree_remove  git worktree remove*
worktree_prune   git worktree prune*
force_push       the four force patterns above, as deny
```

## Facts

- F1. `:*` at the end of a pattern is another way to write ` *`, so `git push* :*` does not work as text. `git push* :**` does: it refused `origin :feature` and let `HEAD:refs/heads/feature` run.
- F2. Claude Code takes the quotes and the redirects off before it compares: `git push origin "main"` and `git push 2>&1` asked.
- F3. A rule also matched after `ls &&`, in `"$(...)"`, in a `for` loop, in `( )`, on line 3, after `FOO=1` and after `timeout 20`. Text in a heredoc and in `echo '...'` did not match. Text in the message of a plain `git commit` did not match either, except for the patterns for ` --no-verify`, ` -n -`, or ` -n` at the end (research.md R2). With `git -C` or `git -c` in front, the twins do match it: `git -C . commit -m 'docs: a push to main asks'` asks, and one that names `git add -A` is refused.
- F4. `git push origin $(...)` with no quotes asked: Claude Code cannot check it. With quotes, or through a variable that `$(...)` fills, it ran. The pattern `git push*$*` stops both (S18).
- F5. Which file reaches a session:

  | Rules in | Session in | Rules work |
  |---|---|---|
  | `.claude/settings.json` | main checkout | yes |
  | `.claude/settings.json`, committed | linked worktree that has the commit | yes |
  | `.claude/settings.json`, not committed | linked worktree | no |
  | `.claude/settings.local.json` of the main checkout | linked worktree | yes |
  | `.claude/settings.json` at the top | subfolder of the repo | no |
  | `.claude/settings.local.json` at the top | subfolder of the repo | yes |

  The docs say the same of the local file: "In a worktree, it uses the file at the main checkout's root" (https://code.claude.com/docs/en/settings.md).
- F6. Leftover plugin options that the plugin no longer has cause no error. Tested with a small plugin that has only `commit`, and settings with `commit`, `reset_hard`, `push` and `force_push`.
- F7. In the 29,136 saved commands (60,339 git parts, private, not in the repo) a local copy of the matching (Python, not Claude Code itself) finds that the first short list, before S18, would refuse 112 commands and ask for 115. 5 hits were wrong: 4 `git -C ... stash push` calls whose message names the main folder, and `git -C ... commit -m 'chore: second push'`.
- F8. The docs say that rules are no security wall. Not matched: `/usr/bin/git push`, `sh -c 'git push'`.

## Finding a commit without a parser

A small finder hides quoted text, comments and heredoc text with one pattern, then looks for `git [options] commit` at a place where a command starts. Compared with the old parser on the saved commands:

| | Count |
|---|---|
| Commits that both find | 2,267 |
| The old parser finds, the small one does not | 10, all in a script that a heredoc writes to a file: no commit in that command |
| The small one finds, the old one does not | 2, both Python text in a heredoc |
| Commands that the old parser cannot read | 261. The small one finds 70 commits in them and misses 1 real one (a `"` in single quotes in `"$(...)"`) |
