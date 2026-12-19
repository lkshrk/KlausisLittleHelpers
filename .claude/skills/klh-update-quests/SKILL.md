---
name: klh-update-quests
description: This skill should be used when the user asks to "update the quest data", "refresh the writs", "check the books against QuestieDB", or refresh Craftsman's Writs and Waylaid Crates, or when klh-update calls it with --report. It refreshes KLH's quest data (QuestieDB release diff, writs and crates, the Library Books check) and researches its open items.
---

# KLH data update: quests

Research rules and the tool commands: `../klh-update/research.md`. Read it first.

For a new QuestieDB release run `klh-update`: the QuestieDB version is recorded with the reputation group, so this group alone never advances it.

## 1. The report

- Called with `--report <dir>`: work that report, run nothing.
- Run alone: `python3 -I scripts/update.py quests` on a clean tree (`klh-update`, step 0); the dir is in the last line, `report: <dir>/report.md`. Exit 1: a check failed; read it in the report before anything else. Exit 2: a usage error or a dirty tree.

The group writes `<dir>/diff.json` (the QuestieDB release diff); the reputation group reads it, and its items about listed factions are the reputation group's, not this one's.

Paths and the build below: `python3 -I scripts/update.py paths` (`questie toc`, `tooltip cache`, `forever build`).

## 2. Research every item

Every `research` item of the `quests` group, the stored `open-questions.json` entries included. By id:

- `writ-npc-<quest>`: a writ QuestieDB gives no turn-in NPC. The answer goes in the `turnin_npc` column of `scripts/data/writs-forever.tsv` (its comment lines say where each column comes from; add the source there), then regenerate `Data/Writs.lua` and `Data/WaylaidCrates.lua` as the tool does:
  `python3 -I scripts/writ-data.py "<folder of the questie toc>" "<tooltip cache>" --fetch --build <forever build>`
  (`docs/4. Deep Dive/Data and Generators.md`, `scripts/writ-data.py`, explains it). Never edit the generated files.
- `books-<slug>-<hash>`: a line of `scripts/books-check.py` where `Features/Books/Data/Books.lua` and QuestieDB differ. `docs/books.md` decides (Sources, Hand-in NPCs, Disputes): fix `Books.lua` when the doc's sources back QuestieDB; when they back ours, record the dispute under Disputes with its sources, then settle the line so it does not come back: `settle quests <id>` and `settle-known books <id> --verdict "recorded dispute: <one line>" --source "docs/books.md#Disputes"` (`research.md`, Applying a settled answer). Rerun `python3 -I scripts/books-check.py "<questie toc>"` until every line it prints is fixed or settled.

After any data change run `scripts/test.sh`. Do not rerun `update.py quests` into the same report once decisions are recorded (`research.md`, Reruns).

## 3. What stays open

Per `research.md`, What becomes a decision: record each as a `decision` with `decide`, with what was tried and a recommendation, and `settle` the settled items.

Report back to the caller: settled items (id, answer, sources, and whether `settle-known` recorded it), decisions recorded, stored questions still open.

## 4. Run alone only

1. Show the summary (changed files, checks, settled with sources, still open, decisions).
2. Ask each decision with its own AskUserQuestion call, recommended option first; apply each answer.
3. `scripts/check.sh` exits 0, `python3 -I scripts/update.py record quests --report <dir>` (it writes nothing: the QuestieDB version is recorded with the reputation group), then one commit for the group as in `klh-update` step 4. Nothing is committed while a decision is unanswered. No push.
