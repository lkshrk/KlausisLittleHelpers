---
name: klh-update-icons
description: This skill should be used when the user asks to "tag new icons", "update the icon search", "refresh the icon names", or refresh the Icon Search names from the community listfile and extract new icon pictures, or when klh-update calls it with --report. It refreshes KLH's Icon Search data and tags new icons by looking at their contact sheets.
---

# KLH data update: icons

Research rules and the tool commands: `../klh-update/research.md`. Read it first. Data and tag format: `docs/4. Deep Dive/Data and Generators.md`, Icon Search catalogs.

## 1. The report

- Called with `--report <dir>`: work that report, run nothing.
- Run alone, on a clean tree (`klh-update`, step 0): `python3 -I scripts/update.py icons` (`--force` reruns the extraction); the dir is in the last line, `report: <dir>/report.md`. Exit 1: a check failed; read it in the report before anything else. Exit 2: a usage error or a dirty tree.

## 2. Tag every sheet

Each `icons-sheet-<name>` item (subject "Tag icon sheet") is one contact sheet; its `hint` is the sheet PNG, its question says how many pictures it holds and the sheet's `run` stamp.

1. Look at the PNG (Read the file). Pictures are numbered left to right, top to bottom, from 1.
2. For every number give 4 to 7 lowercase single-word tags: the object, its category, shapes or effects, and one or two colours. Only what the picture shows; no guesses from the file name.
3. One JSON object per sheet, one per line, into a file outside the repository (`mktemp -d`):
   `{"sheet": "<name>", "run": "<stamp>", "items": [{"n": 1, "tags": ["tree", "plant", "green", "leaf"]}]}`
   Every number on the sheet appears exactly once, each with tags. `run` is the stamp from the item's question; a later extraction renumbers the sheets, and the merge refuses a line whose stamp is not the current sheet's.
4. After all sheets: `python3 -I scripts/update.py icons merge <file> --report <dir>`.
5. The merge writes only sheets that are complete and clean, and removes only their items; a sheet left out of the file stays open and is no error. A failed `icon tag merge` check names each sheet it did not merge (`bad <name>: ...`: a number missing, twice, out of range or without tags, the sheet twice or unknown, or written for another extraction: look at the current sheet and tag it again) and each line that is no JSON (`unparsed line <n>`); those sheets' items stay in the report. Fix those lines in the file and merge it again, until the check passes.

## 3. Encrypted icons

`icons-encrypted` (in the report) lists icons neither client holds and wago.tools serves only zero-filled. Look for another source of the pictures (`research.md`, Source order) and `tried` each source checked. The tool cannot read one; a source that has them is a decision on how to add them. When the tool drops the entry (its list is empty), nothing is left to do.

## 4. Counts

The catalog and the merge change the counts: `scripts/check.sh` then fails on the `eq(named, N` and `eq(tagged, N` pins in `.tools/tests/icon_search_test.lua`, and the doc's "filenames for N icon IDs" and "visual search terms for N icon IDs" no longer match. Update only those values to `named` and `tagged` of `python3 -I scripts/update.py counts` (`research.md`, Count pins), in the icons commit. The catalog holds only icons the picker offers on either client, so sheets show only those; `scripts/icon-visual/unlisted-tags.tsv` (tags of icons a build no longer lists) is part of the icons commit when it changes.

## 5. What stays open

Per `research.md`, What becomes a decision. Report back to the caller: sheets tagged and icons merged, sheets the merge refused, the new count, decisions recorded, what stays open.

## 6. Run alone only

1. Show the summary (changed files, checks, sheets tagged, still open, decisions).
2. Ask each decision with its own AskUserQuestion call, recommended option first; apply each answer.
3. `scripts/check.sh` exits 0, `python3 -I scripts/update.py record icons --report <dir>`, then one commit for the group as in `klh-update` step 4. Nothing is committed while a decision is unanswered. No push.
