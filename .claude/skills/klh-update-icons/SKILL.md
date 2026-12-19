---
name: klh-update-icons
description: Refresh KLH's Icon Search data (icon names from the community listfile, picture extraction) and tag new icons by looking at their contact sheets. Use for "tag new icons", "update the icon search", "refresh the icon names", or when klh-update calls it with --report.
---

# KLH data update: icons

Research rules: `../klh-update/research.md`. Read it first. Data and tag format: `docs/4. Deep Dive/Data and Generators.md`, Icon Search catalogs.

## 1. The report

- Called with `--report <dir>`: work that report, run nothing.
- Run alone: `python3 -I scripts/update.py icons` (`--force` reruns the extraction); the dir is in the last line, `report: <dir>/report.md`.

## 2. Tag every sheet

Each `icons-sheet-<name>` item (subject "Tag icon sheet") is one contact sheet; its `hint` is the sheet PNG, its question says how many pictures it holds.

1. Look at the PNG (Read the file). Pictures are numbered left to right, top to bottom, from 1.
2. For every number give 4 to 7 lowercase single-word tags: the object, its category, shapes or effects, and one or two colours. Only what the picture shows; no guesses from the file name.
3. One JSON object per sheet, one per line, into a file outside the repository (`mktemp -d`):
   `{"sheet": "<name>", "items": [{"n": 1, "tags": ["tree", "plant", "green", "leaf"]}]}`
   Every number on the sheet appears once.
4. After all sheets: `python3 -I scripts/update.py icons merge <file> --report <dir>`. A failed `icon tag merge` check: fix the file and merge again.
5. The merge keeps the icons group and removes the items of the sheets the file holds; a sheet left out stays open.

## 3. Encrypted icons

`icons-encrypted` (in the report) lists icons neither client holds and wago.tools serves only zero-filled. Look for another source of the pictures (`research.md`, Source order). The tool cannot read one; a source that has them is a decision on how to add them. When the tool drops the entry (its list is empty), nothing is left to do.

## 4. Counts

The merge changes the tagged count: `scripts/check.sh` then fails on the `eq(tagged, N` pin in `.tools/tests/icon_search_test.lua`, and the doc's "visual search terms for N icon IDs" no longer matches. Update only those values to the new count (`research.md`, Count pins), in the icons commit.

## 5. What stays open

Per `research.md`, What becomes a decision. Report back to the caller: sheets tagged and icons merged, the new count, decisions recorded, what stays open.

## 6. Run alone only

1. Show the summary (changed files, checks, sheets tagged, still open, decisions).
2. Ask each decision with its own AskUserQuestion call, recommended option first; apply each answer.
3. `scripts/check.sh` exits 0, `python3 -I scripts/update.py record icons --report <dir>`, then one commit for the group as in `klh-update` step 4. Nothing is committed while a decision is unanswered. No push.
