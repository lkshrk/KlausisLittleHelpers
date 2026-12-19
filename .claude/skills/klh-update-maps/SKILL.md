---
name: klh-update-maps
description: Refresh KLH's maps and routing data (walkable terrain, city walks, the zone gate comparison, the quest giver audit) and research its open questions. Use for "update the terrain", "refresh the maps data", "check the zone gates", "rerun the terrain audit", or when klh-update calls it with --report.
---

# KLH data update: maps and routing

Research rules: `../klh-update/research.md`. Read it first. Rules for this data: `docs/terrain-routing.md` and `docs/zone-gates.md`.

## 1. The report

- Called with `--report <dir>`: work that report, run nothing.
- Run alone: `python3 -I scripts/update.py maps` (add `--force` only when asked; cities take about 17 minutes); the dir is in the last line, `report: <dir>/report.md`.

`terrain` and `cities` run only when their inputs changed; "skipped: inputs unchanged" means the data and the comparison are as committed.

## 2. The zone gate comparison

Only when the `terrain` step ran: its whole output is `<dir>/terrain-report.txt` (the check names the path). Compare it with `docs/terrain-routing.md`, Comparison with Data/ZoneGates.lua, and its "Reading the report" notes:
- Same matches and distances: replace the doc's table and its build line with the new output.
- A gate that lost its match, a new zone pair only the terrain has, or a nearest distance that grew past the doc's limits: research it per `docs/zone-gates.md` (Sources, Second sources). A crossing needs sources before it goes into `Data/ZoneGates.lua`; one the terrain misses gets a hand link in `scripts/terrain/links.py` (`docs/terrain-routing.md`, Hand links), then `terrain.py` and `cities.py` rerun.

## 3. Research every item

- `terrain-unreached-<zone>`: quest starters or finishers on regions the walkable data does not reach (`scripts/terrain/audit.py`). `docs/terrain-routing.md`, Quest giver audit and Building candidates, decides; `scripts/terrain/buildings.py` and `models.py` (AGENTS.md has their arguments) find bridge, tunnel or lift candidates to source.
- The stored `maps-*` entries (in the report like the others): retry each against the sources named in `docs/terrain-routing.md`, Needs the game. Most need the game; keep those open, never ask the user to look.

After any data change run `scripts/test.sh` (`terrain_data_test.lua`, `terrain_fixed_test.lua`, the `routeterrain*` tests). Do not rerun `update.py maps` into the same report once decisions are recorded: a group run replaces its items.

## 4. What stays open

Per `research.md`, What becomes a decision: record each as a `decision` in the report with what was tried and a recommendation, and remove settled items from it.

Report back to the caller: the comparison's result, settled items (id, answer, sources), decisions recorded, stored questions still open.

## 5. Run alone only

1. Show the summary (changed files, checks, comparison, settled with sources, still open, decisions).
2. Ask each decision with its own AskUserQuestion call, recommended option first; apply each answer.
3. `scripts/check.sh` exits 0, `python3 -I scripts/update.py record maps --report <dir>`, then one commit for the group as in `klh-update` step 4. Nothing is committed while a decision is unanswered. No push.
