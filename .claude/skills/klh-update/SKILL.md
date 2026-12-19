---
name: klh-update
description: Update KLH's game data from all sources - run scripts/update.py, research every open item, ask the user each remaining decision one at a time, commit per group. Use for "update the data", "refresh the game data", "run the data update", "new Forever build is out", or after a client, QuestieDB or ForeverDB update.
---

# KLH data update (all groups)

The script does everything a script can; you research what it could not settle, ask the rest, apply, check and commit. Rules for research: `research.md` next to this file. The tool's commands and report: `scripts/update.py`, `scripts/klhdata/report.py`; the data and generators: `docs/4. Deep Dive/Data and Generators.md`.

## 1. Run the tool

```sh
python3 -I scripts/update.py detect
~/.config/env/bin/vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY -- python3 -I scripts/update.py all
```

- `all` runs detect, client, quests, reputation, maps, icons and checks, and prints `report: <dir>/report.md` last. Exit 1 means a check failed; the report says which. Keep `<dir>` for every later step.
- vault-env's message says the vault is locked or asks to unlock: stop and ask the user to run `~/.config/env/bin/vault-unlock`. An exit 2 without that message is an `update.py` usage error: read it and fix the command. Never print the key.
- The run is slow (terrain, cities and icon extraction run only when their inputs changed; `--force` reruns them). Run it in the background and wait for it.
- A generator step that timed out may have left its Data file half-written: `git checkout -- <its Data file>` before anything else.

## 2. Work each group

Invoke the group skills in this order, each with the report: `klh-update-quests --report <dir>`, `klh-update-reputation --report <dir>`, `klh-update-maps --report <dir>`, `klh-update-icons --report <dir>`. Called this way they research, apply sourced answers and record decisions, but neither ask nor commit.

Yourself, per `research.md`:
- `client`: read its changed files and checks; a failed step is a decision only when a source needs a choice, otherwise fix the cause (a missing wago.tools build stops the group: report it).
- `checks`: fix every `pin-*` item (only the named value; `research.md` says which group's commit takes it). A failing `scripts/check.sh` that is no count pin is a real failure: find the cause; never weaken a test.

## 3. Summary first

Show the user, before any question:
- changed data per group (`changes` in `report.json`; header-only changes apart), failed and skipped steps;
- the notes under passing checks in `report.md`: the build ruling ("installed X is older than the recorded Y; using Y"), detect's provenance and differences to `sources.json`, a stale AllTheThings copy, the listfile fallback to an older copy, the QuestieDB diff summary;
- what was settled, each with its answer and the sources that settled it;
- what stays open: the "Still open (stored)" items with nothing new, and every failed check whose group could not be recorded;
- the list of decisions, numbered.

## 4. Per group: ask, apply, check, commit

Take the groups in order client, quests, reputation, maps, icons. A header-only change to a `Data/` file is never committed: `git checkout -- <file>`. Every group that ran gets step 3, even with nothing else to commit, so the provenance advances. For each:

1. Ask its decisions one at a time: one AskUserQuestion call per decision, never several in one call, the recommended option first, labelled "(Recommended)", with what was tried in the question. Apply each answer before the next question (data file, doc with sources and date, the local `open-questions.json`). An answer that is a new rule goes into the matching doc as the user's decision with the date.
2. `scripts/check.sh` on the whole tree; fix until it exits 0.
3. `python3 -I scripts/update.py record <group> --report <dir>` (`research.md`, Provenance). It refuses (exit 1) a group with a failed check: then commit the group's applied data without `sources.json`, name the failed source in the message ("...; ForeverDB not refreshed: fetch failed"), and list the failed check under still open.
4. Commit the group: stage by path the files it changed (its report `changes`, data files, docs, its pin fixes, `sources.json`; `open-questions.json` is local and never committed), never `git add -A`. When only `scripts/data/sources.json` changed, commit it alone as "Record data sources". A staged file that also holds a later group's edits: name them in the message. Message like "Update the reputation data for QuestieDB 1.1.16": what changed and from which source. No AI attribution, no session links, never `--no-verify`; a failing hook: fix the cause and commit again.

Nothing of a group is committed while one of its decisions is unanswered. Do not push.

End with the commits made and what stays open.
