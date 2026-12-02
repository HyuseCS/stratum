# 005 worktree-existing-path

What: `scripts/st-worktree.sh` refuses a destination path that is already taken (a file, a folder or a symlink, dangling too) unless the folder itself is a live worktree of this repo, registered by git, on the asked branch (issue #134 part 1, docs/harness-audit.md:21). The check runs before `git worktree add` and before both link steps. An existing real worktree on the asked branch keeps working as today.
FRs: 008 FR-001 (a worker gets its own git worktree made with `git worktree add`). st-worktree.sh shows in 008 only as the model for this (spec.md:302).
Impact area: core runtime

## Files
- scripts/st-worktree.sh - replace `if [ ! -d "$wt" ]; then ... fi` (:9-15) with: the path counts as taken when `[ -e "$wt" ] || [ -L "$wt" ]`. A taken path is accepted only when all three hold, each by string equality, and a git error or a missing file counts as no:
  1. `git -C "$wt" rev-parse --path-format=absolute --git-common-dir` equals the same command run in `$main`.
  2. `git -C "$wt" symbolic-ref -q HEAD` equals `refs/heads/$branch`. Not the `--short` form: with a tag and a branch both named `rel`, `--short` gives `heads/rel`.
  3. Git's own registration of `$wt` holds. With `<admin>` the output of `git -C "$wt" rev-parse --absolute-git-dir`, the file `<admin>/gitdir` must exist, and the directory of its content, resolved from inside `<admin>` with `cd` and `pwd -P`, must equal `$wt`. The content is `$wt/.git` for a normal worktree and a path relative to `<admin>` for one made with `git worktree add --relative-paths` (C13). This is git's own registration, so a `cp -r` copy of a worktree fails.

  No `--show-toplevel` check is in the build. On git 2.56.1 a copy reports its own folder there, so check 3 is the one that refuses a copy.

  The script strips trailing slashes from `$wt` before any check (`scripts/st-worktree.sh:7`), so the name `topic/` gives the same path as `topic`.

  Else print `st-worktree.sh: <wt> exists and is not a worktree of this repo on <branch>` to stderr, print nothing to stdout, exit 1. When the path is not taken, the `git worktree add` branch stays as it is. The link steps (:17-24) and `echo "$wt"` do not change. Do not read `git worktree list --porcelain`: it keeps a stale record after the folder is deleted.
- tests/test_st_worktree.sh - new test, cases below.
- README.md:445 - add `bash tests/test_st_worktree.sh` after `bash tests/test_st_worker.sh` in the Tests list. Do not touch the unrelated uncommitted hunk near README.md:209.

## Tests (written first, must fail before the build)
Command: `bash tests/test_st_worktree.sh`

Fixture (or the checks cannot fail): `tmp=$(mktemp -d)`, made real with `pwd -P`, `trap` removes it. `HOME="$tmp/home"` so memory links never go to the real `~/.claude/projects`. A git repo `$tmp/main` with one commit and an untracked `.claude/settings.local.json`. Each case runs the script with `cd "$tmp/main"` and captures rc, stdout and stderr. Same `check()` style as tests/test_st_worker.sh, exit 1 on any FAIL. "No links" below means: no `<path>/.claude/settings.local.json` and no memory link for `<path>` under `$HOME/.claude/projects`.

Red before the build:
- C1 plain folder: `mkdir "$tmp/main-fake"`, run `st-worktree.sh br-fake fake`. Expect rc 1, stdout empty, stderr names the path, no links, `git show-ref --verify refs/heads/br-fake` fails.
- C2 worktree on another branch: `git worktree add -b br-other "$tmp/main-other"`, run `st-worktree.sh br-asked other`. Expect rc 1, stdout empty, no links, no `br-asked` branch.
- C3 two worktrees, wrong pairing: `git worktree add -b br-a "$tmp/main-a"` and `git worktree add -b br-b "$tmp/main-b"`, run `st-worktree.sh br-b a`. Expect rc 1, no links in `$tmp/main-a`.
- C4 stale record: `git worktree add -b br-s "$tmp/main-s"`, `rm -rf "$tmp/main-s"` with no prune, `mkdir "$tmp/main-s"`, run `st-worktree.sh br-s s`. Expect rc 1, no links. (Probe: porcelain still lists `main-s` on br-s, the live check says no.)
- C5 dangling symlink: `ln -s "$tmp/nowhere" "$tmp/main-d"`, run `st-worktree.sh br-d d`. Expect rc 1, `$tmp/main-d` is still a symlink to `$tmp/nowhere`, no `br-d` branch.
- C6 copied worktree: `git worktree add -b br-o "$tmp/main-o"`, `cp -r "$tmp/main-o" "$tmp/main-c"`, run `st-worktree.sh br-o c`. Expect rc 1, stdout empty, no links in `$tmp/main-c`. Then run `st-worktree.sh br-o o`: rc 0, stdout ends with `$tmp/main-o`. (Probe: the copy passes checks 1 and 2 and fails only check 3.)
- C7 independent repo: `git init -b br-i "$tmp/main-i"`, run `st-worktree.sh br-i i`. Expect rc 1, stdout empty, no links.

Green before and after (guards):
- C8 real worktree on the asked branch: `git worktree add -b br-ok "$tmp/main-ok"`, run `st-worktree.sh br-ok ok`. Expect rc 0, stdout ends with `$tmp/main-ok`, settings symlink in it points to `$tmp/main/.claude/settings.local.json`, memory link exists.
- C9 backslash name: `git worktree add -b br-bs "$tmp/main-a\tb"` (literal backslash and `t`, single quoted in the test), run `st-worktree.sh br-bs 'a\tb'`. Expect rc 0, stdout ends with that path.
- C10 tag and branch with one name: `git tag rel`, `git branch rel`, `git worktree add "$tmp/main-rel" rel`, run `st-worktree.sh rel rel`. Expect rc 0, stdout ends with `$tmp/main-rel`. It goes red if the build uses the `--short` form. (Probe: `--short` gives `heads/rel`, the full ref passes.)
- C11 no folder: run `st-worktree.sh br-new new`. Expect rc 0, `git -C "$tmp/main-new" symbolic-ref --short HEAD` is `br-new`, settings symlink made.
- C12 usage: one argument gives rc 2.
- C13 relative-paths worktree: `git worktree add -q --relative-paths -b br-r "$tmp/main-r"`, run `st-worktree.sh br-r r`. Expect rc 0, stdout ends with `$tmp/main-r`. Setup check first: the gitdir file is non-empty and does not start with `/`, so C13 cannot pass on a git without `--relative-paths`. Check 3 must resolve the relative path.
- C14 trailing slash: `st-worktree.sh br-t topic/`, run twice. Expect rc 0 on both calls, and the second call's last stdout line equal to the first call's. The strip at `scripts/st-worktree.sh:7` keeps that path equal to the `pwd -P` value check 3 compares.

## Risks
- R1: an empty folder at the path is now refused too. The request asks for this.
- R2: a stale record whose folder is gone and not replaced is still not taken, so it still goes to `git worktree add`, which stops with git's own error ("missing but already registered worktree", rc 128 in the probe). This stays as today.
- R3: README.md may also be edited by the parallel #134 part 2 change (specs/012-st-update). A merge conflict on the Tests list is possible, small.
