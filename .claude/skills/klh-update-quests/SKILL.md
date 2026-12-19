---
name: klh-update-quests
description: Refresh KLH's quest data (QuestieDB release diff, Craftsman's Writs and Waylaid Crates, the Library Books check) and research its open items. Use for "update the quest data", "refresh the writs", "check the books against QuestieDB", "new QuestieDB release", or when klh-update calls it with --report.
---

# KLH data update: quests

Research rules: `../klh-update/research.md`. Read it first.

## 1. The report

- Called with `--report <dir>`: work that report, run nothing.
- Run alone: `python3 -I scripts/update.py quests`; the dir is in the last line, `report: <dir>/report.md`. Exit 1: a check failed; read it in the report before anything else.

The group writes `<dir>/diff.json` (the QuestieDB release diff); the reputation group reads it, and its items about listed factions are the reputation group's, not this one's.

## 2. Research every item

Every `research` item of the `quests` group, the stored `open-questions.json` entries included. By id:

- `writ-npc-<quest>`: a writ QuestieDB gives no turn-in NPC. The answer goes in the `turnin_npc` column of `scripts/data/writs-forever.tsv` (its comment lines say where each column comes from; add the source there), then regenerate `Data/Writs.lua` and `Data/WaylaidCrates.lua` with `scripts/writ-data.py` as `docs/4. Deep Dive/Data and Generators.md` (`scripts/writ-data.py`) says. Never edit the generated files.
- `books-<slug>-<hash>`: a line of `scripts/books-check.py` where `Features/Books/Data/Books.lua` and QuestieDB differ. `docs/books.md` decides (Sources, Hand-in NPCs, Disputes): fix `Books.lua` when the doc's sources back QuestieDB, record a dispute when they back ours. Rerun `python3 -I scripts/books-check.py "<Forever AddOns>/QuestieDB/QuestieDB_Forever.toc"` until only recorded disputes remain.

After any data change run `scripts/test.sh`. Do not rerun `update.py quests` into the same report once decisions are recorded: a group run replaces its items.

## 3. What stays open

Per `research.md`, What becomes a decision: record each as a `decision` in the report with what was tried and a recommendation, and remove settled items from it.

Report back to the caller: settled items (id, answer, sources), decisions recorded, stored questions still open.

## 4. Run alone only

1. Show the summary (changed files, checks, settled with sources, still open, decisions).
2. Ask each decision with its own AskUserQuestion call, recommended option first; apply each answer.
3. `scripts/check.sh` exits 0, `python3 -I scripts/update.py record quests --report <dir>` (it writes nothing: the QuestieDB version is recorded with the reputation group), then one commit for the group as in `klh-update` step 4. Nothing is committed while a decision is unanswered. No push.
