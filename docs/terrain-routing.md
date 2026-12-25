# Terrain routing data

`Data/Maps/Terrain.lua` (`ns.Terrain`) holds walkable regions, the portals where two regions touch, hand links and the walking distances between them, for Kalimdor (1414) and the Eastern Kingdoms (1415) of WoW Forever. It is generated from the installed client's terrain by `scripts/terrain/terrain.py` and is never edited by hand. The route planner reads it at run time (see Runtime below); `Data/ZoneGates.lua` stays as the list of confirmed zone pairs, for the three cities the terrain cannot reach and as the model used when the option is off. The file loads on WoW Forever only (`ns.IS_FOREVER == false` returns early, as `Data/TaxiPaths.lua` does).

## Regenerate

```sh
python3 -I scripts/terrain/terrain.py            # writes Data/Maps/Terrain.lua
python3 -I scripts/terrain/terrain.py --report   # also prints the comparison below as Markdown
python3 -I scripts/terrain/audit.py "<Forever AddOns>/QuestieDB/QuestieDB_Forever.toc" [--cities]   # where quest givers stand (read only)
python3 -I scripts/terrain/buildings.py <community-listfile.csv> [--all]                            # buildings over gaps (read only)
python3 -I scripts/terrain/models.py <community-listfile.csv> <zone uiMap> <x> <y> <radius> <word>   # where one placed model's floor meets the ground (read only)
python3 -I scripts/terrain/cities.py "<Forever AddOns>/QuestieDB/QuestieDB_Forever.toc" [--report]  # writes Data/Maps/Cities.lua; --report prints the rule's error and every gate walk
python3 -I scripts/terrain/heights.py "<Forever AddOns>/QuestieDB/QuestieDB_Forever.toc" <ClassicDB .sql.gz>   # writes scripts/terrain/cityheights.py, the floor heights cities.py reads; rerun only when QuestieDB's city spawns change
```

