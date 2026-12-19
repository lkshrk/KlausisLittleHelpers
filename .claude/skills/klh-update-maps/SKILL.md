---
name: klh-update-maps
description: This skill should be used when the user asks to "update the terrain", "refresh the maps data", "check the zone gates", "rerun the terrain audit", or refresh the walkable terrain, city walks or quest giver audit, or when klh-update calls it with --report. It refreshes KLH's maps and routing data and researches its open questions.
---

# KLH data update: maps and routing

Research rules and the tool commands: `../klh-update/research.md`. Read it first. Rules for this data: `docs/terrain-routing.md` and `docs/zone-gates.md`.

## 1. The report

- Called with `--report <dir>`: work that report, run nothing.
- Run alone, on a clean tree (`klh-update`, step 0): `python3 -I scripts/update.py maps` (add `--force` only when asked; cities take about 17 minutes); the dir is in the last line, `report: <dir>/report.md`. Exit 1: a check failed; read it in the report before anything else. Exit 2: a usage error or a dirty tree.

`terrain` and `cities` run only when their inputs changed; "skipped: inputs unchanged" means the data and the comparison are as committed.

Paths below: `python3 -I scripts/update.py paths` (`questie toc`, `listfile`; a listfile marked missing comes with the next icons run).

## 2. The zone gate comparison

Only when the `terrain` step ran: its whole output is `<dir>/terrain-report.txt` (the check names the path). Compare it with `docs/terrain-routing.md`, Comparison with Data/ZoneGates.lua, and its "Reading the report" notes:
- Same matches and distances: replace the doc's table and its build line with the new output.
- A gate that lost its match, a new zone pair only the terrain has, or a nearest distance that grew past the doc's limits: research it per `docs/zone-gates.md` (Sources, Second sources). A crossing needs sources before it goes into `Data/ZoneGates.lua`; one the terrain misses gets a hand link in `scripts/terrain/links.py` (`docs/terrain-routing.md`, Hand links).
- After a hand link or a `Data/ZoneGates.lua` change, regenerate directly, not through `update.py maps` (a group run would replace the report's items):
  `python3 -I scripts/terrain/terrain.py --report > <dir>/terrain-report.txt 2>&1`
  `python3 -I scripts/terrain/cities.py "<questie toc>"`
  then compare the new `terrain-report.txt` again.

## 3. Research every item

- `terrain-unreached-<zone>`: quest starters or finishers on regions the walkable data does not reach (`scripts/terrain/audit.py`). `docs/terrain-routing.md`, Quest giver audit and Building candidates, decides; `python3 -I scripts/terrain/buildings.py "<listfile>"` and `python3 -I scripts/terrain/models.py "<listfile>" <zone uiMap> <x> <y> <radius> <word>` find bridge, tunnel or lift candidates to source. A spawn accepted where it stands (recorded in that doc section with its source): `settle-known maps <spawn>`, the spawn copied as the question names it (`npc:1234`, `object:5678`); a zone row whose spawns are all settled stops coming back.
- The stored `maps-*` entries (in the report like the others): retry each against the sources named in `docs/terrain-routing.md`, Needs the game, and `tried` what you checked. Most need the game; keep those open, never ask the user to look.

After any data change run `scripts/test.sh` (`terrain_data_test.lua`, `terrain_fixed_test.lua`, the `routeterrain*` tests). Do not rerun `update.py maps` into the same report once decisions are recorded (`research.md`, Reruns).

## 4. What stays open

Per `research.md`, What becomes a decision: record each as a `decision` with `decide`, with what was tried and a recommendation, and `settle` the settled items.

Report back to the caller: the comparison's result, settled items (id, answer, sources, and whether `settle-known` recorded it), decisions recorded, stored questions still open.

## 5. Run alone only

1. Show the summary (changed files, checks, comparison, settled with sources, still open, decisions).
2. Ask each decision with its own AskUserQuestion call, recommended option first; apply each answer.
3. `scripts/check.sh` exits 0, `python3 -I scripts/update.py record maps --report <dir>`, then one commit for the group as in `klh-update` step 4. Nothing is committed while a decision is unanswered. No push.
