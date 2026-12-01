---
name: st-sync
description: Maintainer only. In the Stratum repo, list each upstream change since the pinned commit in vendor.lock, draft the ports into Stratum's forks, and wait for review. Run monthly.
---

# /stratum:st-sync

Run only in the Stratum repo itself: the project root must hold `vendor.lock` and
`.claude-plugin/plugin.json` with `"name": "stratum"`. Anywhere else, say so and stop.

1. For each entry in `vendor.lock`: shallow-clone or fetch `repo` into the scratchpad, then list
   commits from `commit` to the newest on `ref` that touch `path` (or the whole repo if no path).
   Skip entries with no new commits.
2. Report one line per source: name, commits since pin, and a one-line summary of what changed.
   Ask the user which sources to port. Default: all with changes.
3. For each chosen source, start a subagent (sonnet) that reads the upstream diff for the files
   Stratum forked (see `THIRD_PARTY_NOTICES.md` for the mapping) and applies the same change to
   Stratum's copy, keeping Stratum's renames (`st-*` names, paths). It must not change design
   content beyond the upstream change, and reports anything it could not port.
4. graphify: compare the skill's upstream version with `graphify --version`. If the program is
   older than the skill, tell the user to upgrade it before taking the skill update.
   FigCraft: run `gh release view -R storytold/figcraft --json tagName -q .tagName`. When its version is newer than the `v<N.N.N>` in `releases/download/` on the Install line of `skills/st-design/design-tool.md`, report both.
   On the maintainer's OK, change the old version to the new one in both places on the Install bullet (`<rel>` and `<pkg>`, on two lines), run `bash tests/test_design_lane.sh` and `bash tests/test_st_update.sh`, and commit `sync(figcraft): supported version (v<old>..v<new>)`. The floor in `scripts/st-figcraft.sh` `check` does not change.
5. Design lane detector map: after an impeccable or hallmark port, compare the `ignore:` and `keep:` lines of `skills/st-design/engine.md` with `impeccable detect --list-rules`, or with the `id:` rows of `crates/foundation/src/registry.rs` at the new pin when it prints nothing. Map each new id, drop each removed one, and recheck each rule whose lint gate changed, before the sync commit.
6. Show the user the combined diff, source by source. On their OK, update each ported entry's
   `commit` (and `version` where present) and set `synced` to today in `vendor.lock`, then commit
   one commit per source: `sync(<source>): <summary> (<old>..<new>)`.
7. Run the tests that check the ported files (grep `tests/` for each changed path) and report the result. Run every test in `tests/` only when the user asks in their own words. Push only on the user's "push".