- Reproducible from an empty cache (checked with `XDG_CACHE_HOME` pointing at a new folder; both data files came out byte for byte the same): `terrain.py` takes 44 s there (CascLib cloned and built, 1724 tiles extracted; 20 s with the cache), `cities.py` 17 minutes (the three floor graphs; about 4 minutes with them cached), `heights.py` a few seconds. Order: `heights.py` only when QuestieDB's city spawns change (its output `cityheights.py` is checked in, the dump is fetched by hand into a fresh `mktemp -d`), then `terrain.py`, then `cities.py`; the two data files do not read each other.
- Needs git, cmake, g++ and Python with numpy. The game folder is `WOW_DIR` (default `/mnt/stuff/Games/World of Warcraft`, as `scripts/sync.sh`); it is only read. The build is the `wowf` row of its `.build.info`.
- The first run clones CascLib (https://github.com/ladislav-zezula/CascLib, MIT, pinned commit in `tools.py`) into a fresh directory under `~/.cache/klh/terrain/`, builds it there and compiles the two helpers `cx.cpp` (extracts files by fileDataID) and `grid.cpp` (region labels and shortest paths) into `~/.cache/klh/terrain/bin/`, each binary named by a hash of its source (and, for `cx`, the CascLib commit), so a change rebuilds it. Nothing of it is vendored.
- Per build, `~/.cache/klh/terrain/<build>/` keeps the extracted WDT and root ADT tiles (`tiles/<instance>/<fileDataID>.bin`), the height grids (`grid-<instance>-<hash>.npz`, keyed by a hash of `adt.py`, `extract.py` and `liquid.py`, which produce them) and the wago.tools tables `AreaTable`, `UiMap`, `UiMapAssignment`, `LiquidType` and `TaxiNodes` (`csv/`). The run also reads `Data/TaxiPaths.lua` (which taxi nodes are used, and the docks) and `Data/Teleports.lua` (the landings) for the fixed points, so regenerate after either changes. About 1.5 GB for build 1.60.1.71309. Delete the folder to start over.
- Run time on builds 1.60.1.71309 and 1.60.1.71346: about 35 s from an empty build cache (extraction included), 10 to 15 s with the tiles cached, plus about 10 s once for the CascLib build. Two runs on one setup give the same file. The axis that cuts long portal stretches has a fixed sign, so the result does not depend on the numpy or BLAS build's SVD sign; last-bit differences in another numpy build could still, rarely, move a cut by one contact.
- With the road list (Roads, below) the cache also keeps the `_tex0` tiles (1.3 GB) and `roads-<instance>-<hash>.npz`; measured on build 1.60.1.71346: 85 s from an empty cache, 22 s warm, 35 s with the tiles but not the road masks cached, byte for byte the same each time.
- After a new client build: run it, check `scripts/check.sh` (the data test below), read the report and compare it with the one here.

## Pipeline

| Step | File | What it does |
| --- | --- | --- |
| Tools | `tools.py` | Build detection, cache layout, CascLib clone and build, helper binaries, wago.tools tables |
| Extract | `extract.py`, `cx.cpp` | The continent's WDT (Kalimdor 782779, Eastern Kingdoms 775971); its `MAID` table lists each tile's root ADT fileDataID (988 and 736 tiles) |
| Heights | `adt.py` | One grid of 128 x 128 cells per tile (1600/3/128 = 4.17 yards a cell) from each `MCNK` chunk: `MCVT` heights (the 9 x 9 outer and 8 x 8 inner vertices), holes (the 8-byte high-resolution bitmap when the chunk has flag 0x10000, else the 16-bit low-resolution mask) and the chunk's area id; `liquid.py` reads the tile's `MH2O` chunk into a water surface height per cell (none = dry) |
| Regions | `regions.py`, `grid.cpp` | Walkable cells, regions, small-region merging, portals |
| Links | `links.py` | Hand links, each end snapped to the nearest region of its zone |
| Distances | `paths.py`, `grid.cpp` | Shortest paths inside each region; each portal's swim surcharge |
| Roads | `roads.py` | The `_tex0` tiles' texture layers: fine cells painted with a road texture (Roads, below) |
| Output | `output.py` | The coarse grid and the Lua file |
| Report | `report.py` | The comparison with `Data/ZoneGates.lua` |

Rules and their parameters (in `regions.py`, `links.py` and `output.py`):

- A cell is walkable when the steepest of its four triangles (outer corners and the inner vertex) is under 50 degrees (`MAX_SLOPE`; the client's own limit: reverse engineering of the 1.12.1 collision code gives cos 50 and tan 50 as constants, a face being walkable when its normal's z exceeds cos 50 = 0.6427876, with a step-up height of 2.0 yards, the 3.3.5a client uses the same cosine and namigator adopts 50, while server creature navmeshes use 55 to 60 and are no reference; https://github.com/Shard/wrath-mcp/issues/85, https://github.com/cjber/shortest-path-forever/issues/639, https://github.com/Shard/WrathBench/pull/601), it is not a hole and the water over it is at most 60 yards deep (`DEEP_WATER`). The slope is the angle of the triangle normal, with its cosine capped at 1: without the cap, rounding put the cosine of a flat or nearly flat triangle above 1, its angle was not a number and the cell counted as unwalkable (about 340,000 land cells in the Eastern Kingdoms and 330,000 on Kalimdor: city floors, plateaus, gorge floors, and the whole flat sea bed). Ground under shallower water counts, so lakes, rivers and coasts can be crossed (swum); the open sea, whose bed lies 515 yards under the surface, cannot. Ground under water still has to pass the slope test. Lava is neither ground nor a swim: a cell under liquid whose `LiquidType` row has `SoundBank` 2 and "magma" or "lava" in its name (`liquid.lava_types`; "Slow Magma" 7 and "Lava - Molten" 1267 on these maps) is not walkable. `SoundBank` 2 alone would also take the fel pools (1268, 1269, 1347 to 1349) and the tar pits (1284), which can be waded, so they stay water. The terrain tiles hold little lava (2867 cells in the Eastern Kingdoms, 54 on Kalimdor, one coarse cell in all): the lava of Searing Gorge and the Burning Steppes is mostly not `MH2O` liquid, and blocking it changed no region or portal. At 60 degrees the spike found a false exit out of Un'Goro; at 50 it found exactly the two real ones. The WoW Forever client keeps the limit: `_forever_/Wow.exe` of build 1.60.1.71542 holds exactly one each of cos 50 (float 0x3f248dbb), tan 50 (0x3f988b62), 1.849399 (tan 61.6, the 1.12.1 settle sweep) and 0.54071623 in its float literal pool, and none of cos or tan 55, tan 60 or cos or tan 70, the same set as the 1.12.1 constants the reverse engineering above names (checked 2026-12-19; the code section is encrypted on disk, so the call sites are not seen). The 60-yard depth rule against the client's own fatigue water: the `MH2O` attribute blocks mark 122,602 cells on Kalimdor and 100,725 in the Eastern Kingdoms as deep, all ocean, 119 yards deep or more (1st percentile; median 175), and 99.5% and 100% of them lie over 60 yards; most ocean chunks carry no attribute block, so the flag cannot replace the rule. Inland water over 60 yards is 1272 cells in all (Darnassus' city water, one large Eastern Kingdoms lake, a few dozen elsewhere) (build 1.60.1.71542, 2026-12-19).
- Steps (`regions.steps`): one unwalkable cell (4.2 yards, `STEP_CELLS` 1) under 55 degrees (`STEP_SLOPE`) and otherwise ground, with walkable cells of one area on both sides of it in its row or column, is walkable too. A lip that thin and that close to the limit is a step, not a wall; one such cell of 51.5 to 52 degrees on the road at Feralas 63, 51 had cut Camp Mojache and Thalanaar (1041 coarse cells) off from the west of Feralas. The setting is the smallest of the sweep below that joins them with room to spare and breaks no barrier.

Step rule sweep (each setting regenerated and read through the runtime with the current gates and links; points = the 150 sample points of the Runtime section on their zone's main live region):

| Run, limit | Kalimdor regions, portals, open, blocked | Eastern Kingdoms regions, portals, open, blocked | Points | Camp Mojache | Barriers broken |
| --- | --- | --- | --- | --- | --- |
| none | 112, 65, 54, 11 | 114, 94, 78, 16 | 132 | cut off | - |
| 1 cell, 52 | 114, 69, 56, 13 | 113, 97, 77, 20 | 137 | joined | none |
| 1 cell, 55 (used) | 116, 72, 58, 14 | 116, 103, 84, 19 | 137 | joined | none |
| 1 cell, 60 | 118, 77, 63, 14 | 117, 107, 88, 19 | 138 | joined | none listed; new contacts Ashenvale - Azshara (2) and Elwynn Forest - Stormwind City (1) |
| 2 cells, 52 | 117, 69, 56, 13 | 117, 101, 81, 20 | 137 | joined | none |
| 2 cells, 55 | 116, 79, 62, 17 | 119, 111, 91, 20 | 136 | joined | crest contacts Burning Steppes - Elwynn Forest (1) and Mulgore - Shen'dralas (2) |
| 2 cells, 60 | 119, 91, 65, 26 | 121, 126, 102, 24 | 139 | joined | the crests; Searing Gorge cliffs (Loch Modan - Searing Gorge, Burning Steppes - Riverglades); Thousand Needles mesa piece reached over ground without a zone |
| 3 cells, 52 | 117, 69, 56, 13 | 118, 101, 81, 20 | 137 | joined | none |
| 3 cells, 55 | 113, 82, 65, 17 | 121, 115, 95, 20 | 136 | joined | the crests; Thousand Needles mesa piece (448 coarse cells behind 4 cells of 72 to 85 degrees) reached over ground without a zone |
| 3 cells, 60 | 122, 108, 82, 26 | 113, 149, 112, 37 | 141 | joined | the crests; Searing Gorge rim, the mountain over Ironforge, the Loch Modan plateau, a Stranglethorn ledge and the Wetlands highland joined to their zone's main ground; Deadwind Pass - Stranglethorn Vale |
| 4 cells, 52 | 116, 69, 56, 13 | 117, 101, 81, 20 | 137 | joined | none |
| 4 cells, 55 | 113, 81, 64, 17 | 121, 116, 96, 20 | 138 | joined | the crests; the mountain over Ironforge joined to Dun Morogh; the mesa piece |
| 4 cells, 60 | 120, 119, 89, 30 | 111, 163, 118, 45 | 141 | joined | all of the above, the Stonetalon ledge, the Tanaris terrace, Dun Morogh - Searing Gorge, Feralas - Silithus |

In no setting is the Un'Goro crater floor joined to anything but Tanaris and Silithus, the Eastern Plaguelands wall pieces to the zone's ground, or Darkshore to Teldrassil. Dun Morogh - Wetlands (2 portals) and Feralas - Mulgore (1) touch in every setting, also without the rule; they are closed at run time as unlisted pairs. The two crest contacts exist only with runs of 2 or more cells at 55 degrees or more. At 52 degrees the Feralas cell passes by under half a degree, which a client patch could undo, so the limit is 55; a run of 1 cell at 55 is the smallest setting above that margin and breaks none of the barriers (`routeterrain_gaps_test.lua` pins Camp Mojache on the Feralas main region and every listed ledge, rim and closed pair). Against 3 cells it leaves two pieces behind soft lips unreached, the north edge of the Eastern Plaguelands (333 coarse cells, 3 cells of 50 to 53 degrees) and south-west Dun Morogh (295, 2 cells of 52 to 54 degrees); no sample point stands on either.
- Each cell's zone is the top of its area's `ParentAreaID` chain, mapped to the zone's uiMap through `UiMapAssignment` (0 when the area has no zone map). A cell is dropped when it lies more than 8% outside its own zone's map rectangle (`MAP_MARGIN`); a cell without a zone needs to lie inside some zone map of the continent. This removes terrain behind the map edges (the land west of the Burning Steppes, south of Silithus) that otherwise joined zones such as Burning Steppes and Westfall.
- A region is a 4-connected set of walkable cells with the same top area. A region under 1500 cells (about 26,000 square yards, `MIN_REGION`) is dropped, unless a hand link ends on it: the piece of 100 cells or more (`MIN_KEPT`) under a link end, or within 2 cells of it (`KEEP_REACH`), in the end's zone is kept as a region whatever its size (`regions.under`). A region lies inside one zone. Cells on a low bridge of `links.DECKS` (its straight line from end to end, one cell wide on both sides) count as walkable and dry before labelling. Fragments are never merged: cells of one zone that touch are already one region, so a fragment has no same-zone neighbour to join.
- Portals: every pair of side-by-side cells of two regions is a contact. Contacts within 4 cells of each other form one stretch (`STRETCH_GAP`); a stretch longer than 96 cells (400 yards, `MAX_STRETCH`) is cut into equal pieces along its main axis. One portal per piece, at the contact nearest its middle.
- Links snap each end to the nearest cell of a region of the end's zone within 60 cells (250 yards, `SNAP`). When the largest region of that zone within 120 cells (500 yards, `MAIN_SNAP`) has at least 4 times the cells of the nearest one (`MAIN_RATIO`), the end takes the nearest cell of that region instead, so a link does not end on a fragment beside a gate building; the run prints each end it moves. This moves the Dun Morogh ends of the South Gate Pass (link cost 133 to 280 yards) and the North Gate Pass (196 to 561 yards) from two fragments at the gate buildings (2130 and 2988 cells) to the zone's main region (131,268 cells), and no other end. A link is skipped when an end finds no region or both ends land in one region; an `exact` link whose two ends land in one region moves the end that has another region of its zone nearest to that region (`links.apart`, printed by the run). A link marked `exact` keeps the nearest region (the Deadwind Pass bridge, whose west end stands on a small region by design, and the Mount Hyjal ledge, whose two ends are 40 yards apart), and a `teleport` link costs its given yards instead of at least the straight line (the Rut'theran Village portal, 30).
- Distances: for each region, Dijkstra on the 4.17-yard grid with 8 neighbours (no corner cutting) from each portal side and link end to the others of that region. A step's length is flat (1 or 1.41 cells): the client's ground speed is the same on every walkable slope (the 1.12.1 movement code cited for the slope limit), so height adds nothing. A step costs its length times the mean pace of its two cells: 1 on land, 1.48 (`SWIM` in `grid.cpp`: running 7 yards a second, the client's `BASE_MOVEMENT_SPEED`, against swimming 4 13/18 = 4.7222, 67.46% of it, so 7 / 4.7222 = 1.482; Wowpedia "Speed", Warcraft Wiki "Template:Swimming speed") on a cell under more than 2 yards of water (`SWIM_DEPTH`; cmangos treats water as swimmable when it is deeper than the unit's radius, 1.5 yards by default, `TerrainInfo::IsSwimmable` in mangos-classic `src/game/Maps/GridMap.cpp`; 1.5 instead of 2 would add 2.0% and 1.6% swum cells, 3 would remove 2.6% and 3.1%, build 1.60.1.71542, 2026-12-19). Each value is that path in walking yards, raised to the straight line between the unrounded node points when shorter, then rounded up. The file stores the points rounded to whole yards, so against the stored points a value can fall short of the straight line by up to about 1.5 yards; the data test allows 2.
- Swim surcharge (`paths.surcharges`): for each side of a portal, the shortest 8-neighbour path on the fine grid from the portal's cell through swim cells of that side's region to its first cell that is not one, plus half a cell; 0.48 of that length (`SWIM_EXTRA`, the part of the 1.48 swim price a walked yard does not already pay) is the side's surcharge in yards. A portal is stored when its two sides add up to 5 yards or more (`MIN_SURCHARGE`). No link end stands in water (the run prints any that does), so links carry none.
- Coarse grid: 8 x 8 cells (33.3 yards). A coarse cell holds the region most of its 64 cells belong to when that region has at least 8 of them (`MIN_SHARE`), else 0.
- Swim mask: a coarse cell is wet when at least 32 of its 64 cells lie under more than 2 yards of water that is not lava (`WET_SHARE`), whether or not it has a region.

## Format

```lua
ns.Terrain[continentUiMapID] = {
    instance = 1, left = 17066.6667, top = 17066.6667, cell = 33.333333, rows = 896, cols = 784,
    zones = { zone, ... },                 -- zones[region] = zone uiMap id, 0 = none
    grid = { { region, count, region, count, ... }, ... },
    portals = { { a, b, x, y }, ... },
    links = { { a, b, x1, y1, x2, y2, cost, "name" }, ... },
    fixed = { { x, y, taxiNode }, ... },
    dist = { [region] = { { node, ... }, { d, ... } }, ... },
    swim = { [portal] = { yardsA, yardsB }, ... },
    wet = { { dry, wet, dry, wet, ... }, ... },
    road = { { plain, road, plain, road, ... }, ... },
    fine = { per = 4, runs = { "...", ... }, bits = { "...", ... } },
}
```

- Points are HBD world coordinates, as in `Data/TaxiPaths.lua`: x is the game's world Y and y its world X (what `HBD:GetWorldCoordinatesFromZone` returns), in yards, on map `instance`.
- Regions are numbered from 1 per continent. `grid[row + 1]` is one row of run-length pairs from column 0; the counts of a row add up to `cols`. A point's cell is `col = floor((left - x) / cell)`, `row = floor((top - y) / cell)`, both 0-based; region 0 means no region.
- `portals[i]`: regions `a` and `b` and the point between the two touching cells.
- `links[i]`: end 1 at `x1, y1` in region `a`, end 2 at `x2, y2` in region `b` (the snapped cells), `cost` in yards (the straight line between the ends; `links.py` can raise it), and the name from `Data/ZoneGates.lua`.
- `swim[i]`: the extra walking yards the water at portal `i` costs on the side of its region `a` and of its region `b`; portals with under 5 yards in all are left out.
- `wet[row + 1]`: alternating run lengths from column 0, starting with a dry run (0 when the row starts wet) and ending with a wet one; the dry rest of the row is left out. Regions fit one byte (at most 255 a continent), which the runtime's decoded rows rely on.
- `road[row + 1]`: the same run lengths for road cells: starting with a plain run (0 when the row starts on a road), ending with a road one, `{}` for a row without. A road cell always has a region. Read by `RG.Road(c, row, col)` and `RG.Roads(c, r0, c0, r1, c1)`, for the drawn line only.
- `fixed[k]`: a place most routes pass (`scripts/terrain/fixed.py`): the taxi nodes named in `Data/TaxiPaths.lua` at their `TaxiNodes` position (`taxiNode` = the node id), then the docks of `ns.Transports` and the landings of `Data/Teleports.lua` (`taxiNode` 0), 54 on each continent.
- `dist[region]`: present for every region with two or more nodes. A node is a portal index (positive, up to the portal count), a fixed point (the portal count plus its index in `fixed`; it belongs to the region of the nearest region cell within 8 cells) or a link index (negative; its end in this region). The distances are the upper triangle in row order: (1, 2), (1, 3), ..., (1, n), (2, 3), ...
- `field`: `block` (4: a field block is 4 by 4 coarse cells, 133 yards), `unit` (3 yards) and, per region with a node, `{ first block row, first block column, { refs }, { block runs per row }, text, text, ... }`: one text per ref, in the order of the refs (the same node numbers as in `dist`). The block runs of a row are `first column, length` pairs relative to the first block column; a block is listed when it holds a cell of the region. A text has two characters per listed block, row by row: a base 90 number (the characters 35 to 126 without the backslash and the closing bracket, so the texts sit in `[[...]]` and the file stays ASCII) times `unit` = the mean fine-grid walking distance in yards from that node to the region's cells in the block. `paths.fields` writes them from one full flood per node (`grid field`).

- `fine`: the walkability mask the close-pair search reads (Close pairs, below). A fine cell is 2 by 2 grid cells (8.33 yards), open when 2 of the 4 are walkable; a coarse cell holds `per` by `per` fine cells, bit `row * per + column` of a 16-bit mask. Only coarse cells whose mask differs from what the coarse grid says (all open on a region, all closed off one) are stored. `runs[row + 1]`: alternating run lengths of coarse cells alike and unlike the coarse grid, from column 0, starting alike; one base-90 digit under 89, else the digit 89 and two digits. `bits[row + 1]`: the unlike cells' masks in order, two masks in five digits (first + second x 65536), a last single one in three. The digits are the field's (characters 35 to 126 without the backslash and the closing bracket), so every generated text is a level-1 long string (`[=[...]=]`): the digit set holds `[`, and `[[` inside a level-0 long string does not load in Lua 5.1.

Counts for build 1.60.1.71346 (747 KiB in all: 253 KiB the fine mask (70,366 coarse cells in 56 thousand runs), 234 KiB the distance fields (240 on Kalimdor, 284 in the Eastern Kingdoms), 34 KiB the swim mask and 4 KiB the fixed points and their distances; 8 portals on Kalimdor and 35 in the Eastern Kingdoms carry a swim surcharge):

| Continent | Tiles | Walkable | Regions | Portals | Links | Distances |
| --- | --- | --- | --- | --- | --- | --- |
| Kalimdor | 988 | 38% | 122 | 67 | 27 | 648 |
| Eastern Kingdoms | 736 | 37% | 117 | 103 | 13 | 1006 |

## Hand links

Seeded from the `Data/ZoneGates.lua` crossings the terrain cannot see: for each crossing, both its sides (the point in `Data/ZoneGates.lua` and the other side listed in `docs/zone-gates.md`) were snapped to regions, and a link was added when no portal joins those two regions near the crossing. The ends and sources are those of `docs/zone-gates.md` (CF = Carbonite-Forever `ZoneConnections.lua`, line). TA = the client's `TransportAnimation` table (Lifts, below).

| Link | Kind | Ends | Source | Why the terrain misses it |
| --- | --- | --- | --- | --- |
| Talondeep Path | tunnel | Ashenvale 42.34, 70.96 - Stonetalon Mountains 78.21, 42.94 | CF 7 | Tunnel through the mountain |
| Azshara road | road | Ashenvale 94.56, 47.6 - Azshara 10.72, 75.27 | CF 9 | The regions on its two sides share no portal |
| Timbermaw Hold tunnel | tunnel | Felwood 64.97, 8.36 - Moonglade 35.77, 72.2 | CF 11 | Furbolg tunnel |
| Timbermaw Hold tunnel | tunnel | Felwood 64.97, 8.36 - Winterspring 27.96, 34.56 | CF 12 | Furbolg tunnel |
| Timbermaw Hold tunnel | tunnel | Moonglade 35.77, 72.2 - Winterspring 27.96, 34.56 | CF 61 | Furbolg tunnel |
| Darkwhisper Gorge cave (six) | tunnel | Winterspring 61.30, 80.15 - 61.30, 81.82; 57.83, 80.85 - 58.48, 82.35; 59.18, 83.85 - 59.07, 85.61; 55.90, 81.12 - 55.90, 82.70; 55.13, 83.93 - 54.20, 84.55; 53.00, 86.60 - 52.50, 88.10 | model placement md_cavetunnel01.wmo (placed at Winterspring 61.2, 82.1; 58.4, 82.6; 59.1, 83.6; 55.7, 83.0; 55.2, 84.2; 53.1, 86.3); HY for the way (south from Everlook into the gorge, west along it) | The gorge floor is five pieces (38 to 65 coarse cells, one of them under `MIN_REGION` and kept by its links) parted by rock the cave models pass through. Each end is the walkable cell next to the model's gap; the costs are 73 to 85 yards. The last cave leads to the piece Earthcaller Franzahl stands on. `models.py` (build 1.60.1.71542, 2026-12-19) finds in each cave one collision floor with exactly two ground contacts, on exactly the two regions its link joins, floor within 4 yards of the ground at both mouths, 65 to 81 yards apart; the painted road reaches 13 of the 14 cave and tunnel link ends within 25 yards (the 14th ends at Earthcaller Franzahl's dead end, 101 yards) |
| Darkwhisper Gorge tunnel | tunnel | Winterspring 51.27, 84.18 - Mount Hyjal 85.85, 73.81 (Winterspring 50.53, 83.19) | HY (`docs/zone-gates.md`) for the place; both mouths from the collision floor of md_cavetunnel01.wmo (placed at Winterspring 50.3, 83.1), as `scripts/terrain/models.py` prints them | The tunnel at the gorge's south-west tip is a building. Its floor meets the ground at both mouths (height 942 against ground 939 and 944), 71 yards apart in a line, 12 cells along the floor; the Hyjal mouth lies 1.2% of the Hyjal map from the sourced exit 84.7, 73.3. Until the caves were linked this link ran from the gorge mouth on Winterspring's main region with an estimated 1265 yards for the gorge floor |
| Spirit Rise bridge, Elder Rise bridge, Hunter Rise bridge | bridge | Thunder Bluff 31.7, 31.4 - 38.1, 35.6; 69.3, 33.8 - 62.9, 42.2; 58.9, 73.4 - 58.9, 65.6 | model placements shamanmesa.wmo, druidmesab.wmo, warriormesab.wmo (the rope bridges are part of the rise models; no bridge is placed on its own) | The three outer rises are pieces of 765 to 1099 cells, kept by these links; each end is the cell of the rise and of the central rise nearest the other across the gap (73, 89 and 55 yards) |
| Mount Hyjal ledge | path | Mount Hyjal 36.5, 76.8 - Mount Hyjal 37.5, 76.8 | HY (RaidDex) for the road; position from the grid | Mount Hyjal is two regions, a southern strip (605 coarse cells: the tunnel exit at about 87, 74, Bluebell at 55.1, 82.5, the hermit Ketharas at 73.3, 81.9) and the rest (1263: Fayran Elthas, the innkeeper at the Summit of Eternity 70.9, 51.6, the Hyjal Summit entrance, Barkskin Burrow with Brerufa at 20.6, 71.7 and its quartermaster at about 21.0, 78.6). RaidDex: "The road to the summit runs in a loop: from the foothills west through Felblood Scar, then north past Mourning's Rest and east over Dae'gun." The two regions come within 8 cells of each other in one place only, in the west, where a single cell of 62 degrees, 9 yards high, parts them; the link stands there. The painted road (`alphahyjalroad`, Roads below) runs through it: one end lies on a road cell, the other 12 yards from one, and the road continues on both sides (build 1.60.1.71542, 2026-12-19). Bluebell to the Hyjal Summit entrance is 452 s over it against 309 s in a straight line |
| Orgrimmar front gate | gate | Durotar 45.54, 12.28 - Orgrimmar 52.49, 84.4 | CF 13 | Gate building; the regions on its two sides share no portal |
| Orgrimmar west gate | gate | Orgrimmar 18, 60.43 - The Barrens 63.88, 0 | CF 47 | The two zones share no portal once fragments under 1500 cells are dropped (they touched through such a fragment) |
| Great Lift | lift | The Barrens 44.03, 92.96 - Thousand Needles 31.94, 23.91 | CF 54 for the crossing; both ends at the lift cars (LP); ride from TA | Lift down the cliff. Cost 166 yards: the line (43) plus the ride (123) |
| Thunder Bluff south lift | lift | Thunder Bluff 35.13, 62.27 - Mulgore 37.24, 38.13 | CF 64 for the crossing; both ends at the lift cars (LP); ride from TA | Lift up the mesa, from the mesa top to the ground at the foot of the shaft, which counts as Mulgore (`links.GRAFTS`, Lifts below). Cost 165 yards: line 42 plus ride 123 |
| Thunder Bluff north lift | lift | Thunder Bluff 54.29, 33.53 - Mulgore 40.92, 31.68 | CF 66 for the crossing; both ends at the lift cars (LP); ride from TA | Lift up the mesa, as the south one. Cost 174 yards: line 51 plus ride 123 |
| Freewind Post lift | lift | Thousand Needles 46.26, 49.93 - 46.73, 48.27 | LP (both cars; the same game object entries as the Great Lift) | Freewind Post's mesa top is a piece of 463 cells, under `MIN_REGION` and kept by this link; nothing else joins it to the valley floor. Cost 178 yards: line 55 plus ride 123 |
| Rut'theran Village portal | teleport | Teldrassil 55.9, 89.3 - Darnassus 29.1, 41.2 | RV | Teleporter between the village at the foot of the tree and the city; without it the village, its flight master and its dock stood on ground nothing reaches. Both ends snapped 1 to 2 yards |
| Faldir's Cove tunnel | tunnel | Arathi Highlands 21.50, 75.14 - 21.94, 79.40 | FC for the place; both mouths from the collision floor of md_cavetunnel01.wmo (placed at Arathi Highlands 21.9, 79.6) | The hidden tunnel from south-east of Stromgarde's walls down to the cove is a building model. Its floor meets the cove's ground at 21.94, 79.40 (height 45) and, 96 yards along the floor, the ground of a hollow at 21.50, 75.14 (height 46, ground 47): the sourced mouths are 22, 76 and 22, 80. The hollow is a strip of 525 cells (kept by its links) that runs north-east to the Stromgarde plain |
| Faldir's Cove path | path | Arathi Highlands 25.17, 69.01 - 25.29, 68.84 | FC for the way; point from the grid | The hollow's strip and Arathi's main region touch corner to corner here (two cells of 26 and 33 degrees, heights 43 and 44), which the labelling does not join. Until the tunnel's mouth was read from the model its mainland end had been moved 120 yards onto the plain; the cove to Refuge Pointe is 264 s now against 289 s |
| Thandol Span | bridge | Arathi Highlands 45.45, 89.06 - Wetlands 51.06, 11.95 | CF 5 | Bridge over the channel |
| Blackrock Mountain | tunnel | Searing Gorge 34.81, 83.74 - Burning Steppes 31.83, 50.44 | CF 29 | Through the mountain's building model; the nearest portal of the two zones is 895 yards away |
| South Gate Pass | gate | Loch Modan 19.61, 62.81 - Dun Morogh 86.13, 51.16 | CF 32 | Gate building |
| North Gate Pass | gate | Loch Modan 19.23, 17.21 - Dun Morogh 84.37, 31.09 | CF 33 | Gate building |
| Dun Algaz | tunnel | Loch Modan 25.57, 10.47 - Wetlands 53.97, 70.33 | CF 35 | Tunnels; the nearest portal of the two zones is 1072 yards away |
| Duskwood bridge | bridge | Stranglethorn Vale 40.81, 4.19 - Duskwood 44.5, 87.51 | CF 15 | Bridge; the nearest portal of the two zones is 651 yards away |
| Deadwind Pass bridge | bridge | Deadwind Pass 42.25, 34.86 - 43.31, 33.99 | TG for the road; both ends from the collision mesh of deadwindrockbridge.m2 (placed at Deadwind Pass 42.60, 34.47, scale 1.86) | The road east through the pass crosses a natural stone bridge (TG), a doodad the height grid cannot show. Its deck (height 104) meets the ground on both sides (101 and 103), 30 yards apart across the gap. Without it Darkshire to Nethergarde Keep went round by Redridge (933 s; 409 s with the link, 440 s with the zone gates alone). Before the model was read the ends were estimated from the grid at 42.0, 35.0 and 44.5, 34.5 (408 s) |
| Plaguelands path | path | The Hinterlands 24.94, 45.71 - Western Plaguelands 65.48, 88.64 | CF 40 | The regions on its two sides share no portal |
| North Gate Outpost tunnel | tunnel | Dun Morogh 80.71, 41.75 - 82.15, 39.47 | model placement smalltunnel_snow.wmo (placed at Dun Morogh 83.0, 40.3) | The valley of North Gate Outpost (2988 cells; the tower dwarven_snowtower.wmo at 84.3, 40.9) is reached from Dun Morogh's main region through this tunnel only; 104 yards. No quest spawn, taxi node or portal stands in the valley; the North Gate Pass link keeps its end on the main region |
| Coldridge Pass | tunnel | Dun Morogh 33.97, 70.96 - 35.43, 66.12 | CP; both mouths from the collision floor of anvilmarpass.wmo (placed at Dun Morogh 34.0, 72.4) | Coldridge Valley (15,496 cells, heights 375 to 534, with Anvilmar, a spirit healer at 30.0, 69.5 and the shaman stone at 24.7, 61.9) is reached from Dun Morogh's main region through this tunnel; 41 cells along its floor, 175 yards in a line. It was the "south-west Dun Morogh" piece listed as unproven. Kharanos to the valley's spirit healer is 170 s (461 s on the old estimate) |
| Drygulch Ravine cave | tunnel | Durotar 51.97, 27.47 - 53.60, 27.65 | DR; both mouths from the collision floor of md_warmcavetunnel01.wmo (placed at Durotar 51.9, 27.4) | The cave from Razorwind Canyon is the only walk into Drygulch Ravine (DR). Its far mouth opens on a piece of 1206 cells (height 11, kept by the link) that holds Dustwind harpies and Burning Blade spawns of QuestieDB. Razor Hill to the ravine at 54.0, 23.6 is 143 s (113 s on the old estimate, a straight line) |
| Ravencrest Monument bridge (three) | bridge | Azshara 62.37, 81.97 - 63.55, 81.60; 65.12, 82.45 - 66.32, 82.79; 65.07, 87.68 - 66.07, 87.77 | RM; ends from the collision floor of feralasstonebridge01.wmo (placed at Azshara 62.90, 81.80; 65.72, 82.54; 65.59, 87.81) | The monument's ground (5669 cells with Elder Skygleam at 72.6, 85.2) is reached "over a bridge" only (RM). The first bridge leads from the mainland cliff to a plateau of 1029 cells (kept by its links), the second from the plateau to the monument's ground, the third from that ground back to a mainland cliff; each deck (heights 96 to 111) meets the ground at both ends within 4 yards. An earlier pass rejected them as arches over walked ground: the judge had compared the cliff tops with the beach 85 yards below them |
| Twilight Grove path | path | Duskwood 45.60, 50.58 - 46.22, 54.05 | TW for the way (a winding path up from the south); points from the grid | The grove (3198 cells with the Emerald Dream portal's dragons and Field Captain Palandar) and Duskwood's main region are parted at its south mouth by two cells of 55 degrees: a path narrower than a cell. The link joins the grove's last cell and the main region's first, 72 yards. Darkshire to the grove is 169 s (119 s on the old estimate, a straight line over the ridge) |

Sources of the links that belong to no `Data/ZoneGates.lua` crossing:

- **RV**: wowcalc.net TBC Teldrassil map table (Teldrassil 55.9, 89.3) and Classic Darnassus map table (Darnassus 29.1, 41.2); the Izoate WoW Forever travel guide gives the same Teldrassil point, Wowpedia "Darnassus" rounds the city end to 30, 41.
- **FC**: Wowpedia / Warcraft Wiki "Faldir's Cove" and the classic-wow-archive page of the same name: the hidden tunnel of the pre-Cataclysm world, mainland mouth at Arathi 22, 76, cove mouth at 22, 80.
- **CP**: Joana's Classic guide (https://www.joanasworld.com/alliance-1-12-dun-morogh.php) and the WoWWiki archive "Powerlevel Coldridge Valley" put the valley mouth of the Coldridge Pass tunnel at Dun Morogh 34, 71 and 33.4, 71.9; the model's mouth is 33.97, 70.96.
- **DR**: Wowpedia "Drygulch Ravine" (https://wowpedia.fandom.com/wiki/Drygulch_Ravine): the only walk-in access is a small cave at Durotar 52.3, 27.3, reached from Razorwind Canyon; the model's canyon mouth is 51.97, 27.47.
- **RM**: Wowpedia "Ravencrest Monument" (https://wowpedia.fandom.com/wiki/Ravencrest_Monument): no way in from the sea, only overland from the interior over a bridge.
- **TW**: WoWWiki archive "Twilight Grove" (https://wowwiki-archive.fandom.com/wiki/Twilight_Grove): from the road fork at Duskwood 47.4, 65.5 a winding path climbs into the grove.
- **TG**: thegamer.com "World Of Warcraft: Season Of Discovery - How To Get To The Sunken Temple" (https://www.thegamer.com/world-of-warcraft-wow-season-of-discovery-sunken-temple-location-directions/): through Deadwind Pass "You will cross a natural stone bridge, and on the other side, the road will continue into the Swamp of Sorrows." The wiki pages on Deadwind Pass, Deadman's Crossing and Deadwind Ravine name no bridge on the through-road, so the position came from the grid until the doodad `deadwindrockbridge.m2` was found at the spot; its collision mesh gives the ends now.
- **HY**: in `docs/zone-gates.md`.
- **position from the grid**: the Mount Hyjal ledge has a source for the direction of the road (HY, RaidDex) and takes its point from the height grid; so do the Faldir's Cove path and the Twilight Grove path, whose way is sourced.
- **model placement**: the link's ends are the walkable cells on the two sides of a placed model's gap, as `scripts/terrain/buildings.py` prints them (`links.model`); the file name is the model's in the community listfile. The placement proves the building, not that it can be walked through. For the links whose row says "from the collision floor" (or mesh), `scripts/terrain/models.py` went further: it places the model's own collision triangles with the placement's rotation and scale and follows the ones under the walkable slope from the ground on one side to the ground on the other, so those ends are where the floor or deck meets the terrain within 4 yards of height, and the model is open between them. None was checked in game.

Low bridges inside one region (`links.DECKS`, marked walkable before labelling instead of linked): the Stranglethorn chasm bridge (stranglechasmbridge.m2, Stranglethorn Vale 27.26, 58.86 - 27.59, 58.67; the two sides were 1127 yards apart on the grid and are 24 with it) and the Arathi brick bridge (redridgebridgebrick01.m2, Arathi Highlands 22.97, 56.86 - 22.74, 56.51; 45 yards, 12 with it). Regions, portals and every pinned barrier are unchanged by them. Five more were marked once `scripts/terrain/models.py` could follow a model's own deck or floor from ground to ground (each meets the ground at both ends within 5 yards of height, and nothing is walked under it but water):

| Deck | Ends | What the model shows |
| --- | --- | --- |
| stranglechasmbridge.m2, Stranglethorn Vale (the Savage Coast south of the first one, by the Bloodsail camp) | 27.39, 68.47 - 27.12, 68.04 | Deck at height 0 over a creek mouth (bed -8 to -15), ground -3 and -5 at its ends, 25 yards |
| ropebridge.wmo, Arathi Highlands (east of the Thandol Span, to the Dark Iron camp with the Cache of Explosives) | 46.58, 88.23 - 47.88, 88.00 | Deck at 73 over the chasm, ground 76 and 79, 47 yards; 18 s across against 23 s around |
| darkshorebridge03.wmo and darkshorebridge01.wmo, Darkshore (the road north of Auberdine) | 38.45, 42.51 - 38.33, 42.21; 37.44, 42.89 - 37.45, 42.51 | Decks at 5 to 11 over a stream (bed -4), 15 and 17 yards |

Not linked, because the zone has no terrain of its own at the crossing:

- Ironforge gate and Undercity lifts: the cities are building models inside the mountain and under the ruins; their area ids never appear on the ground tiles, so Ironforge and Undercity have no region.
- Stormwind gate: the city stands on building models. Its two terrain regions are harbour and park ground with no portal to Elwynn Forest.

The runtime keeps stops in these three cities on the zone rules and their gates (Cities, below), since the grid has no region for them, or only regions nothing reaches.

The kinds come from the crossing descriptions in `docs/zone-gates.md`; the last column is what the terrain data shows, not checked in game. Its distances were measured again on the current data (from a link's ends to the nearest portal joining the same two zones). Two links of the first list turned out to be doubles and were removed: since the flat-cell fix a portal joins the same two regions 4 yards from the Burning Steppes pass link (Redridge Mountains - Burning Steppes, CF 24) and 36 yards from the Badlands pass link (Searing Gorge - Badlands, CF 30), so those crossings are terrain portals now. The Thandol Span keeps its link: the pair's nearest portal, 140 yards off, is closed at run time.

### Lifts

A lift is a moving game object; its motion is in the client's `TransportAnimation` table (wago.tools DB2 CSV, build 1.60.1.71346): keyframes `TimeIndex` (ms) and position per `TransportID`, which is the game object entry. A ride is priced as the expected wait for a car plus the travel, for a traveller who arrives at a random moment: half the time between two departures from that landing, plus the one-way travel time, times the run speed of 7 yards a second.

| Lift | Game object entries | Cycle | One way | Wait at a landing | Cars | Departure every | Expected ride | Yards |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Undercity (three) | 20649, 20652, 20655 | 16.667 s | 3.5 s up, 3.333 s down, 96.5 yards | 4.833 s at the top, 5.0 s at the bottom | 1 | 16.667 s | 8.33 + 3.42 = 11.75 s | 82 |
| Thunder Bluff (two) | 4170 to 4173, 47296, 47297 | 30 s | 10 s, 61 and 71 yards | 5 s | 2, half a cycle apart | 15 s | 7.5 + 10 = 17.5 s | 123 |
| Great Lift | 11898, 11899 | 30 s | 10 s, 129 yards | 5 s | 2, half a cycle apart | 15 s | 7.5 + 10 = 17.5 s | 123 |

The cycle runs on its own: cmangos sets an elevator's progress from map time modulo the animation's total time (`ElevatorTransport::Update`, mangos-classic `src/game/Entities/Transports.cpp`), and TrinityCore 3.3.5 advances `PathProgress` on every update while the object is ready (`GameObject.cpp`, `GAMEOBJECT_TYPE_TRANSPORT`); neither waits for a passenger, and the car stands level with its landing, so departures are periodic and an arrival at a random moment waits half the interval on average. The 2006 server data has no door object within 80 yards of any lift link (2026-12-19). The three terrain lift links cost their straight line plus that ride (`links.RIDE` 123). Their ends are the lift cars themselves. The client has the cars' motion but not where they stand (a transport's keyframes are relative to its spawn, and the spawn is server data), so the positions come from the `gameobject` table of the cmangos classic-db dump (`Full_DB/ClassicDB_1_12_1_z2815.sql.gz`, source key LP in `docs/zone-gates.md`), map 1, as server x, y, height (our world point is server y, x):

| Lift | Entry | Server x, y, height |
| --- | --- | --- |
| Thunder Bluff south | 4170, 4171 | -1286.24, 189.72, 130.08 and -1308.38, 185.29, 68.59 |
| Thunder Bluff north | 47296, 47297 | -1028.04, -28.36, 69.02 and -1037.27, -49.24, 140.5 |
| Great Lift | 11898, 11899 | -4665.43, -1827.67, 85.4 and -4670.77, -1849.61, -44.14 |

The height differences (61.5, 71.5 and 129.5 yards) are the travel the keyframes give (61, 71, 129), which ties the two sources together. A second 11898, 11899 pair of that table is the Freewind Post lift (top car at server -5399.19, -2504.62, 89.0, bottom at -5382.5, -2489.42, -40.5: the same 129.5 yards), linked too. Each link end is walkable ground by the car: within 25 yards of the lower car, and on top within 55 (40 and 52 yards at Thunder Bluff, the nearest cells of the mesa top, and 50 at Freewind Post, whose top car hangs outside the mesa wall). The Undercity's lifts are edges of the city floor (Cities, below).

The ground at the foot of both Thunder Bluff shafts carries Thunder Bluff's area id: a ring of 3852 cells round the mesa that touched Mulgore's ground only along stretches of zone border, each with one portal at its middle, the south one 82 yards past the shaft. A walk from Mulgore to the south lift went to that portal and back, 23 s too long. That ring now counts as Mulgore (`links.GRAFTS`: the piece under a listed point takes the area of the other zone's ground it touches before the regions are labelled), so it is part of Mulgore's main region, its 5 portals are gone, and the two lift links are the zone crossing themselves: from Mulgore's ground at the car to the mesa top. A stop on that ring is a Mulgore stop for the planner whatever the client's map says. The Great Lift's link was a zone crossing already. Times through the lifts (`routecities_test.lua` and `routeterrain_models_test.lua` pin the last column):

| Walk | Ride free, s | Ride counted, ends at the crossing points, s | Ends at the cars, s | Foot ground as Mulgore (now), s |
| --- | --- | --- | --- | --- |
| Bloodhoof Village (Mulgore 47, 58) to Thunder Bluff 45, 60, south lift | 168 | 185 | 221 | 194 |
| Mulgore 40, 25 to Thunder Bluff 50, 35, north lift | 55 | 73 | 78 | 78 |
| The Barrens 44.5, 85 to Thousand Needles 33, 30, Great Lift | 116 | 133 | 134 | 134 |
| Brill (Tirisfal 61, 52) to the Trade Quarter (Undercity 66, 44) | 112 | 136 | 139 | 139 |
| Thousand Needles 33, 30 to Freewind Post's flight master (45.1, 49.2) | 130 (no lift, bound to the valley floor) | - | - | 169 |
| Thousand Needles 33, 30 to Cliffwatcher Longhorn (45.7, 50.7) | - | - | - | 167 |

Freewind Post: the mesa top was dropped as a piece under `MIN_REGION`, so its flight master and the 9 quest spawns QuestieDB has on it (Rau Cliffrunner, Jandia, Elu, Cliffwatcher Longhorn, Hagar Lightninghoof, Thalia Amberhide, Elder Skyseer, the Arnak Grimtotem wanted poster and a Lost Shipping Crate) were bound to the valley floor within 3 cells and came out a ride short. With the link the piece is region and the flight master a fixed point on it.

The Deeprun Tram (entries 176080 to 176085) is no link of this data and is not priced.

## Comparison with Data/ZoneGates.lua

Generated by `--report` for build 1.60.1.71346; the run for build 1.60.1.71542 (2026-12-21) gives the same matches and distances. "Nearest" is the closest portal or link joining the same two zones, measured from the crossing's point in `Data/ZoneGates.lua`.

64 of 70 crossings have a portal or link of the same zone pair within 300 yards: 46 by a terrain portal, 18 by a hand link.

| Crossing | Zones | Nearest | Yards |
| --- | --- | --- | --- |
| Darkshore road | Darkshore - Ashenvale | portal | 57 |
| Talondeep Path | Ashenvale - Stonetalon Mountains | link Talondeep Path | 3 |
| Felwood road | Ashenvale - Felwood | portal | 112 |
| Azshara road | Ashenvale - Azshara | link Azshara road | 1 |
| Mor'shan road | Ashenvale - The Barrens | portal | 61 |
| Timbermaw Hold tunnel | Felwood - Moonglade | link Timbermaw Hold tunnel | 2 |
| Timbermaw Hold tunnel | Felwood - Winterspring | link Timbermaw Hold tunnel | 2 |
| Timbermaw Hold tunnel | Moonglade - Winterspring | link Timbermaw Hold tunnel | 1 |
| Darkwhisper Gorge tunnel | Winterspring - Mount Hyjal | link Darkwhisper Gorge tunnel | 25 |
| Orgrimmar front gate | Durotar - Orgrimmar | link Orgrimmar front gate | 2 |
| Southfury River bridge | Durotar - The Barrens | portal | 163 |
| Orgrimmar west gate | Orgrimmar - The Barrens | link Orgrimmar west gate | 3 |
| Stonetalon road | The Barrens - Stonetalon Mountains | portal | 555 |
| Desolace road | Desolace - Stonetalon Mountains | portal | 86 |
| Mulgore north path | Stonetalon Mountains - Mulgore | portal | 256 |
| Mulgore west path | Desolace - Mulgore | portal | 46 |
| Feralas road | Desolace - Feralas | portal | 210 |
| Thalanaar road | Feralas - Thousand Needles | portal | 43 |
| Great Lift | The Barrens - Thousand Needles | link Great Lift | 78 |
| Shimmering Flats road | Tanaris - Thousand Needles | portal | 164 |
| Un'Goro ramp | Tanaris - Un'Goro Crater | portal | 263 |
| Silithus pass | Un'Goro Crater - Silithus | portal | 310 |
| Shady Rest road | Dustwallow Marsh - The Barrens | portal | 72 |
| Mulgore road | The Barrens - Mulgore | portal | 87 |
| Darnassus gate | Teldrassil - Darnassus | portal | 35 |
| Thunder Bluff south lift | Mulgore - Thunder Bluff | link Thunder Bluff south lift | 9 |
| Thunder Bluff north lift | Mulgore - Thunder Bluff | link Thunder Bluff north lift | 33 |
| Dustwallow south path | Dustwallow Marsh - Thousand Needles | portal | 0 |
| Dustwallow path west branch | Dustwallow Marsh - Thousand Needles | portal | 106 |
| Valley of Bones | Desolace - Shen'dralas | portal | 57 |
| Durotar coast swim | Azshara - Durotar | portal | 217 |
| Arathi Hillsbrad road | Arathi Highlands - Hillsbrad Foothills | portal | 129 |
| Thandol Span | Arathi Highlands - Wetlands | link Thandol Span | 2 |
| Westfall road | Westfall - Elwynn Forest | portal | 97 |
| Stormwind gate | Elwynn Forest - Stormwind City | none | - |
| Redridge road | Elwynn Forest - Redridge Mountains | portal | 37 |
| Three Corners road | Duskwood - Redridge Mountains | portal | 36 |
| Deadwind road | Duskwood - Deadwind Pass | portal | 40 |
| Swamp road | Deadwind Pass - Swamp of Sorrows | portal | 43 |
| Blasted Lands pass | Blasted Lands - Swamp of Sorrows | portal | 25 |
| Burning Steppes pass | Redridge Mountains - Burning Steppes | portal | 5 |
| Riverglades west path | Redridge Mountains - Riverglades | portal | 14 |
| Riverglades east path | Redridge Mountains - Riverglades | portal | 13 |
| Riverglades path | Badlands - Riverglades | portal | 43 |
| Swamp of Sorrows path | Redridge Mountains - Swamp of Sorrows | portal | 29 |
| Blackrock Mountain | Searing Gorge - Burning Steppes | link Blackrock Mountain | 3 |
| Badlands pass | Searing Gorge - Badlands | portal | 34 |
| Badlands road | Loch Modan - Badlands | portal | 26 |
| South Gate Pass | Loch Modan - Dun Morogh | link South Gate Pass | 1 |
| North Gate Pass | Loch Modan - Dun Morogh | link North Gate Pass | 2 |
| Ironforge gate | Ironforge - Dun Morogh | none | - |
| Dun Algaz | Loch Modan - Wetlands | link Dun Algaz | 2 |
| Duskwood river swim | Elwynn Forest - Duskwood | portal | 26 |
| Westfall bridge | Duskwood - Westfall | portal | 155 |
| Duskwood bridge | Stranglethorn Vale - Duskwood | link Duskwood bridge | 2 |
| Tarren Mill road | Alterac Mountains - Hillsbrad Foothills | portal | 85 |
| Dalaran road | Alterac Mountains - Hillsbrad Foothills | portal | 41 |
| Hillsbrad gate | The Hinterlands - Hillsbrad Foothills | portal | 217 |
| Plaguelands path | The Hinterlands - Western Plaguelands | link Plaguelands path | 0 |
| Plaguelands road | Alterac Mountains - Western Plaguelands | portal | 49 |
| The Bulwark | Tirisfal Glades - Western Plaguelands | portal | 34 |
| Thondroril River road | Eastern Plaguelands - Western Plaguelands | portal | 80 |
| Silverpine Hillsbrad road | Silverpine Forest - Hillsbrad Foothills | portal | 32 |
| Tirisfal road | Silverpine Forest - Tirisfal Glades | portal | 52 |
| Undercity lifts | Undercity - Tirisfal Glades | none | - |
| Undercity sewer | Undercity - Tirisfal Glades | none | - |
| Wheeler's Grange swim | Riverglades - Swamp of Sorrows | portal | 127 |
| Lordamere Lake swim | Silverpine Forest - Alterac Mountains | portal | 1 |
| Lordaeron lake shore | Tirisfal Glades - Alterac Mountains | portal | 1 |
| Westfall coast swim | Westfall - Stranglethorn Vale | portal | 84 |

Zone pairs joined by the terrain that Data/ZoneGates.lua does not list:

- Dun Morogh - Wetlands (2 portals or links)
- Eastern Plaguelands - The Hinterlands (1 portals or links)
- Feralas - Mulgore (1 portals or links)

Zone pairs Data/ZoneGates.lua lists that the terrain does not join:

- Tirisfal Glades - Undercity
- Dun Morogh - Ironforge
- Elwynn Forest - Stormwind City

Reading the report:

- The 18 link matches are hand links themselves (four more links belong to no listed crossing: the Deadwind Pass bridge, the Mount Hyjal ledge, the Rut'theran Village portal, the Faldir's Cove tunnel and the Freewind Post lift, among others), so they only show that each link landed at its crossing (within 60 yards). The terrain alone matches 45 crossings within 300 yards; the two coast swims match by construction (their points are the landfalls of the swims through their portals, 217 and 84 yards from the portal). The four researched gates (the two Dustwallow path gates, Valley of Bones, Wheeler's Grange swim, Lordamere Lake swim) were placed on portals of the data before the flat-cell fix; their points are kept as sourced, and the portals now lie 0 to 127 yards from them.
- Stonetalon road (555 yards) and Silithus pass (310 yards) are the same crossings: the portal lies 6 and 112 yards from the line between the two side points of `docs/zone-gates.md`, whose Barrens and Un'Goro points sit deep inside the pass.
- Stormwind gate, Ironforge gate, Undercity lifts and Undercity sewer have no match: see the cities above.
- The zone pairs only the terrain has are ground the slope test accepts: mountain crests or edges under 50 degrees (Feralas - Mulgore, Dun Morogh - Wetlands, Eastern Plaguelands - The Hinterlands). Seven more pairs were on this list until they were researched and given a gate (Dustwallow Marsh - Thousand Needles, Desolace - Shen'dralas, Riverglades - Swamp of Sorrows, Alterac Mountains - Silverpine Forest, Alterac Mountains - Tirisfal Glades (walked by the user, 2026-12-21), and the coastal swims Stranglethorn Vale - Westfall and Azshara - Durotar, which got theirs once swims were priced). The others stay closed at run time. Darkshore - Teldrassil was on this list while the sea bed counted as ground; with the deep water rule the terrain no longer joins them. For Dun Morogh - Wetlands and Feralas - Mulgore only wall-jump or death-skip routes are documented, no walk. Three of the four pairs cannot matter to a route: Feralas - Mulgore joins regions 77 (289 coarse cells, a Feralas mountain top) and 75 (69, Mulgore), Eastern Plaguelands - The Hinterlands regions 22 (49) and 25 (141), Dun Morogh - Wetlands regions 49 (1050, the mountain over Ironforge) and 52 (48); each region has that one portal and no other portal or link, so each pair joins two dead crest pieces to each other only, and `models.py` finds no model within about 100 yards of any of their portals (build 1.60.1.71542, 2026-12-19). The fourth, Alterac Mountains - Tirisfal Glades (Tirisfal 66.0, 82.0), joins the two zones' main regions at the lake shore south of the Ruins of Lordaeron, with 28 and 34 yards of swim surcharge; the Undercity model's walls at walking height stand 40 to 80 yards north-west of it and nothing else with collision stands there, so the client does not block it, but no source names a walk; it stays closed. For Alterac Mountains - Tirisfal Glades, Eastern Plaguelands - The Hinterlands (one portal, new with the flat-cell fix) and the unzoned strip between Tanaris and Silithus no source was found. Riverglades - Burning Steppes stays one way, as in Carbonite. Burning Steppes - Elwynn Forest and Mulgore - Shen'dralas touched only while the step rule took runs of 3 cells (mountain-top fragments on both sides of a crest grew past 1500 cells); with its run of 1 cell the terrain no longer joins them.

## Runtime

`Features/TurnInRoute/RouteTerrain.lua` (`ns.RouteTerrain`, pure) puts the data into the planner's graph when the Turn-in Route option "Follow walkable terrain" (`terrainPaths`, default on) is on and the continent has terrain data. Off, or on a continent without data, the planner uses the zone gates alone, as before.

- Region of a point: `RT.Region(c, x, y, accept, reach)` reads the rows through `Features/TurnInRoute/RouteTerrainGrid.lua` (`ns.RouteTerrainGrid`, `RG`), which decodes a row of the grid or of the swim mask into a string the first time it is read and keeps it per terrain table (`RG.At`, `RG.Wet`, `RG.Cell`). `reach` replaces the 3 cells. A point on region 0 or off the grid takes the nearest region within 3 coarse cells (`RT.SNAP`, 100 yards, the same radius as the data test's Un'Goro lookup); farther away it has none. With `accept`, a function of the region id, only regions it accepts count, the one under the point included.
- Open and blocked crossings (`RT.Info(c, gates, points)`, cached per continent, gate table and gate points): a portal or link between two zones is open only when `Data/ZoneGates.lua` lists that zone pair. Of a listed pair's portals, one more than 1000 yards (`RT.GATE_RANGE`) from every gate of that pair is closed too; when that would leave the pair with no open portal or link, its nearest portal stays open. A pair with a gate marked `river = true` in `Data/ZoneGates.lua` (the whole border is a river that can be swum anywhere: Durotar - The Barrens and Elwynn Forest - Duskwood) keeps every portal. `points` are the gate vertices `RZ.GateVertices` builds through HBD at plan time; a pair none of whose gates resolves keeps all its portals. Links are never closed by range (each lies within 60 yards of its gate). Long swims: a portal whose two surcharges add up to more than 150 yards (`RT.LONG_SWIM`, over 300 yards of water) is closed when its zone pair has an open link, or has another open portal of at most 150 that is not farther from the pair's gates than every other, provided the regions stay joined without it: the candidates are taken shortest swim first and each is kept when it joins two regions nothing else joins yet. This closes the 3 swims across the channel beside the Thandol Span (411, 277 and 235 yards of surcharge; the third was the only way out of Faldir's Cove until its tunnel became a link) and the far Westfall coast swim (308), and keeps Azshara - Durotar (232, the pair's only portal) and the Wheeler's Grange swim (151, the nearest to its gate). A portal to a region without a zone (0) is open unless that region touches two zones whose pair is not listed; two regions without a zone never join. A region is live when it has an open portal or link.
- Vertices: `RT.Bind` gives each start, stop, taxi node, dock and landing on a live region `regions = { region }` (one on no region or on a region nothing reaches takes the nearest live region of its own zone within 8 coarse cells, `RT.REBIND`, 267 yards, when there is one) and that region's zone as its `zones`, and adds one vertex per open portal (`kind = "portal"`) and two per open link (`kind = "link"`). A bound taxi node (matched by its node id) and a bound vertex standing exactly on a dock or landing of `fixed` get `fixed` = that point's distance node, and `RT.Walk` between it and a portal, a link end or another fixed point of its region is the stored fine-grid distance instead of the line estimate; stops keep the line. `fixed` is not `node`: such a vertex stays a place no walk passes through. They are never stops or step ends: `G.Steps` merges the walks through them, as through gates. Only they and the gates are walked through: every ground edge into another vertex is `hold`, so `G.Dijkstra` never continues a walk through a stop, taxi node, dock or landing. A stored distance between two nodes therefore cannot be undercut by two straight lines through a stop of the region, and a vertex on the zone rules cannot join two regions of its zone.
- Ground edges (`RT.Walk`, passed to `G.GroundEdges`): a vertex and a node of its region cost the node's distance field read where the vertex stands, and two vertices of one region their line bounded by the fields (both under Distance fields below). Where the region or the node has no field they cost the straight line times `RT.DETOUR` (1.15, from the measurement below; the zone gates and the zone rules keep 1.3) plus 0.48 of the swum part of that line (`RG.Line`: the share of the line's coarse cells that are wet and belong to the region or to none, times its length, times `RG.SWIM_EXTRA` 0.48; the share is kept per cell pair, at most `RG.MAX_LINES` 20,000 of them); for a portal with a swim surcharge the larger of that and the surcharge of the portal's side in that region (`swim[i][1]` for its region `a`, `[2]` for `b`) counts, never both, since they price the same water; two nodes of one region cost the stored distance, with no detour and no surcharge, since its grid path already prices the water; a link's two ends cost the link's `cost`; vertices of different regions have no direct edge.
- A vertex without a region keeps the zone rules: free when it has no zone or an ungated one, else linked to the vertices that share its zone, where a bound vertex counts as being in its region's zone. This covers a point on unknown ground, a point on a region nothing reaches with no live ground of its zone within `RT.REBIND` (69 of Kalimdor's 113 regions and 72 of the Eastern Kingdoms' 121 are such regions, mostly fragments, plateaus and islands: live regions hold 90% and 88% of all region cells), and every vertex whose own zone is gated but has no live region: Stormwind City, Ironforge and Undercity.
- Zone gates: a gate of `Data/ZoneGates.lua` stays a vertex only when no open portal or link joins its two zones. With this data those are the Stormwind gate, the Ironforge gate, the Undercity lifts and the Undercity sewer. A kept gate is bound to the nearest live region of one of its two zones within 3 coarse cells (`RT.BindGate`, through `RT.Region` with `accept`, so dead ground or another zone's region under the gate point does not stop it), and then links to that region and to the vertices on the zone rules only: the Stormwind gate, on Elwynn Forest's region, the Ironforge gate, on Dun Morogh's main region, and the Undercity lifts and sewer, on Tirisfal Glades' region. A gate with no such region stays on the zone rules and links to every vertex of its zones (none today).
- No stop is cut off: a stop that cannot be reached under these rules is released (region and zones dropped) and planned as a free walk, as with gate data gaps before.

Counts for build 1.60.1.71346 with the current `Data/ZoneGates.lua` (pinned by `routeterrain_plan_test.lua`; `routeterrain_limits_test.lua` pins the Searing Gorge walk, the Undercity lifts, the swim prices and the deep sea, `routeterrain_gaps_test.lua` the rebinding, the two new links, the lava cell and the long swims):

| Continent | Portals open | Portals blocked | Links open | Live regions |
| --- | --- | --- | --- | --- |
| Kalimdor | 58 | 14 | 22 of 22 | 51 of 120 |
| Eastern Kingdoms | 84 | 19 | 12 of 12 | 50 of 116 |

Blocked because the pair is not listed, on Kalimdor (5): Feralas - Mulgore (1) and 4 portals of ground without a zone beside Silithus and Tanaris (a pair the gates do not list). In the Eastern Kingdoms (6): Dun Morogh - Wetlands (2), Eastern Plaguelands - The Hinterlands (1) and 3 portals between two regions without a zone. The other blocked portals belong to listed pairs: 9 and 8 out of range of their gates, 4 long swims. Seven pairs the terrain joins were researched and added to `Data/ZoneGates.lua` with a gate at or near one of their portals (sources in `docs/zone-gates.md`): Dustwallow Marsh - Thousand Needles, Desolace - Shen'dralas, Riverglades - Swamp of Sorrows, Silverpine Forest - Alterac Mountains, Tirisfal Glades - Alterac Mountains, Azshara - Durotar and Westfall - Stranglethorn Vale.

Closed by the 1000-yard range, on Kalimdor (10): Thousand Needles - Tanaris (4 of 5, the south end of the Dustwallow path, see the limits), Mulgore - The Barrens (3 of 5), The Barrens - Stonetalon Mountains (1 of 2), Darkshore - Ashenvale (1 of 5), The Barrens - Dustwallow Marsh (1 of 3). In the Eastern Kingdoms (8): Loch Modan - Wetlands (all 3; the Dun Algaz link keeps the pair joined), Tirisfal Glades - Western Plaguelands (3 of 4), Arathi Highlands - Hillsbrad Foothills (1 of 4), Arathi Highlands - Wetlands (1 of 6). Closed as long swims, all in the Eastern Kingdoms (3): Arathi Highlands - Wetlands (2 of 6) and Westfall - Stranglethorn Vale (1 of 5). The river flag keeps every Durotar - The Barrens and Elwynn Forest - Duskwood portal open. Off the two river borders every open portal is within 1000 yards of a gate of its pair, or is the nearest one of a pair that would otherwise have none.

Before the distance fields, walks inside one region cost the straight line times 1.15 (`RT.DETOUR`), not a grid path; that estimate remains where no field applies. Measured on the coarse grid of the data before the flat-cell fix and the water rules (not measured again) for 19,844 same-region pairs over 100 yards (49 taxi nodes, 312 node ends and 24 random cells in each live region of 300 cells or more): the straight line leaves the region for 65% of the pairs, but the shortest 8-neighbour grid path inside the region is 1.08 times the line at the median (which includes up to 8% from the grid's own metric), 1.22 at the 90th percentile, 2.0 at the 99th and 7.6 at most. It exceeds 1.56 times the line (20% over the 1.3 estimate) for 2.4% of the pairs, alike for taxi nodes, nodes and samples and for short and long pairs, so no grid search was built. 1.15 lies between the grid median and its 90th percentile and just above the stored node distances' median of 1.10 times the line, so walks to a node and walks between nodes are on one scale. The coarse path between two nodes is 0.97 times their stored fine-grid distance at the median (0.87 to 1.01 for the middle 80%).

Measured again on the current grid with the swim mask (1792 same-region pairs over 100 yards, 10 points in each live region of 300 coarse cells or more; the path prices wet cells at 1.5): the coarse path is 0.92 times line x 1.15 plus half the swum line at the median, 0.87 at the 10th percentile, 1.10 at the 90th and 1.79 at the 99th; 5.9% of the pairs are more than 20% dearer than the model and 6.6% more than 15% cheaper. On dry lines the path is 1.08 times the line at the median and 1.35 at the 90th percentile, so 1.15 stays. How far the line leaves the region predicts the error only weakly (over 10 cells off: median 0.99, 16% over 1.2), and a penalty per cell off the region moved errors from one side to the other (the best one, the larger of 1.15 x line and line plus 0.3 x cells off, cut the pairs over 1.2 from 5.9% to 4.0% and raised those under 0.85 from 6.6% to 7.6%), so none was added. A bounded coarse search for lines more than 2 cells off the region (A* in the region, 4000 visits at most, cached per cell pair) was built and measured on 25-stop plans with every taxi node known: 346 searches and 1085 ms on Kalimdor, 150 and 280 ms in the Eastern Kingdoms for the first plan, and 337 and 154 ms for the next 25 stops with the cache warm, against 22 ms without it and a budget of about 20 ms. It was removed again. Storing the taxi nodes as distance nodes in the generator would give them fine-grid distances at no run-time cost; stops would stay on lines.

Walk times at 7 yards a second, before and after the flat-cell fix (the first two pinned by `routeterrain_limits_test.lua`):

| Walk | Before | After | Zone gates alone |
| --- | --- | --- | --- |
| Blackrock Mountain link to the Badlands pass, both ends in Searing Gorge | 913 s (released, around the rim) | 162 s | 183 s |
| Brill to the Undercity | 126 s | 112 s | 126 s |
| Flame Crest to Kargath | 713 s | 510 s | 450 s |
| Goldshire to Stormwind | 179 s | 179 s | 179 s |
| Kharanos to Ironforge | 166 s | 166 s | 166 s |

Where points stand (150: 74 taxi nodes, taken as the first point of a `Data/TaxiPaths.lua` path, 25 docks, 46 book spots and entrances of `Features/Books/Data/Books.lua` and the 5 points with coordinates in `Features/RepFinder/Data/`, two of them on the Mount Hyjal map and counted since that zone is listed; the Rep Finder's quest givers come from QuestieDB at run time and are not in the repository). Before this round (no step rule, no new links, no rebinding; 148 points then): 131 on their zone's main live region, 4 on another live region, 10 on a region nothing reaches, 3 on none. Now 137, 4, 6 and 3, and of the 9 off live ground 4 are rebound to their zone's main live region (the book spots at Loch Modan 77.4, 14.0 and Swamp of Sorrows 70, 51, 3.6 and 3.2 cells, and two points inside Blackrock Mountain on the Burning Steppes map, 5 and 7 cells), 3 are in Stormwind and Ironforge and keep the city rule, 1 is the Ironforge taxi node on the mountain above the city and 1 a point inside Blackrock Mountain with no Burning Steppes ground within 8 cells; these keep the zone rules. Rut'theran Village (taxi node and dock) became live through its portal link, the two Mount Hyjal taxi nodes through the Darkwhisper Gorge tunnel and the ledge link (Fayran Elthas on the zone's larger region, Bluebell on the southern strip), and east Feralas (3 taxi nodes) joined the zone's main region through the step rule.

Walk times of this round at 7 yards a second (pinned by `routeterrain_limits_test.lua` and `routeterrain_gaps_test.lua`):

| Walk | Before | After | Zone gates alone |
| --- | --- | --- | --- |
| Thelsamar to the Farstrider Lodge, across the Loch (356 of 1329 yards swum) | 218 s | 244 s | - |
| Lakeshire to the south shore of Lake Everstill (264 of 412 yards swum) | 68 s | 87 s | - |
| The Sepulcher to Alterac 30, 65 over Lordamere Lake | 295 s | 314 s | 330 s |
| Stranglethorn Vale 20, 15 to Sentinel Hill | 320 s | 331 s (by Duskwood) | 322 s |
| Orgrimmar gate to Azshara 45, 90 | 313 s | 345 s | 299 s |
| Darkshire to Nethergarde Keep | 933 s (round by Redridge) | 408 s (Deadwind Pass bridge) | 440 s |
| Rut'theran Village to Darnassus 40, 45 | released | 58 s (portal) | - |
| Everlook to Bluebell | free walk (zone not listed) | 633 s (Darkwhisper Gorge tunnel) | 620 s |
| Bluebell to the Hyjal Summit entrance | free walk (zone not listed) | 452 s (Mount Hyjal ledge) | 309 s |
| Faldir's Cove to Dun Modr | 255 s (swim) | 395 s (tunnel, then the Thandol Span) | 164 s |
| Faldir's Cove to Refuge Pointe | not measured | 278 s (tunnel) | 186 s |
| Refuge Pointe to Menethil Harbor, Stromgarde to Dun Modr, Hammerfall to the Greenwarden | 576, 227, 438 s (Thandol Span) | the same | 610, 257, 496 s |
| Flame Crest to Kargath | 510 s | 505 s | 450 s |

Flame Crest to Kargath is slower on terrain because the Blackrock Mountain link has two ends 678 yards apart (the Burning Steppes and the Searing Gorge entrance, as sourced) and the walk pays that length, while the zone gate is one point reached and left by straight lines; the rest of the two routes differs by 1%. All 202 pairs of taxi nodes on one continent under 2500 yards apart were walked both ways of counting: the terrain time is 0.88 times the gate time at the median (0.82 to 1.00 for the middle 80%). One pair was more than 25% slower, Darkshire to Nethergarde Keep, for lack of the Deadwind Pass bridge, now a link; one is more than 40% faster, taxi nodes 76 and 80 from Durotar into The Barrens (253 s against 448 s), which swims the Southfury River where the gate model walks to the bridge. With Mount Hyjal listed, 11 more pairs are over 25% slower on terrain, all with a Hyjal taxi node: the terrain walks the gorge, the tunnel and the ledge link, the gate model a straight line to the tunnel point. The fixed points change no walk between stops. With the same 202 pairs walked as taxi nodes (both ends a fixed point), 118 times change: 61 shorter (15% at most), 57 longer, 37 by more than 10% and 13 by more than 25% (the largest, Fayran Elthas to Bluebell, 329 s to 610 s, and two Kalimdor pairs at 1.6 to 2.0 times, where the ground path winds and the line times 1.15 was too short); the middle 80% of the terrain to gate ratio goes from 0.83 - 1.07 to 0.80 - 1.19.

Swims: the two coastal swims, measured on the fine grid from shore to shore through their portal before they got their gates ("Durotar coast swim", "Westfall coast swim", both at the landfall). Azshara - Durotar: 465 yards of water, 99 s at 4.7 yards a second (66 s if walked), landfalls at Azshara 44.9, 96.4 and Durotar 65.7, -6.7. Stranglethorn Vale - Westfall: 219 yards, 47 s, landfalls at Westfall 45.4, 97.4 and Stranglethorn Vale 12.9, 12.0; its second portal, 211 yards along the border and also open, crosses 610 yards, 130 s. The far portal is closed as a long swim now; the planned walks are in the table above.

The swim surcharge cannot count water twice: the water on one side of a portal is paid either by the edge from a stop, start, taxi node, dock or landing of that region to the portal (line plus that side's surcharge) or inside the stored distance from the portal to another node of that region, and a walk uses exactly one of the two on each side. A start - portal - stop walk pays both sides once; a walk through two portals pays the outer sides by surcharge and the water between them in the stored distance. Walk times before and after the surcharge, and with the zone gates alone, measured before the swum line was priced (the table above has the current times of four of them):

| Walk | Before | After | Zone gates alone |
| --- | --- | --- | --- |
| Stranglethorn Vale 20, 15 to Sentinel Hill | 305 s | 320 s | 322 s |
| Booty Bay to Sentinel Hill | 689 s | 705 s | 772 s |
| Orgrimmar gate to Azshara 45, 90 | 280 s | 313 s | 299 s |
| Westfall 30, 80 to Stranglethorn Vale 13, 25 | 185 s (long swim) | 209 s (short swim) | 229 s |
| Sen'jin Village to Ratchet | 230 s | 240 s | 504 s |
| Riverglades 52, 80 to Stonard (Wheeler's Grange border) | 300 s | 306 s | 373 s |
| The Sepulcher to Alterac 30, 65 (Lordamere Lake) | 292 s | 295 s | 330 s |
| Goldshire to Darkshire | 273 s | 276 s | 357 s |
| Sentinel Hill to Darkshire | 365 s | 365 s | 440 s |
| Refuge Pointe to Menethil Harbor (Thandol Span link) | 548 s | 548 s | 610 s |

Known limits of the runtime:

- Without a field a walk inside one region is the straight line times 1.15 plus 0.48 of its swum part: against the coarse grid path half the walks are under 0.92 times that, 1 in 10 is over 1.10 and about 2 in 100 are over 1.5 (around a cliff, a hole or a lake the line swims through although the shore is shorter). The line is sampled once per coarse cell, so water narrower than about 33 yards can be missed, and a line that leaves the region over dry ground is not corrected.
- A stop that only a walk across a zone-rule area could reach from the nodes of its region (two live regions joined by ground that is not live) is released and walked freely.
- Regions nothing reaches: 68 on Kalimdor (8547 coarse cells, 9% of all region cells) and 64 in the Eastern Kingdoms (8607, 11%); 57 and 50 of them are under 150 coarse cells. A stop on one is rebound when live ground of its zone lies within 8 cells, else it keeps the zone rules. The 25 of 150 cells or more, with the barrier to their zone's main region as the grid shows it (the fewest unwalkable cells any path has to cross, their slopes, and the heights; none has holes or the level-road-over-a-gap shape of a missing bridge):

| Zone | Coarse cells | Barrier | Verdict |
| --- | --- | --- | --- |
| Teldrassil (centre 60, 15 and 80, 55) | 1473, 269 | 42 to 48 cells of 58 to 87 degrees, 430 yards of height | Ground at the foot of the tree; real |
| Teldrassil (61, 32) | 171 | 5 cells of 60 to 74 degrees | Ledge above the main ground; real |
| Feralas (61, 19), (69, 27), (56, 32) | 154, 289, 374 | 1 to 3 cells of 58 to 89 degrees, up to 180 yards of height | Mountain tops; real |
| Thousand Needles (39, 57) | 448 | 4 cells of 72 to 85 degrees, 80 yards of height | A mesa; real |
| Un'Goro Crater (50, -4) | 211 | 9 cells of 58 to 86 degrees, 180 yards of height | The rim; real |
| Tanaris (18, 65) | 521 | 3 cells of 59 to 67 degrees, 5 to 14 yards up | A terrace on the west edge behind a soft lip. Nothing to route to: no QuestieDB quest spawn and no creature or game object of the 2006 world (LP) stands on it |
| Ground without a zone on Kalimdor (two regions) | 224, 213 | - | Behind the map edges |
| Eastern Plaguelands (6, -2), (5, 13) | 200, 171 | 1 to 2 cells of 86 to 89 degrees, 90 to 125 yards of height | Mountain wall; real |
| Eastern Plaguelands (28, -3) | 333 | 3 cells of 50 to 53 degrees, 12 yards of height | Ground beyond the map's north edge behind a soft lip. Nothing to route to (no quest spawn, no 2006 spawn) |
| Eastern Plaguelands (64, 80) | 204 | 3 cells of 68 to 73 degrees | Ledge; real |
| Western Plaguelands (45, 8) | 221 | 3 cells of 52 to 67 degrees, 30 to 100 yards of height | Mountain side; real |
| Arathi Highlands (81, 62) | 364 | 6 cells of 59 to 81 degrees | Plateau on the east coast; real |
| Wetlands (91, 57) | 801 | 7 cells of 53 to 76 degrees, 60 yards of height | The highland in the east. Nothing to route to (no quest spawn, no 2006 spawn) |
| Dun Morogh (65, 29) | 1050 | 3 cells of 57 to 63 degrees | The mountain over Ironforge; real |
| Loch Modan (75, 13) | 404 | 3 cells of 70 to 75 degrees, 30 yards of height | Plateau; real, the book spot on it is rebound |
| Searing Gorge (39, 13) | 258 | 3 cells of 52 to 72 degrees | The rim; real |
| Stormwind City (two regions) | 499, 203 | - | Park and harbour ground; the city rule |
| Stranglethorn Vale (60, 17), (57, 43) | 356, 313 | 1 to 4 cells of 62 to 78 degrees | Ledges; real |

- Faldir's Cove (Arathi Highlands 32, 82) is reached through its tunnel link; the mainland end stands 120 yards from the sourced mouth, on the nearest ground the grid has. The Rut'theran Village portal has sourced points.
- Lava is blocked only where it is `MH2O` liquid of a magma or lava type; ground under other water must still pass the slope test, so a steep lake bed splits a lake.
- The Dustwallow path is read off the terrain and the client's minimap (build 1.60.1.71542, 2026-12-19): the strip is a finished sand corridor on the minimap tiles, as KL describes it, and no model with collision stands on it (`models.py` over the whole strip); its south-west tip stands about 60 yards over the Shimmering Flats road, down 52 to 73 degrees with no model there, and neither the strip nor the Tanaris piece below its south portals holds a QuestieDB quest spawn. It is a strip along the east of Thousand Needles (454 coarse cells, Needles x 71 to 94, y 20 to 97). Its north end is the only portal to Dustwallow Marsh's main region (the "Dustwallow south path" gate); two portals lead west through a 62-cell Dustwallow fragment into the main region of Thousand Needles ("Dustwallow path west branch", 1217 and 1551 walking yards from the north end), which is the strip's only way into the rest of the Needles; and two portals at its south end lead into Tanaris. Those two have no gate and stay closed: the source also calls the path a shortcut to Tanaris, but they reach only a 66-cell strip in the north-east corner of Tanaris (Tanaris x 63 to 66, y 4 to 14) that no portal joins to the main region of Tanaris, and the terrain shows no descent from it. A walk from Dustwallow Marsh to Gadgetzan uses the path as far as the west branch and then the Shimmering Flats road.

### Distance fields

`Features/TurnInRoute/RouteTerrainField.lua` (`ns.RouteTerrainField`, `RF`, pure) reads `field`:

- `RF.Reach(c, region, x, y)` returns the walking yards from the point to every node of the region, in the order of the region's refs (nil without a field): the value of the point's block blended with its neighbours by the point's place between the four nearest block centres. A neighbour whose value differs from the point's own block by more than `RF.SPREAD` (2) blocks lies behind a wall and is left out. A point on no listed block takes the nearest listed block within `RF.REACH` (2) blocks, unblended. `RF.Index(c, region, ref)` is a node's place in that list, `RF.Size(c)` the block's side in yards, `RF.Apart(a, b)` the largest difference between two such lists.
- A vertex and a node (`RT.Walk`): the node's value at the vertex, at least the straight line. Within one block of the node (133 yards) the field is too coarse, so the line estimate caps it there.
- Two vertices: the larger of the straight line times `RT.FIELD_DETOUR` (1.08) plus the swum part, and `RF.Apart` of their two lists. Two points cannot be nearer to each other than their walks to one node differ, and the nodes of a region lie around its edge, so a wall between two stops shows as a large difference to the nodes on either side.
- `RT.Walk` keeps each vertex's list per region in a weak table, so a plan reads a field once per vertex.

Measured against the fine grid (the generator's own Dijkstra) for 600 quest starter and finisher places per continent from QuestieDB: 8865 walks from a stop to a node of its region and 17,263 between two stops of one region. A walk counts as off when the estimate differs from the fine-grid path by more than the share of that path (of 50 yards for a shorter one):

| Walk | Estimate | Off by over 10% | Off by over 20% | Under by over 20% | Mean error |
| --- | --- | --- | --- | --- | --- |
| stop to node | line x 1.15 | 33.2% | 11.2% | 9.9% | 10.6% |
| stop to node | field | 5.0% | 1.3% | 0.9% | 2.4% |
| stop to stop | line x 1.15 | 32.9% | 9.9% | 8.8% | 10.7% |
| stop to stop | fields | 13.3% | 5.2% | 4.1% | 6.4% |

What was tried first, on the same places (300 per continent):

| Approach | Stop to node off by 10% / 20% | Stop to stop off by 10% / 20% | Cost |
| --- | --- | --- | --- |
| line x 1.15 | 32.7% / 11.2% | 33.6% / 10.7% | none |
| one Dijkstra per stop on the 33-yard grid at plan time | 16.3% / 7.7% | 20.5% / 10.9% | 3.7 ms a search (3551 cells settled on average); 26 searches of a 25-stop plan 105 ms at the median on Kalimdor (152 ms at most), 71 ms in the Eastern Kingdoms (111 ms), stopping at the last wanted cell saves 7% |
| fields, 2 by 2 coarse cells | 3.7% / 2.1% | 8.3% / 2.5% | about 712 KiB of data |
| fields, 3 by 3 | 6.0% / 3.7% | 9.9% / 3.2% | about 340 KiB |
| fields, 4 by 4, with the cap near the node | 4.4% / 0.9% | 10.6% / 3.4% | 232 KiB |

The search at plan time was dropped: it misses the 60 ms budget of a first plan, and the 33-yard grid hides thin walls, so one walk in ten stays over 20% off. The field rows before the last were measured without the cap near the node. A region's fields cost its block count times its node count, so a size threshold saves little (4% at 600 coarse cells) and none is used.

Plan time for 25 stops out of those places, all taxi nodes known, `lua5.1` on the development machine: 20 ms at the median on Kalimdor (27 ms at most, the first plan of a session 24 ms) and 11 ms in the Eastern Kingdoms (21 ms), the same as with the line estimate; the zone gates alone take 9 and 4 ms.

Walk times at 7 yards a second with the line estimate and with the fields:

| Walk | Line | Fields |
| --- | --- | --- |
| Everlook to Bluebell (Mount Hyjal) | 633 | 690 |
| Bluebell to the Hyjal Summit entrance | 452 | 732 |
| Faldir's Cove to Refuge Pointe | 278 | 289 |
| Faldir's Cove to Dun Modr | 395 | 401 |
| Rut'theran Village to Darnassus | 58 | 62 |
| Darkshire to Nethergarde Keep | 408 | 400 |
| Refuge Pointe to Menethil Harbor | 574 | 539 |
| Orgrimmar gate to south Azshara (45, 90) | 345 | 796 |

The line column was measured with swim cells at 1.5 and with the Darkwhisper Gorge link of 1265 estimated yards from the gorge mouth; with the fields that link gave 670 s for Everlook to Bluebell, and the gorge walked through its caves gives 690. South Azshara shows what the line missed: the stop is 433 yards from the shore portal in a line and 3916 yards on the fine grid, around the cliffs. Of the 202 taxi-node walks of the audit the fields change 24 by more than 10% (their ends are fixed points with stored distances already; the sum grows from 107,345 to 109,968 s).

More landmarks were tried and not built. Up to six extra field-only points per region of 600 coarse cells or more, each chosen as the block farthest on the fine grid from the region's nodes and the points before it, lower the stop-to-stop share over 20% from 3.3% to 3.1% in the generator-side simulation (300 places per continent, the same blending; 3.1% already with two) for 47 KiB (two), 71 KiB (three) or 142 KiB (six) of data. The stops that stay wrong are near each other behind a thin wall, which a far landmark does not separate.

Memory: `Data/Maps/Terrain.lua` takes 2125 KiB of Lua memory after load in `lua5.1` (1762 before the fine mask), 421 KiB of it the fields (524 strings of 208 KiB and the span tables of 127 regions). Nothing is decoded at load or kept decoded: a read takes two bytes of a string per block, and the only derived state is the row offsets of a region (`Shape`), built on the first read of that region and held in a weak table.

### Close pairs

Two stops of one region under `RN.RANGE` (500 yards) apart are searched on the fine mask (`Features/TurnInRoute/RouteTerrainNear.lua`, `ns.RouteTerrainNear`, `RN`): the stops the fields got wrong stand near each other behind a wall the 33-yard grid and a 133-yard field block cannot see. Of the 901 stop-to-stop walks over 20% off with the fields alone (17,263 pairs, 600 quest places per continent), 43% were under 150 yards apart, 24% 150 to 300, 16% 300 to 500 and 7% 500 to 800.

`RN.Yards(c, region, ax, ay, bx, by)` snaps both points to the nearest open fine cell within `RN.REACH` (4) cells and returns `false` when the straight line between them is open (the caller keeps the line estimate, line x 1.08 plus the swum share), the yards of an A* walk (8 neighbours, no corner cutting, wet coarse cells at `RN.SWIM`, only fine cells whose coarse cell is the region's or no region's), or nil when a point does not snap, the search passes `RN.LIMIT` (2000) settled cells or the plan's `RN.BUDGET` (6000 settled cells; `RN.Begin()` in `RT.Bind` starts a plan's budget) is spent. With nil the field estimate stands, as it does for pairs farther apart than the range and for a walk that ends at a node. Mask rows are decoded lazily a coarse row at a time and results are kept per cell pair in a weak per-terrain cache (dropped after 600 rows or 2000 pairs), so a later plan pays nothing for a pair it searched and spends its fresh budget on the ones a spent budget left out.

Measured on the 17,263 pairs (fields alone: 13.3% over 10% off, 5.2% over 20%), unlimited budget, 4000-cell limit, in the prototype:

| Mask | Range 300: over 10% / over 20%, ms a close pair | Range 500 | Range 800 | Data |
| --- | --- | --- | --- | --- |
| 8.33 yards, open with 2 of 4 | 10.1% / 3.3%, 0.24 | 8.5% / 2.8%, 0.47 | 7.9% / 3.0%, 0.92 | 253 KiB as built (282 KiB as plain run-length rows) |
| 8.33 yards, open with 3 of 4 | 10.4% / 3.3%, 0.36 | 9.0% / 2.9%, 0.61 | 8.2% / 2.8%, 1.13 | 326 to 338 KiB as run-length rows |
| 12.5 yards, open with 5 of 9 | 11.3% / 4.0%, 0.14 | 10.0% / 3.6%, 0.26 | 9.4% / 3.5%, 0.56 | about 172 KiB |
| 16.7 yards | no better than the fields | | | about 105 KiB |

At 8.33 yards no rule keeps both a one-cell wall and a one-cell corridor: 3 of 4 closes corridors (over-estimates, and 5% of stops fail to snap), 2 of 4 opens thin walls (under-estimates). The full 4.17-yard mask would cost 770 to 900 KiB. Built: 8.33 yards, 2 of 4, range 500, limit 2000, budget 6000: 8.9% over 10% and 2.9% over 20% (2.1% too cheap, 0.8% too dear) with an unlimited budget.

Plan time for 25 stops, `lua5.1` on the development machine, all taxi nodes known:

| Stops | Range | First plan, median / most | Again | Close pairs, median / most | Searches, median / most |
| --- | --- | --- | --- | --- | --- |
| spread over a continent | off | 19 to 20 ms / 26 to 33 ms | | | |
| spread | 300 | - / 41 ms | | | |
| spread | 500 (built) | 21 ms / 40 ms | 18 ms | 9 / 18 | 2 / 9 |
| spread | 800 | 32 ms / 49 ms | | | |
| the 25 places nearest one place | 300 | 27 ms / 66 ms | | | |
| nearest | 500 (built) | 40 ms / 83 ms | | 69 / 327 | up to 215 without a budget |
| nearest | 800 | 47 ms / 105 ms | | | |

A settled cell costs about 2.6 microseconds; without the budget the worst clustered plan (327 close pairs, 215 searches) took 1157 ms, which is why the budget exists. The clustered worst case stays over the 60 ms aim at 83 ms; the spread plans do not.

## Quest giver audit

`scripts/terrain/audit.py` (with `audit.lua`, which loads the data and the runtime files in `lua5.1`) classifies every spawn of a quest starter or finisher NPC or object of QuestieDB on the two continents by the runtime's own rules. Read only; rerun it after a regeneration. Build 1.60.1.71346, QuestieDB Forever: 2627 spawns (207 more lie outside the continents' zone maps).

| Where the spawn stands | Spawns |
| --- | --- |
| its zone's main connected region | 2148 |
| another connected region | 96 |
| a region nothing reaches, rebound to connected ground of its zone within 8 coarse cells | 34 |
| no region, rebound the same way | 13 |
| a region nothing reaches, not rebound | 3 |
| no region, not rebound | 1 |
| Stormwind, Ironforge or the Undercity (zone rules) | 332 |

The three on a region nothing reaches and not rebound stay on the zone rule on purpose: Elder Mistwalker (Feralas 62, 30) stands in Dire Maul's outdoor courtyard, High Priestess Mims is an Ironforge NPC whose spawn is also listed on the mountain over the city (Dun Morogh 66, 30), and Illari's Loot Cache (Arathi Highlands 91, 69) is one object. Earthcaller Franzahl (Winterspring 54, 90) and Zelizax (58, 88) on the floor of Darkwhisper Gorge were unbound until the gorge's caves were linked; both now stand on connected regions. Elder Skygleam (Azshara 72.6, 85.2), the Minor Manifestation of Earth (Dun Morogh 24.8, 61.9) and Field Captain Palandar in the Twilight Grove (Duskwood 46.4, 47.6) stood on regions nothing reached until the Ravencrest Monument bridges, Coldridge Pass and the Twilight Grove path were linked. Coldridge Valley's own quest givers are among the 207 spawns outside the zone maps (QuestieDB lists them under the valley's own map).

The four pieces once listed as unproven, with every QuestieDB spawn counted (creatures, objects, herbs and veins, 151,743 in all; not only quest points) and the book spots of `Features/Books/Data/Books.lua`:

| Piece | Cells, heights | Spawns of any kind, quest points, book spots | What it is |
| --- | --- | --- | --- |
| South-west Dun Morogh (26, 71) | 15,496, 375 to 534 | 234, 1, 0 | Coldridge Valley. Reachable: linked through Coldridge Pass (above) |
| Tanaris terrace (18, 65), with the two pieces it touches (20, 56 and 26, 75) | 30,509 + 7687 + 6118, 79 to 329 | 0, 0, 0 | Unreachable on foot: shelves on the rim between Tanaris and Un'Goro. The nearest floor of Tanaris (28.4, 77.1) lies 75 yards under the lowest shelf, down five cells of 57 to 76 degrees; no creature, herb, vein or chest of QuestieDB stands on any of the 44,314 cells (the Tanaris floor beside it holds hundreds) |
| Eastern Wetlands highland (91, 57) | 41,641, 148 to 400 | 0, 0, 0 | Unreachable on foot: the mountains east of the Dragonmaw Gates, running off the map's east edge (to 102.9); they touch the mountain top over Loch Modan's Mo'grosh Stronghold and nothing else. The nearest Wetlands floor lies 85 yards down seven cells of 46 to 75 degrees |
| North edge of the Eastern Plaguelands (28, -3) | 19,535, 40 to 91 | 0, 0, 0 | Unreachable on foot: flat plates of unfinished ground north of the map edge (cells of 0 degrees at heights 46 and 131, parted by walls of 88 degrees) |

A stop on one of the three unreachable pieces, if a later data set puts one there, keeps the behaviour of every region nothing reaches: it takes the nearest connected ground of its zone within 8 coarse cells, else the zone rule.

Cities (`--cities`): Stormwind 125 spawns, Ironforge 131 and the Undercity 76 keep the zone rules; under them the terrain has 499 and 203 coarse cells of Stormwind ground nothing reaches, the 1050-cell mountain over Ironforge, and Tirisfal ground over the Undercity. Orgrimmar (125 spawns): 114 on its connected region (322 cells, reached by the two gate links), 11 in the Cleft of Shadow on a 32-cell piece and rebound. Darnassus (50): all on its connected region, reached by the Rut'theran Village portal. Thunder Bluff (61): 33 on the central rise, which holds both lifts; 12 on Spirit Rise, 9 on Elder Rise and 6 on Hunter Rise, each its own region joined to the central rise by its bridge link; 1 (Lieutenant Lisande, 67 yards from the top of the south lift) on the slope at the foot of the bluff. The audit's "main" region of Thunder Bluff is that slope, the zone's largest, so its row counts 1 as main and 60 as other. From the top of the south lift a spawn on Spirit Rise is 61 s away (339 yards in a line; 111 s when it bound to the foot of the bluff), one on Elder Rise 76 s (493 yards; 125 s) and one on Hunter Rise 57 s (295 yards).

Rebound, place not yet sourced (audit for build 1.60.1.71542, 2026-12-21): the twelve Dalaran spawns of Alterac Mountains (region at 17, 67, inside the city's barrier), the Dying Archaeologist and the Altar of Suntara (Searing Gorge 40, 15), Field Captain Palandar's second spawn (Duskwood 40, 46), Seer Wiserunner (Mulgore 32, 41) and Twizwick Sprocketgrind (58, 27), J.D. Collie (Un'Goro, region at 51, -3), Emberstrife (Dustwallow Marsh 55, 89) and the Book (Swamp of Sorrows 70, 53). Each takes connected ground of its zone within 8 coarse cells; whether a hand link would bind one better needs the building, cave or ledge it stands in sourced (`buildings.py`, `models.py`). They stay open questions.

Places sourced (2026-12-21): Field Captain Palandar's second spawn (Duskwood 46.5, 47.6) is the lower one on open ground beside the path (Wowhead Classic comments "/way 46 47", Wowhead Forever and ForeverCampfire 46.4-46.6, 47.6), so the rebind stands and no hand link is needed. The Dying Archaeologist and the Altar of Suntara stand deep in the Slag Pit (Warcraft Wiki, Wowpedia, Wowhead Classic quest 3372), J.D. Collie at the back of the cave behind Marshal's Refuge (WoWWiki, Wowhead Forever 41.8, 2.5), Emberstrife in Emberstrife's Den, a cave in the Wyrmbog (Wowhead Forever 56.4-56.8, 87.4-88.0; Wowhead Classic quest 6570), and the Dalaran spawns inside the walled city (Wowhead Forever spawn points; fextralife.com and ahledger.com name the Runeweaver Lounge and the Violet Hold). Only the Wowhead Forever news article "What to do in Dalaran" names a ground entrance, "up the staircase just north of Hillsbrad Fields", with no coordinate; it needs a second source before a hand link. Seer Wiserunner and Twizwick Sprocketgrind stand on open ground, so only the geometry is open. Checked with `buildings.py` and `models.py` (build 1.60.1.71542, 2026-12-21): no placed model has a collision floor that touches both the region of one of these spawns and connected ground, so none gets a hand link and each keeps its rebind. The Slag Pit (md_goldmine_variante.wmo at Searing Gorge 41.3, 53.1) touches only the gorge's main region 72; Emberstrife's Den (md_mushroomcave03.wmo at Dustwallow 54.4, 84.3) only region 71; the cave behind Marshal's Refuge (md_junglecave_crystal.wmo at Un'Goro 43.2, 5.3) only region 112; the Mulgore den at 34.8, 43.7 only the main region 58 and the cave at 58.9, 25.2 only Twizwick's own region 59; the Book (Swamp of Sorrows 70.1, 53.5) lies on the floor of the Sunken Temple building (21140.wmo, region 96), which meets no connected ground; and no model stands at Dalaran's Violet Gate (Alterac Mountains 17.7, 69.7). Settled: the rebinds stand.

## Building candidates

`scripts/terrain/buildings.py` reads the WMO (`MODF`) and M2 (`MDDF`) placements of the object tiles (fetched into `~/.cache/klh/terrain/<build>/objects/`, the M2 files it needs into `models/`) and the model file names from the community listfile (https://github.com/wowdev/wow-listfile, a release file of about 150 MB; the placements carry file ids only). A candidate is a placement whose footprint, padded by 3 cells, touches two regions that are not in contact, or two pieces of one region that unwalkable cells part inside the footprint. A WMO's footprint is its placed bounding box; an M2 placement has no size, so an M2 is checked only when its name has bridge, tunnel, ramp, stair, lift, elevator or gate, with its model's bounding box as a radius. Dropped pieces under 1500 cells are not regions, so a bridge to one is not found unless `--pieces <cells>` lowers `MIN_REGION` for the run. The last two columns are the walkable cell on each side of the gap, in zone percent: the ends a `links.model` link takes. Read only; it adds no link.

Build 1.60.1.71346, with the links and low bridges below in place: 383,392 placements, 5310 checked, 816 candidates (173 between two regions, 643 inside one), 38 of them at a hand link. 103 have one of the names: 18 at a hand link, 77 inside one region.

| Candidate | Gap, height difference | Decision |
| --- | --- | --- |
| Winterspring md_cavetunnel01.wmo at 61.2, 82.1; 58.4, 82.6; 59.1, 83.6; 55.7, 83.0 | 67 to 79 yards, 3 to 17 | Linked (Darkwhisper Gorge cave): they chain the gorge floor to Winterspring's main region, as the sourced route does |
| Winterspring md_cavetunnel01.wmo at 55.2, 84.2; 53.1, 86.3; 50.3, 83.1 (found with `--pieces 100`) | 63 to 79 yards, level | Linked: the first two reach the last floor pieces, the third is the tunnel to Mount Hyjal |
| Thunder Bluff rise models (found with `--pieces 100`) | 55 to 89 yards, 0 to 34 | Linked as the three rope bridges |
| Dun Morogh smalltunnel_snow.wmo at 83.0, 40.3 | 71 yards, 5 | Linked (North Gate Outpost tunnel) |
| Loch Modan md_cavetunnel01.wmo at 32.9, 88.1 | 4 yards, 9 | Not linked. Its far side is mountain-top ground between Loch Modan, the Badlands and Searing Gorge (371 to 476 yards high, the Badlands floor 230 to 334) with no quest spawn or taxi node; one portal joins it to a second mountain-top piece over the north-west Badlands. Linked, both pieces count as connected and stops within reach of them bind there: Kargath to Badlands 30, 30 went from 130 s to 421 s through Loch Modan. The cave under it is the approach to Uldaman, whose outer tunnels quest databases list under Loch Modan coordinates |
| Azshara feralasstonebridge01.wmo at 62.9, 81.8; 65.7, 82.5; 65.6, 87.8 | decks at 96 to 111, level with the cliff tops at both ends | Linked (Ravencrest Monument bridge). First rejected as arches 89 to 92 yards over walked ground: the far side of each is a piece under 1500 cells or the monument's own region, so the judge compared a cliff top with the beach below |
| Durotar md_warmcavetunnel01.wmo at 51.9, 27.4 | floor at 13 and 12 at its mouths | Linked (Drygulch Ravine cave); its far side is a piece of 1206 cells |
| Winterspring winterspringrockbridge.wmo at 62.1, 69.1 (scale 1.85) | 129 yards long, ends on the rims at 812 and 821 | Not linked: a rock arch 110 yards over the floor of Frostwhisper Gorge (690 to 700, walked, with the Frostmaul giants). Both rims and the floor are one region, so a deck would join the rims to the floor; no quest point or book spot stands on either rim |
| Searing Gorge burningropebridge.m2 at 51.9, 56.8 | deck at 233 to 246, 8 yards | Not linked: it is the bridge to the sentry tower off the Cauldron's south edge (the tower of "Set Them Ablaze!", `darkirontower.wmo` at 49.6, 55.8). Real, but the tower's pillar is 88 cells, under the 100-cell floor a link end keeps, and holds no quest giver or book spot (two creature spawns) |
| Burning Steppes lavabridge.m2 at 81.0, 36.7 | deck at 162 to 171 over ground at 140 | Not linked: the ground under it is walked (flat, 22 yards below), both in one region; a deck would join the two levels |
| Redridge redridgefootbridge.wmo at 58.4, 62.9 | deck at 110 to 126 over flat ground at 54 | Not linked: 55 to 70 yards over walked ground of the same region |
| Thousand Needles thousandneedlesbridge.m2 (three) and 1000needlesbridge.wmo at 34 to 38, 30 to 34 | decks at 65 to 97 | Not linked: the Darkcloud Pinnacle bridges join mesa tops that are no regions (no ground contact on a region at either end) and hold no quest spawn |
| The Hinterlands aerietrollcitylevel1 to 7.wmo (Jintha'Alor) | - | Not linked: the tiers are joined by the stairs of these models; the two top tiers are regions (4876 and 2535 cells, joined by level 6), the lower tiers are pieces under 1500 cells, so the way up needs a chain of about six links. One quest spawn stands there (Elder Torntusk, rebound) |
| Western Plaguelands gate | height difference 70 | Not linked: the two sides are not level |
| Stratholme tunnel | height difference 110 | Not linked: an instance approach |
| Duskwood moongate, Tanaris arch | - | Not linked: decor, nothing is walked through them |
| Stranglethorn rope bridges (two) | - | Not linked: they join pieces nothing reaches to each other only |
| Loch Modan, Mo'grosh Stronghold (the mountain over 77, 14) | - | Not linked: the spawns QuestieDB lists there (Chok'sul, the Scrolls, a book spot) are inside the stronghold's cave, whose mouth lies on the main region; the 19,579 cells over it are mountain top. They stay rebound |

The 79 named candidates inside one region (before the two low bridges were marked): the parted pieces of 65 are 20 yards apart or less and of 66 differ by more than 5 yards in height, so most are a slope or cliff beside the model, not a river under it. Five are low (the two ends within 5 yards of height, the straight deck within 10 yards of the ground or water under it, gap up to 120 yards): two Thousand Needles bridges (left out with the zone's high bridges), one on an Un'Goro piece outside the map that nothing reaches, and the Stranglethorn chasm bridge and the Arathi brick bridge, which are marked walkable (`links.DECKS`, above). Marking those two changes no region count, portal or pinned barrier; the fine-grid walk between the bridge's two ends falls from 1127 to 24 yards and from 45 to 12, and a walk across the chasm (Stranglethorn 25.9, 59.6 to 28.9, 57.9) is 223 yards on the grid and 33 s at run time, where the unmarked grid gave 957 yards against a runtime estimate of 47 s. The accuracy table moves by less than its rounding. Of the candidates with a detour over 100 yards between their two ends (44: the Stranglethorn chasm bridge, one low Thousand Needles bridge and 42 that fail the low test) one more is marked: the Silverpine `duskwoodchasmbridge.wmo` at 49.7, 29.5, a bridge by name whose ends (52 and 59 yards high) both lie on eight level cells of road and within 15 yards of the deck; the walk between its ends falls from 502 to 35 yards and no region count or pinned barrier changes. Two more pass that rule on paper but are no deck: the Arathi `redridgebridgebrick01.m2` at 21.0, 69.9 (ends 66 and 53 yards high over a 4-yard gap) and a Stranglethorn `ropebridge.wmo` (17 and 40 over 8 yards): the two cells the judge returns are a bank and the ground at its foot, not two bridge heads, so a deck must also rise no more than 0.6 times its length. The rest need a source.

## Cities

Stormwind, Ironforge and the Undercity are building models: the terrain under them is not their floor (Stormwind's underlay has no walls, over Ironforge lies a mountain, over the Undercity Tirisfal's ruins), so their stops keep no region. Each is one WMO placed on the Eastern Kingdoms tiles, and its collision triangles are the floor the player walks on, so the walks are measured on the model itself.

| City | Model (community listfile id and name) | Floor cells joined to the gate | Quest spots on it |
| --- | --- | --- | --- |
| Stormwind City | 7962574, `autogen-names/stormwindcity/21138.wmo` | 275,351 | 123 (Gilbert Gray and Manifest Clerk Philmor stand 134 and 69 yards off the model, at the harbour side) |
| Ironforge | 7801267, `autogen-names/ironforge/20884.wmo` | 146,761 | 131 |
| Undercity | 7675285, `autogen-names/undercity/20736.wmo` | 213,266 (183,020 below, 30,246 in the ruins above, joined by the lifts) | 75 |

`scripts/terrain/cityfloor.py` builds the floor graph (`wmo.py` reads the placement and the group files): the triangles with collision are placed in world space; those under 50 degrees, whichever way they face (the winding of these models does not tell floor from ceiling: with signed normals Ironforge's floor falls into 1054 pieces), are sampled into cells of one yard; a cell with a triangle steeper than 60 degrees between 0.7 and 2.2 yards above it is a wall and is dropped (without that the floor leaks through walls: gate to King Magni 318 yards instead of 380); two cells are joined when they touch, corners included, and differ by at most 1.2 yards in height. Lift edges (the Undercity's three, each from its top landing to its bottom landing at the ride's cost) are added before the pieces are counted; a landing is the nearest cell within 3 yards of the landing height on a piece of at least 1000 cells (the pit under a car is floor too, a piece of about 300 cells). The largest joined piece is the city floor; a point is put on the nearest cell within 15 yards, and on the lowest cell within 1.5 yards of that one. The graph is cached in `~/.cache/klh/terrain/<build>/cities/`.

`Data/Maps/Cities.lua` (`ns.Data.Cities[zone map] = { name, instance, inner, base, hubs = { { wx, wy, name, x, y, entrance } }, dist = { yards }, grid = { size, unit, rings, per, x, y, stand, reach, cols, rows, upper, lifts, sheer, across, flip } }`, Forever only, generated by `scripts/terrain/cities.py <QuestieDB_Forever.toc>`, 81 KiB): the hubs are the city's gates of `Data/ZoneGates.lua` (first, with name, map point and `entrance = true`), then quest spawns of QuestieDB (world point only), each time the one farthest by walking from every hub so far, until every quest spot is within 40 yards (`APART`) of walking from a hub: 67 hubs in Stormwind, 47 in Ironforge, 37 in the Undercity. `dist` is the measured walk between every two hubs, the upper triangle row by row. `grid` covers the floor in cells of `size` 10 yards from the corner `x`, `y`: `cols[row]` is the first filled column and `rows[row]` a text of `per` 3 characters per cell: two base-90 digits (characters 35 to 126 without 92 and 93), the hub nearest by walking (0 = no floor) and the walk to it in `unit`s of 2 yards, and a third for its links to the neighbours east, south-east, south and south-west (Drawn paths, below); 3720, 1885 and 2462 filled cells. A cell stands for the floor cell the snap rule picks at its middle, and a cell that holds a quest spot takes that spot's own hub and walk.

Floors over one another. Where the floor in a cell spans more than 30 yards of height (`STOREY`) the cell has two layers: the lower one in `rows`, and an upper one (the floor within 30 yards of the cell's highest) in `grid.upper = { cols = { [row + 1] = first column }, rows = { [row + 1] = text } }`, which holds only the rows and cells that have one: 155 cells in Stormwind (storeys and cellars of single buildings), 77 in Ironforge (the upper city over Old Ironforge) and 310 in the Undercity (the ruins over the city). Within a layer the cell stands for the largest connected piece of floor it holds. A point over a two-layer cell stands on the layer `grid.stand` names (2 = upper in Stormwind and Ironforge, where the street is the default; 1 = lower in the Undercity, where the city is), unless it lies within `grid.reach` 4 yards of a point of `grid.flip` (pairs of world x, y), which takes the other layer.

Which floor a quest point is on. QuestieDB's rows for WoW Forever have a map point and no height or sub-area, and the model's group area names (`WMOAreaTable`) tell the ruins from the Undercity but not Old Ironforge from the city above, so the height comes from an emulator database: `scripts/terrain/heights.py <QuestieDB_Forever.toc> <ClassicDB .sql.gz>` reads the `creature` and `gameobject` tables of the cmangos classic-db dump (LP) and writes `scripts/terrain/cityheights.py`, the height of each of the three cities' quest spawns that the dump has within 25 yards of QuestieDB's point: 112 of 131 in Ironforge, 114 of 125 in Stormwind, 68 of 76 in the Undercity (276 ids, 14 KiB, not shipped). The dump's heights lie on the WoW Forever model's floor to 0.1 yards at the median. `Floor.snap` then takes the floor cell nearest that height when one lies within 10 yards (`FIT`) of it; a spawn the dump lacks (every Forever-only one) stands on its city's default layer, unless two written sources place it: those are `SOURCED` in `heights.py` (a standing point and height, written to `PLACED` in `cityheights.py`), snapped at that point, and a one-layer grid cell under the spawn's QuestieDB point takes its hub and walk. Two are sourced: Thom Filch and Afadra Dunwall, the Forever-only quest givers of the Hall of Thanes, stand "close to the portal" (space4games.com, "WoW Forever Hall of Thanes: Entrance, Quests, Bosses and Loot", 2026-11-06, which puts the portal at Ironforge 27.8, 47.9) and Thom Filch "outside the dungeon entrance" (mobalytics.gg, "Hall of Thanes - All Quests Locations & Walkthroughs", 2026-11-13). On the model the portal's floor (height 399) is 37 yards of walking from the 399 floor at Thom Filch's map point and 181 yards from the 429 floor he was bound to before (91 s from the gate, now 112 s); Afadra Dunwall's map point lies over a ledge at 465 (343 yards from the portal), with the 399 floor 10 yards off at Ironforge 34.3, 47.6 (62 yards from the portal; 83 s from the gate before, 108 s now). Build 1.60.1.71542, 2026-12-19. Points that come to stand above the lowest floor at their spot: 12 in Stormwind (Brother Crowley, Demisette Cloyce, Gakin the Darkbinder, Garion Wendell, High Sorcerer Andromath, Ilsa Corbin, Jennea Cannon, Maginor Dumas, Spackle Thornberry, Ursula Deline, Zardeth of the Black Claw, Zggi), 4 in Ironforge (Afadra Dunwall, below the ledge at her map point; Muiredon Battleforge, Officer Ironbeard, Tiza Battleforge) and 17 in the Undercity (Bethor Iceshard, Elder Darkcore, Festival Flamekeeper, Festival Talespinner, Genavie Callow, Holly Preserver, Lieutenant Rukag, Lunar Festival Harbinger, Michael Garrett, Nardstrum Copperpinch, Officer Gothena, Parqual Fintallas, Patrick Garrett, Raleigh Andrean, Royal Overseer Bauhaus, Senior Sergeant Grimsford, Velora Nitely: the ruins, and platforms over lower floor in the city). The spots that differ from their city's default are the `flip` points (4, 5 and 17). Maginor Dumas and Jennea Cannon have a height (30) no floor at their map point comes near: they stand in the Wizard's Sanctum behind its portal, and keep the street.

`Features/TurnInRoute/RouteCities.lua` (`ns.RouteCities`, `RC`): `RC.Walk(va, vb)` answers for two vertices of one city (both name its zone, same instance) when `RT.Walk` has no answer (`RZ.Walk` in `RouteZones.lua` asks the terrain first; with "Follow walkable terrain" off neither is asked). `RC.Bind(city, wx, wy)` gives a point its hub and the walk to it (`RC.Spot(grid, wx, wy)` -> hub, yards, row, column, layer; `RC.Upper(grid, wx, wy)` picks the layer): its grid cell on its layer, else the filled cell of the first ring of neighbours (then the second) with the least walk plus line to its middle, else the nearest hub by the line x `inner` (1.15). Same hub: line x `inner`. Else the estimate is line x `base` (1.3, the zone rule), held between the hub walk (`RC.Between`) less and plus the two bound walks, and never under the line. A wall between two near points shows as a hub walk far over the line and lifts the estimate; an open square leaves it at the zone rule.

The rule against the model's own walks between all quest spots at least 50 yards apart (`cities.py --report`):

| City | Pairs | Layered grid, heights from LP (now): median error, over 20% off, worst | One floor per cell, the lower | Nearest hub by the line, hubs 80 apart | Zone rule (line x 1.3) |
| --- | --- | --- | --- | --- | --- |
| Stormwind City | 7246 | 0.0%, 0.6%, -36% to +31% | 0.0%, 0.7%, -34% to +28% | 0.0%, 2.9%, -50% to +67% | -5.2%, 21.5%, -82% to +30% |
| Ironforge | 7868 | +0.2%, 2.9%, -38% to +30% | +0.4%, 3.3%, -38% to +30% | +2.5%, 10.0%, -77% to +278% | +3.0%, 21.1%, -88% to +30% |
| Undercity | 2492 | -0.5%, 0.7%, -28% to +28% | -0.5%, 2.4%, -40% to +73% | -1.7%, 10.2%, -59% to +156% | -23.3%, 56.9%, -88% to +28% |

The model walks the error is measured against changed with the heights too (the spots stand on their sourced floors), which is why the zone rule's column moved. The third column bound a point to its nearest hub by the line, which may stand behind a wall (the map position does not say which side of a wall a point is on), and added line x 1.15 for the way to it. Share of pairs over 20% off for the steps between, Stormwind / Ironforge / Undercity: binding by the exact floor walk with hubs 80 apart 3.7% / 5.7% / 10.3%; the 10-yard grid with hubs 80 apart 4.1% / 6.2% / 15.2%; exact walks with hubs 40 apart 0.7% / 3.4% / 1.9%; the grid with hubs 40 apart is the one-floor column. Grid cells of 8, 7 and 6 yards gave no clear gain over 10. The Undercity's zone rule column moved because its floor now includes the ruins and the lifts.

Other rules tried on the same walks, Ironforge with hubs 80 yards apart: stop to its hub, hub walk, hub to stop: +20% at the median, 50% of the pairs over 20% off; the best of the two nearest hubs at each end: +11%, 40%; the bounds of the two nearest hubs intersected: 17%. The hand graph of districts this replaces (one hub per district, edges by layout, factors borrowed from Orgrimmar and Darnassus) is in the history of this file.

Walks from the first gate at 7 yards a second (`routecities_test.lua` pins the rule's column at its own map points; the model column is the spawn's own walk from `cities.py --report`):

| Walk | Zone rule, s | Model walk, s | Rule (now), s |
| --- | --- | --- | --- |
| Stormwind gate to Highlord Bolvar Fordragon | 122 | 132 | 130 |
| to Archmage Malin | 82 | 101 | 99 |
| to Sheldras Moontree | 141 | 135 | 137 |
| to Furen Longbeard | 129 | 129 | 129 |
| to Master Mathias Shaw (SI:7) | 53 | 115 | 121 |
| to Archbishop Benedictus | 133 | 112 | 119 |
| Ironforge gate to High Priest Rohan | 68 | 59 | 64 |
| to Gerrig Bonegrip | 83 | 79 | 79 |
| to Prospector Stormpike | 101 | 88 | 96 |
| to High Tinker Mekkatorque | 75 | 75 | 75 |
| to Kelv Sternhammer | 73 | 63 | 67 |
| to King Magni Bronzebeard | 33 | 54 | 54 |
| to Officer Ironbeard (upper city, over Old Ironforge) | 44 | 43 | 43 |
| to Thom Filch (Old Ironforge, by the Hall of Thanes portal) | 36 | 112 | 112 |
| to Afadra Dunwall (the same) | 33 | 109 | 108 |
| Undercity ruins gate to Father Lankester | 36 | 131 | 131 |
| to Bethor Iceshard | 38 | 130 | 129 |
| to Mennet Carkad | 88 | 126 | 124 |
| to Master Apothecary Faranell | 89 | 142 | 141 |
| to Lady Sylvanas Windrunner | 111 | 166 | 165 |
| to Elder Darkcore (in the ruins, Undercity 66.6, 38.2) | 46 | 38 | 39 |
| to Innkeeper Norman (in the Trade Quarter, ten yards off on the map) | 46 | 77 | 73 |

King Magni: the model's way from the gate runs through the Commons, down a spoke to the ring round the Great Forge and into the High Seat by its entrance at Ironforge 44.3, 48.6: 380 yards, where the district graph went over the middle of the Great Forge (546 yards). SI:7 stays 284 yards from the Stormwind gate through a wall and 802 by the Trade District and Old Town.

The Undercity has two gates. The lifts' gate of `Data/ZoneGates.lua` stands at the entrance of the Ruins of Lordaeron (Tirisfal Glades 61.86, 64.95, the outer side of the sourced crossing); it had stood in the Trade Quarter, which made the ruins and the ride free. The ruins' courtyard and throne room are a piece of the city model of their own (30,246 cells, heights 48 to 74, from that entrance to above the city's centre). The three lift shafts stand at server x, y (1595.34, 188.672), (1543.96, 240.787) and (1596, 291.568) (an old MaNGOS fix quoted in a RageZone thread, "Undercity elevator doors do not work?"; map positions 60.6, 44.0, 65.9, 52.2 and 71.3, 44.2 on warcraftmaps.com), where the model has landings at heights 55.2 and -41.4; each is an edge of 82 yards (Lifts, above). From the gate the walk through the ruins to a lift top is 347 to 358 yards, to the Trade Quarter ring below 438 to 449. The sewer is part of the model too: its floor runs from the canal ring (inner end at Undercity 46, 44) up a tunnel to an open end at Tirisfal Glades 50.65, 71.54; a leveling guide gives the same two ends (`docs/zone-gates.md`, UW and JG). It is the gate "Undercity sewer". From the Silverpine road (Tirisfal 54.1, 75.8) the west canal (Undercity 46, 44) is 101 s away through the sewer and 164 s through the ruins and lifts, and the Trade Quarter 132 s through the sewer against 151 s; from Brill the lifts are the way (139 s).

Doors. The client's `GameObjects` table places no object inside the three cities, and doors a server spawns are not client data, so the list is the door-like doodads of the three models: Stormwind `genericwroughtgate01.m2` at 45.3, 55.6; Ironforge `blackrockvaultdepositdoor01.m2` and `02` at 42.9, 49.8 and 43.5, 52.9 (the vault beside the High Seat); the Undercity none. The one door known to be shut in Classic is Old Ironforge's, behind the High Seat (wowwiki-archive "Hall of Thanes": opened in patch 4.1.0). Its halls are on the measured floor (7,296 cells under height 470, entered 351 yards of walking from the gate) and QuestieDB for WoW Forever places Forever-only spawns there (Thom Filch 265003 and Afadra Dunwall 264943, both quest NPCs, Battlesmith Vaelgrim 274873, Ironforge Protectors), and a written source says so: method.gg "Hall of Thanes" dungeon guide for WoW Forever (Jurdi, updated 2026-11-17): "Hall of Thanes is located in Old Ironforge, a formerly sealed-off area hidden underneath the High Seat", with its quests "Picked up from Thom Filch in Old Ironforge" and "Picked up from Afadra Dunwall in Old Ironforge". A second guide agrees (overgear.com "Hall of Thanes" guide for WoW Forever: "you reach it by entering the High Seat, taking the open door on the left into Old Ironforge, and following the path down to the portal"; "Thom Filch at 32.6, 44.6 in Old Ironforge"). No source found says the door is shut. So it is open in this game and stays in the graph. No door is cut. The 2006 server data (cmangos classic-db `gameobject` of type door, 76 spawns on the two continents, 2026-12-19) has a door at no hand link but the Darkwhisper Gorge tunnel (Doodad_HyjalGate01, entry 177307, the old Hyjal gate, 7 yards from the link; open on WoW Forever, since the four HY guides enter Mount Hyjal through it) and in the six capital cities only Stormwind's Officer's Door (Stormwind 76.0, 66.5), which shuts a dead-end room with no quest spawn behind it. Doors only the WoW Forever server spawns are no data anyone publishes, so they stay unknown.

## Drawn paths

The world map draws a walk along the way the plan priced, not as a bow between its two ends. `G.Steps` (`RouteSearch.lua`) gives every ground step `path`: the vertices the search walked through, from the step's start over each portal, link end and gate to its stop, each `{ wx, wy, zones, ground, link }` (`ground` = the vertex was bound to a terrain region, `link` = the piece ending here is a hand link). The path is saved with the route (`RouteState.lua`), so a restored route draws the same line; a route saved before this has none and keeps the bow.

`Features/TurnInRoute/RoutePath.lua` (`ns.RoutePath`, pure) turns a step into world points when the map draws it, never in the plan search. Piece by piece:

| Piece | Line |
| --- | --- |
| A hand link (`link`) | One straight piece between its two ends (tunnel, bridge, lift, portal) |
| Two points of one city (a shared zone of `Data/Maps/Cities.lua`) | A staged search (`RoutePathCity.lua`) over the city grid's cells on both layers: a step the cell's third digit names as walked costs its length, a step through a wall 30 times that, a lift is one straight piece between its two landings at the ride's cost, no step leaves the floor and none drops or climbs a storey but a lift. A line more than 1.3 times the priced walk plus 30 yards is dropped |
| Two points on terrain (`ground`) | A search over the 33-yard region grid of `Data/Maps/Terrain.lua`: cells of the regions both points touch (within one cell, else the nearest within 8) cost their length, wet cells of those regions or of none 1.48 times, every other cell 8 times, so a pass the coarse grid closes can still be crossed. Where a road cell lies within 8 cells of the two points' box (`RG.Roads`, `P.ROADS`), a road cell of those regions costs 0.6 times its length (`P.ROAD`) and the estimate is scaled by the same 0.6, so the search stays as admissible as without roads; when that search finds nothing within the budget, the plain one runs. Then each straight piece that leaves walkable ground on the 8.33-yard mask is searched again on that mask (Fine pieces, below) |
| Anything else (a gate on the zone rule, terrain paths off) | One straight piece |

The search is A* over the 8 neighbours with the straight-line estimate weighted 1.25 and a budget of 3000 settled cells a piece (`P.BUDGET`); over the budget the piece stays straight and the result is marked `rough`. The cells found are then pulled straight: a run of steps of one grade (ground, water, off the region or through a wall) is replaced by one piece wherever the line between its ends crosses nothing worse than that grade. Road steps are a grade of their own, better than ground, so a road's bends are kept; a run of road steps is pulled straight where the line stays on or one cell beside road cells. A step with two points and no piece found returns `false` and `RouteDraw.lua` draws the old bow.

`P.Points(step, build)` keeps the result per step table in a weak table: a replan, an add or a refresh makes new step tables, so nothing has to be cleared. `RouteDraw.lua` builds for at most 8 ms a draw (`PATH_MS`, by `debugprofilestop`); a step it has no time for is drawn through its nodes (`P.Nodes`) and the draw runs again on the next frame. Only steps whose start is on the shown map are asked.

Fine pieces. (A fine cell of a road coarse cell counts as walkable there: a bridge is a model, not ground.) The first build of a step is the coarse line (`points.coarse = true`, `points.ground[index]` = the terrain a point was searched on). Every later `P.Points(step, true)` refines it for about `P.FINE` 600 settled fine cells and returns: a piece between two ground points that crosses a closed cell of the fine mask (`RN.Open` of `RouteTerrainNear.lua`) is searched on that mask inside its own box widened by `P.MARGIN` 6 cells; a piece with no way there keeps its straight line. `RouteDraw.lua` asks again on the next frame while `points.coarse` is set, so the line sharpens over a few frames. Pulling the coarse line straight against the fine mask instead was tried and dropped: it left more of the line off walkable ground (15.5% against 13.25%), because steps between coarse cell centres cross more fine holes than the pulled line does.

Measured offline in Lua 5.1 on this data: six routes of 25 stops at taxi nodes, three per continent, planned with no flight known (so every leg is one long walk, the worst case), 325,488 ground yards in 150 steps:

| | Coarse line only (before) | With fine pieces (now) |
| --- | --- | --- |
| Share of the drawn ground line off walkable fine cells | 13.25% | 3.97% |
| Runs of more than 25 yards off walkable ground | 518 | 72 |
| Longest such run | 554 yards | 554 yards |
| Points kept | 1496 | 4782 |
| Build time, all 150 steps | 126 ms (21 ms a route) | 502 ms (84 ms a route, spread over frames) |
| Worst single call | 6.8 ms | 6.0 ms |
| Line length | - | +8% |

The longest run is a piece the fine mask has no way for (a crossing the coarse grid's 8-times cells carry). A second pass over built steps takes 0.004 ms. No coarse piece went over the budget.

Examples (`routepath_test.lua`): Durotar 52, 42 to the Barrens 62, 38 is 1659 yards in a line and priced at 2076; the coarse line has 15 points and 292 yards off walkable fine cells, the refined one 42 points and 140. The Searing Gorge leg from the Blackrock Mountain side to the Badlands pass is drawn wholly on the gorge floor (priced 1116, line 999). Goldshire to Highlord Bolvar Fordragon runs through the gate and along the city's streets (priced 1438, line 1035). The Undercity's ruins gate to the Trade Quarter runs through the ruins to a lift shaft and down it in one piece.

City links: `scripts/terrain/cities.py` writes a third digit per grid cell, the sum of state x 3^step over the steps east, south-east, south and south-west: 0 closed, 1 walked to the neighbour's lower layer, 2 to its upper. Two cell layers are linked when a step of the floor graph joins their two pieces (the largest connected piece of floor of each cell and layer), so a link is a walk the model has, not an estimate. Before, with one floor per cell, two cells were linked when no hub was farther from one than from the other by 1.5 times their distance plus 4 yards; at 10-yard cells that test failed at thin doorways and on sub-floors (70 of 1176 Ironforge hub pairs dropped with it on the layered grid). A closed step may still be crossed at the wall price, which keeps a line whole where a doorway is thinner than the grid sees, with two exceptions the file lists by id (`((row * 1024 + column) * 2 + layer) * 4 + step`): `sheer`, closed steps whose two floors differ by more than a storey (never crossed: 179, 159 and 249), and `across`, closed steps whose level other side is the neighbour's other layer (crossed to that layer: 89, 79 and 37). Without them a line fell from the ruins into the city through the grid, since a one-floor cell of the ruins neighbours the lower layer of a two-floor cell. `grid.lifts` lists each lift as `{ row, column, layer, row, column, layer, yards }`.

Drawn against stored, between all hub pairs:

| City | Hub pairs | Dropped as too long, drawn straight (now) | Before (one floor per cell) | Drawn / stored walk, median (now) | Before, mean |
| --- | --- | --- | --- | --- | --- |
| Stormwind City | 2211 | 4 | 2 | 0.96 | 0.89 |
| Ironforge | 1081 (47 hubs; was 1035) | 13 | 75 | 0.97 | 0.88 |
| Undercity | 666 | 13 | 0 | 0.96 | 0.85 |

A flat line is shorter than a walk over ramps and stairs, so 1.0 is not the target. The Undercity's 0 before was no better line: it crossed from the ruins to the city wherever the two floors met on the grid; now it rides a lift, and 13 pairs whose line runs over the 1.3 limit are drawn straight. A city line is searched in the same stages as the fine pieces (`P.CityBegin` makes the search, each `P.Points(step, true)` runs `P.CityRun` for what is left of the call's `P.FINE` cells; until it is done the piece is drawn straight). Over all hub pairs the worst single call takes 4.6, 4.1 and 4.5 ms offline (Stormwind, Ironforge, Undercity), where the whole line took up to 15.1, 9.4 and 11.3 ms in one call before; the longest needs 5 calls (2936 cells).

Limits: outside the fine pieces the terrain line has the 33-yard grain of the region grid and is pulled straight inside a region; with them it follows walkable ground at 8.33 yards, which shows the side of a river, cliff or lake and the way round a hill, not the road. The client has no road geometry: roads exist only as texture layers of the terrain tiles (677 road, cobble and path tileset textures in the community listfile), which would need the alpha maps decoded per chunk, so following roads was left out. The swim surcharges and the stored node distances price the walk; the drawn line is found again on the grid and can differ from the priced way in detail. The first leg starts where the player stood when the route was planned.

## Roads

The client has no road table: `Path`, `PathNode` and `PathEdge` (wago.tools, build 1.60.1.71346) hold 13 scripted paths of 99 nodes, `WaypointNode` and `WaypointEdge` do not exist in this build, and the road models the listfile names are expansion content. Roads are ground paint. `scripts/terrain/roads.py` reads them from the `_tex0` tile of every ADT (the fourth fileDataID of the tile's `MAID` entry in the WDT; 988 and 736 tiles, 1.3 GB in the cache):

- `MDID` lists the tile's diffuse texture fileDataIDs; each of the 256 `MCNK` chunks has `MCLY` (up to four layers: texture index, flags, offset into `MCAL`) and `MCAL` (per layer above the first a 64 x 64 alpha map of 8 bits, run-length packed when the layer has flag 0x200: a head byte's low 7 bits count, its top bit means one value repeated). The first layer's weight is 255 less the others. A pixel (0.52 yards) is road when its strongest layer is a road texture.
- A fine cell (8.33 yards, 16 x 16 pixels) is road when at least 20% of its pixels are (`SHARE`); 8-connected pieces under 8 cells are dropped (`MIN_CELLS`: specks of paint). A coarse cell is a road cell when it has a region and one of its 16 fine cells is road.
- `ROADS` in `roads.py` is the texture list, by fileDataID with the listfile name (https://github.com/wowdev/wow-listfile, `tileset/...`): every ground texture used on the two continents whose name holds `road`, `cobblestone`, `brick`, `cityfloor` or `trolltile`, less the Northrend Titan roads painted on unused ground, plus `winterspringdirt`, which paints Winterspring's roads and was found by looking at the map of textures, and `desolacecracks`, which paints Desolace's trails (below). The 42 names: aeriepeaksrockroadbase, aeriepeakstrolltile, alphahyjalroad, alteracrockroadbase, arathihighlandscityfloor, ashenvaleroad, ashzararoad, barrensroad01, blastedlandsroad, burningsteppsbrick01, burningsteppsspireroad01, darkshoreroad, desolacecracks, durotarroad, duskwallowbrickfloor, duskwallowstoneroad, duskwoodcobblestone, duskwoodcobblestone2, eastplaguedroadbase, elwynncobblestonebase, elwynncobblestonedock, elwynncobblestonedockdirt, felwoodroad, feralasroad, gn_cobblestonef, gn_cobblestoneg, gn_cobblestoneh, ironforgerock06road2, kalidardarnroad, kalidarroad, lochmodanbrickroadbase, mullgoreroad01, orgrim_road_01, redridgerockroadbase, silverpineroad, stranglethorncobblestoneroad, swampsorrowsstoneroad07, tirisfallstoneroad01, westfallcobblestonebase, wetlandsroad01, winterspringdirt, zulgurubroad01.
- Looked at and left out: the trail textures of five zones (Trails, below).

Numbers (this build): 21,130 fine road cells in Kalimdor and 25,767 in the Eastern Kingdoms after the speck rule, 3854 and 4182 coarse road cells on a region. Before the speck rule, and before `desolacecracks`, 84% and 89% of the fine cells lay in strips of 30 or more, one fine cell wide; 99.3% of the Eastern Kingdoms' lay on walkable ground. The list adds 22.5 KiB to `Data/Maps/Terrain.lua` (747.3 to 769.9 KiB).

Trails (2026-12-19, build 1.60.1.71542). Six zones have no texture named for roads: Desolace, Stonetalon Mountains, Tanaris, Thousand Needles, Badlands and Searing Gorge. Each of their other textures was measured per fine cell (cells at the 20% share after the speck rule; "broad" = cells whose 5 x 5 block is more than 40% painted) and drawn over the client's minimap tiles (`MAID` index 7). A texture joins `ROADS` only when it follows the trails and paints no open ground:

| Zone | Trail texture | Cells, share of zone | Broad | Verdict |
| --- | --- | --- | --- | --- |
| Desolace | `desolacecracks` (187000) | 1523, 1.3% | 12% | In: the Ghost Walker Post, Kodo Graveyard, Shadowprey and Thunder Axe trails, with a few small patches by the Kodo Graveyard; no cell outside Desolace |
| Stonetalon Mountains | `stonetalonsand` (188814) | 6895, 5.8% | 75% | Out: follows the Sun Rock trail but also fills the Charred Vale and Windshear Crag crack networks and canyon floors |
| Tanaris | `tanariscrackedground` (188856) | 3981, 2.3% | 64% | Out: follows the Gadgetzan - Steamwheedle trail, but also paints scattered patches over the dunes and strips along the coast |
| Thousand Needles | `thousandneedlesrock` (188938) | 11773, 17.4% | 75% | Out: the trails, and every terrace ring round the mesas |
| Badlands | `badlandsgrass2` (188885) | 1168, 3.0% | 38% | Out: scattered patches; the trails show as no texture above the 20% share |
| Searing Gorge | `burningsteppscharcoal01` (186941) | 3903, 8.4% | 73% | Out: the road loop round the gorge, and the ground inside it |

`desolacedirtfootprints` and `tanarisdirtfootprint` stay out: scattered decoration (1472 pieces in Desolace, 22% of the cells in specks); `tanarisdirtfootprint` has 32 cells in Tanaris. Deadwind Pass paints its road with its plain dirt (share of walkable cells under 0.03%). Un'Goro Crater has no roads. Thin or dashed: Darkshore, Westfall, Wetlands, Teldrassil, Silithus, Azshara. Lines there and in the five zones left out are drawn as before.

Use: the drawn line only (Drawn paths, above). `RT.Walk`, leg times and the stop order never read the list, since ground speed is the same on and off a road; `routepath_test.lua` plans six walks with and without it and scans the pricing files for a read.

Measured offline in Lua 5.1 on 18 walks (`P.ROAD` 0.6; share = the part of the line on or one coarse cell beside a road cell; settled = cells of all searches of the step, fine pieces included):

| Walk | Priced, yards | Line before, on road | Line now, on road | Settled before, now | First build |
| --- | --- | --- | --- | --- | --- |
| Goldshire - Stormwind gate | 558 | 517, 79% | 523, 100% | 11, 16 | 0.2 ms |
| Crossroads - Ratchet | 1256 | 1156, 39% | 1277, 100% | 32, 78 | 0.5 ms |
| Brill - Undercity | 428 | 397, 100% | 405, 100% | 12, 14 | 0.1 ms |
| Crossroads - Camp Taurajo | 2216 | 2123, 7% | 2242, 100% | 63, 112 | 0.8 ms |
| Everlook - Timbermaw Hold tunnel | 2319 | 2134, 35% | 2354, 87% | 64, 393 | 1.9 ms |
| Menethil Harbor - Thelsamar | 4243 | 3409, 43% | 4242, 87% | 365, 1553 | 5.4 ms |
| Rebel Camp - Booty Bay | 3782 | 3406, 16% | 3548, 79% | 404, 1951 | 6.5 ms |
| Astranaar - Splintertree Post | 2114 | 2005, 44% | 2444, 68% | 69, 913 | 4.1 ms |
| Sentinel Hill - Moonbrook | 714 | 661, 27% | 731, 61% | 15, 111 | 0.5 ms |
| Durotar - the Crossroads | 2076 | 1981, 27% | 1965, 59% | 231, 782 | 2.8 ms |
| Light's Hope - Andorhal | 4931 | 4613, 39% | 4999, 55% | 193, 623 | 3.2 ms |
| Orgrimmar gate - Splintertree Post | 3758 | 3563, 27% | 3770, 47% | 404, 1477 | 5.4 ms |
| Southshore - Tarren Mill | 965 | 931, 16% | 960, 42% | 25, 279 | 1.0 ms |
| Goldshire - Darkshire | 1733 | 1671, 22% | 1710, 31% | 37, 357 | 1.4 ms |
| Tarren Mill - Hammerfall | 3047 | 2891, 7% | 3036, 9% | 315, 1498 | 5.2 ms |
| Nijel's Point - Shadowprey Village | 3244 | 3130, 23% | 3146, 55% | 1477, 3229 | 9.0 ms |
| Gadgetzan - Un'Goro ramp | 2280 | 2111, 0% | 2207, 0% | 51, 51 | 1.0 ms |
| Searing Gorge | 1116 | 1103, 0% | 1121, 0% | 33, 33 | 0.3 ms |

No search went over `P.BUDGET`; the largest settled 3229 cells and the slowest first build took 9.0 ms (Nijel's Point - Shadowprey Village, measured again with `desolacecracks` on 2026-12-19; the other rows are from before it). The longest line against its priced walk is 1.16 (Astranaar). A walk whose road goes another way keeps its line (Sentinel Hill - Moonbrook: the road is a 1049-yard loop). The fine pass has no road preference: one was tried and bought nothing (same shares, a slower call).

## Data test

`.tools/tests/terrain_fixed_test.lua` fails, naming the regenerate command, when the fixed points no longer match `Data/TaxiPaths.lua` and `Data/Teleports.lua`: a fixed taxi node the flights no longer name, a flight node that flies to a fixed point without being one, a dock or landing that is no fixed point, or a fixed place that is no dock or landing any more. `.tools/tests/routeterrain_field_test.lua` covers the field reader on a small synthetic field, the format of every field (one text per ref, two of the ninety digits per block, every node with a field) and real pins (south Azshara, the Hyjal ledge road, and a field read where a node stands against the stored distance of 1719 pairs). `.tools/tests/routeterrain_models_test.lua` pins the model links on real data: Zelizax and Earthcaller Franzahl on connected ground and their walks from Everlook and Bluebell, the Darkwhisper Gorge tunnel's own length, each Thunder Bluff rise as a region reached over its bridge, North Gate Outpost through its tunnel, Kargath's walk under the unlinked mountain top, the Stranglethorn and Silverpine chasms crossed over their bridges, and the links and decks taken from model geometry: the Drygulch Ravine cave, Elder Skygleam over the Ravencrest Monument bridges, Coldridge Valley through its pass, the Deadwind Pass bridge, the Arathi rope bridge and the Twilight Grove path, the Riverglades ridge walked round (its cave is a dungeon entrance, below), and Freewind Post's flight master and Cliffwatcher Longhorn on the mesa top, reached by the lift. `.tools/tests/routeterrain_near_test.lua` covers the close-pair search on a synthetic mask (a clear line, a wall with a gap, snapping, another region's cells, the limit, the budget, the cache, wet cells), the format of every real mask row, and an Orgrimmar pair 203 yards apart through a canyon wall (872 yards at run time, 861 on the fine grid). `.tools/tests/routecities_test.lua` covers the city data and rule (Cities, above): the gates first among the hubs, one measured walk per hub pair that is never under its line nor longer than a way over a third hub, the layered grid's format (upper rows, lifts, sheer and across ids, flip points) and every hub bound to itself, the rule and the binding on a synthetic city with two floors, twenty walks from the gates, a point on each floor of one map spot in Ironforge and the Undercity, the Undercity sewer against the lifts, four rides (Brill to the Trade Quarter and the three terrain lifts), each lift link costing its line plus the ride and ending by its sourced cars. `.tools/tests/routepath_test.lua` covers the drawn paths on real data: the Southfury walk (path nodes, bends, ground under the line against the chord, the cache), the Searing Gorge leg, a lift link as one straight piece, Goldshire to Stormwind Keep through the gate, the ruins gate to the Trade Quarter down one lift, Ironforge hub pairs drawn (at most 2% dropped), a synthetic two-storey city (lift, no lift, a wall at a price, a sheer step), the staged fine refinement, a city piece left as a job and searched in slices that give the same line as one run, no city line far over its walk, a search over its budget drawn through its nodes, new steps after a new plan, steps without a path or off the terrain, and terrain paths off.

`.tools/tests/terrain_data_test.lua` checks, per continent: every grid row covers `cols` and names only existing regions; every portal and link joins two existing, different regions; every link but the teleport costs at least its straight line; the swim mask has one row per grid row, whole run lengths that fit the columns and end wet, a plausible share of wet cells, and at most 255 regions; every distance list has one value per node pair, its nodes belong to the region, and each value is finite, at least the straight line (2 yards of rounding allowed) and at most 5 times the straight line plus 1000 yards (the data peaks at 4.0 times for points over 200 yards apart); every portal and link end is a distance node of its region whenever the region has a distance list or more than that one node; every region's zone is 0 or a zone of that continent in `Data/ZoneGates.lua`. Each of these checks is shown failing on a seeded copy (a zone of the other continent, an unknown region in the grid, a node left out, distances ten times too long, a swim row wider than the grid). The Un'Goro check looks up the crater floor at HBD (-1300, -7300) (nearest region within 3 coarse cells) and requires its portals and links to reach Tanaris and Silithus and no other zone, with exactly two distance nodes and a walk of 2800 to 3400 yards between them (3033 for build 1.60.1.71346, 2577 in a straight line). `retaildata_test.lua` checks the file loads nothing on retail.

## Settled on the data

These were open points that the data answers; they need no look at the game.

- The step rule cannot be restated on the sourced 2.0-yard step-up at this cell size: a triangle of 50 degrees or more spans half a cell and rises at least 2.5 yards, and of the cells the rule opens (90,677 on Kalimdor before the ground mask) 1.1% rise 2 yards or less from edge to edge (median 3.95). The Feralas cell (52.0 degrees) rises 4.94 yards across its 4.17 and 7.3 between the centres of its two neighbours. Rules "an unwalkable cell rising at most 2 (or 3) yards across" and "neighbour centres at most 2 (or 4) yards apart in height" behave like no step rule on the sweep's measures: Camp Mojache stays cut off, the sample points fall from 137 to 132 on main ground, Mount Hyjal splits into three regions; the barrier pins hold either way. So the rule stays an allowance for the grid's own error just over the limit, not a model of the step-up.
- Distances are flat (2D). Counting height was tried and dropped: the client's ground speed does not change with the slope on walkable faces, and it had raised stored distances over 100 yards by 1.4% at the median (14% at most).
- Building models (cities, bridges, tunnels, ramps) are not part of the grid; where they carry the only way, a hand link is needed. `buildings.py` lists the candidates from the model placements; a placement shows that a model stands there, not that its inside is open, so the model links and the marked bridges rest on the placement, on the model's own collision floor where `models.py` read it (Coldridge Pass, the Drygulch Ravine cave, the Ravencrest Monument bridges, the Faldir's Cove tunnel, the Deadwind Pass bridge, the Darkwhisper Gorge tunnel) and on the sourced route where one exists. The Riverglades cave (md_cavetunnel01.wmo, Riverglades 37.7, 35.3 - 37.5, 37.4) was marked as a way through a ridge on its geometry and is cut: it is the entrance of the Krol'dok Stronghold dungeon (gamingguidearchives.com, Ronnie2693, 2026-11-07: "The instance portal is deeper inside the rock passage", "Follow the tunnel without taking side openings"; bytetavern.com: "The entrance is a cave in the hillside west of the fortress's main gate, at 37.5, 37.3"), so the walk between its mouths is 153 s round the ridge, not 19 s through. The models' second mouth may be the portal room; nothing written says the cave comes out on the far side. The Thunder Bluff bridge ends are the nearest cells across each gap, since the bridges are part of the rise models.
- The four unreached regions behind a soft lip (Tanaris terrace, north Eastern Plaguelands, east Wetlands; the fourth, south-west Dun Morogh, was Coldridge Valley and is linked): no quest spawn of QuestieDB and no creature or game object of the 2006 world stands on any of them, so no route can start or end there whatever the lip is in game (Known limits, above).
- Old Ironforge is open and the Riverglades cave is a dungeon entrance, both by written sources (Cities, Doors; above).
- City floors of spawns the 2006 database lacks are a rule, not an open point: every Forever-only spawn stands on its city's default layer where two floors lie over one another unless two written sources place it (Cities, Which floor a quest point is on; Thom Filch and Afadra Dunwall are placed so), and a stop given only by a map point over two floors takes the default layer too.
- Settled 2026-12-19 on build 1.60.1.71542 (details in the sections named): the 50 degree limit on the Forever client's own constants (Pipeline); the Darkwhisper Gorge caves on their collision floors and the painted road, and the Mount Hyjal ledge on the painted road (Hand links); the Dustwallow path and its closed south portals (Known limits); lift boarding and the half-interval wait on the emulators' elevator code (Lifts); doors on hand links and in the cities from the 2006 server data (Cities, Doors); the 60-yard depth limit against the client's fatigue flag and the 2-yard swim depth against cmangos (Pipeline); the three zone pairs that join only dead crest pieces (Comparison). The 150-yard long-swim limit (`RT.LONG_SWIM`) and the 8-cell rebinding reach (`RT.REBIND`) are design choices of the planner, kept by decision, not facts of the game.
- Lift cars: where they stand comes from the 2006 server database and agrees with the client's keyframes on the travel height of every lift to half a yard; the city floors agree with that database's spawn heights to 0.1 yards at the median.

## Needs the game

The roads, the drawn paths and the Lordaeron lake shore were checked in game by the user on 2026-12-21; the rest is covered by offline tests only. What data cannot settle:

- Zone crossings: an open crossing is trusted because its zone pair is listed and it lies within 1000 yards of a listed gate, not because each portal was walked. The lake shore south of the Ruins of Lordaeron (Alterac Mountains - Tirisfal Glades) was walked by the user on 2026-12-21 and is open as the gate Lordaeron lake shore.
- Doors a WoW Forever server spawns are not client data and no source lists them (Cities, Doors).
- The ground at the foot of Thunder Bluff's lifts is planned as Mulgore; that the client's map calls it Thunder Bluff has no effect on the walk, but was not looked at.
- Roads: looked at by the user on 2026-12-21: a line on road cells sits on the painted road, and the five zones whose trail texture stays out read acceptably. A new client build can repaint a zone with another texture; `ROADS` is kept by hand.
- Drawn paths: looked at by the user on 2026-12-21; they look right.
- Frame time is settled offline and not measured in the client (decided 2026-12-19): worst first build 9.0 ms, worst single call 6.0 ms for terrain pieces and 4.6 ms for city lines, all in plain Lua 5.1; the 8 ms draw budget carries the rest to later frames. Revisit only if the map stutters when a route is drawn.
