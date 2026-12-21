---
name: klh-update
description: This skill should be used when the user asks to "update the data", "refresh the game data", "run the data update", says "new Forever build is out" or "new QuestieDB release", or after a client, QuestieDB or ForeverDB update. It runs scripts/update.py over every group, researches every open item, asks the user each remaining decision one at a time and commits per group.
---

# KLH data update (all groups)

The script does everything a script can; you research what it could not settle, ask the rest, apply, check and commit. Rules for research and every tool command: `research.md` next to this file. The data and generators: `docs/4. Deep Dive/Data and Generators.md`, Updating the data.

## 0. Clean tree

`git status --short` must print nothing (gitignored files never show). Anything listed: stop and tell the user which files; never stash, commit or revert work that is not yours. `update.py` refuses a group run on a dirty tree itself (exit 2, one line naming the first change); never pass `--allow-dirty` to the `all` run.

## 1. Run the tool

```sh
~/.config/env/bin/vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY -- python3 -I scripts/update.py all
```

- `all` runs detect, client, quests, reputation, maps, icons and checks, and prints `report: <dir>/report.md` last. A group the user leaves out ("all except icons"): add `--skip <group>` per group, never run the groups one by one; step 2 then skips that group's skill. Exit 1: a check failed; the report says which. Keep `<dir>` for every later step.
- An exit 2 or a vault message: `research.md`, Safety.
- The run is slow (terrain, cities and icon extraction run only when their inputs changed; `--force` reruns them). Run it in the background and wait for it. A timed-out generator: `research.md`, Generated files, first.
- Committing an `icons merge` changes `Data/IconVisualTags.lua`, an input of the icon extraction: the next icons run redoes the extraction (up to about an hour).

## 2. Work each group

Invoke the group skills in this order, each with the report: `klh-update-quests --report <dir>`, `klh-update-reputation --report <dir>`, `klh-update-maps --report <dir>`, `klh-update-icons --report <dir>`. Called this way they research, apply sourced answers and record decisions, but neither ask nor commit.

Yourself, per `research.md`:
- `client`: read its changed files and checks; a failed step is a decision only when a source needs a choice, otherwise fix the cause (a missing wago.tools build stops the group: report it). After the fix, rerun the group into the same report: `python3 -I scripts/update.py client --report <dir>` (a client rerun into a report skips the dirty-tree check, since its outputs are the uncommitted generated files; client has no items, so nothing recorded is lost).
- `checks`: fix every `pin-*` item (only the named value; `research.md`, Count pins, says which group's commit takes it). A failing `scripts/check.sh` that is no count pin is a real failure: find the cause; never weaken a test.

## 3. Summary first

Show the user, before any question:
- changed data per group (`changes` in `report.json`; header-only changes apart), failed and skipped steps;
- the notes under passing checks in `report.md`: the build ruling ("installed X is older than the recorded Y; using Y"), detect's provenance and differences to `sources.json`, a stale AllTheThings copy, the listfile fallback to an older copy, the QuestieDB diff summary;
- what was settled, each with its answer and the sources that settled it, and what went into `scripts/data/settled.json`;
- what stays open: the "Still open (stored)" items with nothing new, and every failed check whose group could not be recorded;
- the list of decisions, numbered.

## 4. Per group: ask, apply, check, commit

Take the groups in order client, quests, reputation, maps, icons. A header-only change to a `Data/` file is never committed: `git checkout -- <file>`. Every group that ran gets step 3, even with nothing else to commit, so the provenance advances. For each:

1. Ask its decisions one at a time: one AskUserQuestion call per decision, never several in one call, the recommended option first, labelled "(Recommended)", with what was tried in the question. Apply each answer before the next question (data file, doc with sources and date, then `settle`, `store` or `settle-known` as `research.md` says). An answer that is a new rule goes into the matching doc as the user's decision with the date.
2. `scripts/check.sh` on the whole tree; fix until it exits 0.
3. `python3 -I scripts/update.py record <group> --report <dir>` (`research.md`, Provenance). It refuses (exit 1) a group with a failed check: then commit the group's applied data without `sources.json`, name the failed source in the message ("...; ForeverDB not refreshed: fetch failed"), and list the failed check under still open.
4. Commit the group: stage by path the files it changed (its report `changes`, data files, docs, its pin fixes, `sources.json`, `settled.json`; `open-questions.json` is local and never committed), never `git add -A`. When only `scripts/data/sources.json` changed, commit it alone as "Record data sources". A staged file that also holds a later group's edits: name them in the message. Message like "Update the reputation data for QuestieDB 1.1.16": what changed and from which source. No AI attribution, no session links, never `--no-verify`; a failing hook: fix the cause and commit again.

Nothing of a group is committed while one of its decisions is unanswered. Do not push.

End with the commits made and what stays open.
