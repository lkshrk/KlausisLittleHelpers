# Terrain routing data

`Data/Terrain.lua` (`ns.Terrain`) holds walkable regions, the portals where two regions touch, hand links and the walking distances between them, for Kalimdor (1414) and the Eastern Kingdoms (1415) of WoW Forever. It is generated from the installed client's terrain by `scripts/terrain/terrain.py` and is never edited by hand. This is stage 1 of the terrain routing design: nothing reads the data at run time yet, and the route planner still walks through `Data/ZoneGates.lua`. The file loads on WoW Forever only (`ns.IS_FOREVER == false` returns early, as `Data/TaxiPaths.lua` does).

## Regenerate

```sh
python3 -I scripts/terrain/terrain.py            # writes Data/Terrain.lua
python3 -I scripts/terrain/terrain.py --report   # also prints the comparison below as Markdown
```

- Needs git, cmake, g++ and Python with numpy. The game folder is `WOW_DIR` (default `/mnt/stuff/Games/World of Warcraft`, as `scripts/sync.sh`); it is only read. The build is the `wowf` row of its `.build.info`.
- The first run clones CascLib (https://github.com/ladislav-zezula/CascLib, MIT, pinned commit in `tools.py`) into a fresh directory under `~/.cache/klh/terrain/`, builds it there and compiles the two helpers `cx.cpp` (extracts files by fileDataID) and `grid.cpp` (region labels and shortest paths) into `~/.cache/klh/terrain/bin/`, each binary named by a hash of its source (and, for `cx`, the CascLib commit), so a change rebuilds it. Nothing of it is vendored.
- Per build, `~/.cache/klh/terrain/<build>/` keeps the extracted WDT and root ADT tiles (`tiles/<instance>/<fileDataID>.bin`), the height grids (`grid-<instance>-<hash>.npz`, keyed by a hash of `adt.py` and `extract.py`, which produce them) and the wago.tools tables `AreaTable`, `UiMap` and `UiMapAssignment` (`csv/`). About 1.5 GB for build 1.60.1.71309. Delete the folder to start over.
- Run time on build 1.60.1.71309: about 35 s from an empty build cache (extraction included), 10 to 15 s with the tiles cached, plus about 10 s once for the CascLib build. Two runs on one setup give the same file. The axis that cuts long portal stretches has a fixed sign, so the result does not depend on the numpy or BLAS build's SVD sign; last-bit differences in another numpy build could still, rarely, move a cut by one contact.
- After a new client build: run it, check `scripts/check.sh` (the data test below), read the report and compare it with the one here.

## Pipeline

| Step | File | What it does |
| --- | --- | --- |
| Tools | `tools.py` | Build detection, cache layout, CascLib clone and build, helper binaries, wago.tools tables |
| Extract | `extract.py`, `cx.cpp` | The continent's WDT (Kalimdor 782779, Eastern Kingdoms 775971); its `MAID` table lists each tile's root ADT fileDataID (988 and 736 tiles) |
| Heights | `adt.py` | One grid of 128 x 128 cells per tile (1600/3/128 = 4.17 yards a cell) from each `MCNK` chunk: `MCVT` heights (the 9 x 9 outer and 8 x 8 inner vertices), holes (the 8-byte high-resolution bitmap when the chunk has flag 0x10000, else the 16-bit low-resolution mask) and the chunk's area id |
| Regions | `regions.py`, `grid.cpp` | Walkable cells, regions, small-region merging, portals |
| Links | `links.py` | Hand links, each end snapped to the nearest region of its zone |
| Distances | `paths.py`, `grid.cpp` | Shortest paths inside each region |
| Output | `output.py` | The coarse grid and the Lua file |
| Report | `report.py` | The comparison with `Data/ZoneGates.lua` |

Rules and their parameters (in `regions.py`, `links.py` and `output.py`):

- A cell is walkable when the steepest of its four triangles (outer corners and the inner vertex) is under 50 degrees and it is not a hole. Ground under water counts: the grid has no water, so lakes, rivers and coasts can be crossed (swum). At 60 degrees the spike found a false exit out of Un'Goro; at 50 it found exactly the two real ones.
- Each cell's zone is the top of its area's `ParentAreaID` chain, mapped to the zone's uiMap through `UiMapAssignment` (0 when the area has no zone map). A cell is dropped when it lies more than 8% outside its own zone's map rectangle (`MAP_MARGIN`); a cell without a zone needs to lie inside some zone map of the continent. This removes terrain behind the map edges (the land west of the Burning Steppes, south of Silithus) that otherwise joined zones such as Burning Steppes and Westfall.
- A region is a 4-connected set of walkable cells with the same top area. A region under 1500 cells (about 26,000 square yards, `MIN_REGION`) is dropped, so a region lies inside one zone. Fragments are never merged: cells of one zone that touch are already one region, so a fragment has no same-zone neighbour to join.
- Portals: every pair of side-by-side cells of two regions is a contact. Contacts within 4 cells of each other form one stretch (`STRETCH_GAP`); a stretch longer than 96 cells (400 yards, `MAX_STRETCH`) is cut into equal pieces along its main axis. One portal per piece, at the contact nearest its middle.
- Links snap each end to the nearest cell of a region of the end's zone within 60 cells (250 yards, `SNAP`); a link is skipped when an end finds none or both ends land in one region.
- Distances: for each region, Dijkstra on the 4.17-yard grid with 8 neighbours (no corner cutting) from each portal side and link end to the others of that region. Each value is the grid path in yards, raised to the straight line between the unrounded node points when shorter, then rounded up. The file stores the points rounded to whole yards, so against the stored points a value can fall short of the straight line by up to about 1.5 yards; the data test allows 2.
- Coarse grid: 8 x 8 cells (33.3 yards). A coarse cell holds the region most of its 64 cells belong to when that region has at least 8 of them (`MIN_SHARE`), else 0.

## Format

```lua
ns.Terrain[continentUiMapID] = {
    instance = 1, left = 17066.6667, top = 17066.6667, cell = 33.333333, rows = 896, cols = 784,
    zones = { zone, ... },                 -- zones[region] = zone uiMap id, 0 = none
    grid = { { region, count, region, count, ... }, ... },
    portals = { { a, b, x, y }, ... },
    links = { { a, b, x1, y1, x2, y2, cost, "name" }, ... },
    dist = { [region] = { { node, ... }, { d, ... } }, ... },
}
```

- Points are HBD world coordinates, as in `Data/TaxiPaths.lua`: x is the game's world Y and y its world X (what `HBD:GetWorldCoordinatesFromZone` returns), in yards, on map `instance`.
- Regions are numbered from 1 per continent. `grid[row + 1]` is one row of run-length pairs from column 0; the counts of a row add up to `cols`. A point's cell is `col = floor((left - x) / cell)`, `row = floor((top - y) / cell)`, both 0-based; region 0 means no region.
- `portals[i]`: regions `a` and `b` and the point between the two touching cells.
- `links[i]`: end 1 at `x1, y1` in region `a`, end 2 at `x2, y2` in region `b` (the snapped cells), `cost` in yards (the straight line between the ends; `links.py` can raise it), and the name from `Data/ZoneGates.lua`.
- `dist[region]`: present for every region with two or more nodes. A node is a portal index (positive) or a link index (negative; its end in this region). The distances are the upper triangle in row order: (1, 2), (1, 3), ..., (1, n), (2, 3), ...

Counts for build 1.60.1.71309 (258 KiB in all):

| Continent | Tiles | Walkable | Regions | Portals | Links | Distances |
| --- | --- | --- | --- | --- | --- | --- |
| Kalimdor | 988 | 39% | 135 | 68 | 10 | 320 |
| Eastern Kingdoms | 736 | 38% | 144 | 97 | 9 | 760 |

## Hand links

Seeded from the `Data/ZoneGates.lua` crossings the terrain cannot see: for each crossing, both its sides (the point in `Data/ZoneGates.lua` and the other side listed in `docs/zone-gates.md`) were snapped to regions, and a link was added when no portal joins those two regions near the crossing. The ends and sources are those of `docs/zone-gates.md` (CF = Carbonite-Forever `ZoneConnections.lua`, line).

| Link | Kind | Ends | Source | Why the terrain misses it |
| --- | --- | --- | --- | --- |
| Talondeep Path | tunnel | Ashenvale 42.34, 70.96 - Stonetalon Mountains 78.21, 42.94 | CF 7 | Tunnel through the mountain |
| Azshara road | road | Ashenvale 94.56, 47.6 - Azshara 10.72, 75.27 | CF 9 | The regions on its two sides share no portal |
| Timbermaw Hold tunnel | tunnel | Felwood 64.97, 8.36 - Moonglade 35.77, 72.2 | CF 11 | Furbolg tunnel |
| Timbermaw Hold tunnel | tunnel | Felwood 64.97, 8.36 - Winterspring 27.96, 34.56 | CF 12 | Furbolg tunnel |
| Timbermaw Hold tunnel | tunnel | Moonglade 35.77, 72.2 - Winterspring 27.96, 34.56 | CF 61 | Furbolg tunnel |
| Orgrimmar front gate | gate | Durotar 45.54, 12.28 - Orgrimmar 52.49, 84.4 | CF 13 | Gate building; the regions on its two sides share no portal |
| Orgrimmar west gate | gate | Orgrimmar 18, 60.43 - The Barrens 63.88, 0 | CF 47 | The two zones share no portal once fragments under 1500 cells are dropped (they touched through such a fragment) |
| Great Lift | lift | The Barrens 44.15, 91.23 - Thousand Needles 31.92, 24.22 | CF 54 | Lift down the cliff |
| Thunder Bluff south lift | lift | Thunder Bluff 35.69, 63.08 - Mulgore 38.39, 40.73 | CF 64 | Lift up the mesa |
| Thunder Bluff north lift | lift | Thunder Bluff 51.17, 31.54 - Mulgore 39.54, 29.09 | CF 66 | Lift up the mesa |
| Thandol Span | bridge | Arathi Highlands 45.45, 89.06 - Wetlands 51.06, 11.95 | CF 5 | Bridge over the channel |
| Burning Steppes pass | path | Redridge Mountains 41.42, 6.56 - Burning Steppes 78.85, 82.5 | CF 24 | No walkable Burning Steppes ground within 160 yards of its end; the zones touch nowhere else |
| Blackrock Mountain | tunnel | Searing Gorge 34.81, 83.74 - Burning Steppes 31.83, 50.44 | CF 29 | Through the mountain's building model; the zones touch 900 yards away |
| Badlands pass | path | Searing Gorge 76.63, 56.67 - Badlands 1.09, 62.92 | CF 30 | The regions on its two sides share no portal; the zones touch 680 yards away |
| South Gate Pass | gate | Loch Modan 19.61, 62.81 - Dun Morogh 86.13, 51.16 | CF 32 | Gate building |
| North Gate Pass | gate | Loch Modan 19.23, 17.21 - Dun Morogh 84.37, 31.09 | CF 33 | Gate building |
| Dun Algaz | tunnel | Loch Modan 25.57, 10.47 - Wetlands 53.97, 70.33 | CF 35 | Tunnels; the zones touch only 1700 yards away |
| Duskwood bridge | bridge | Stranglethorn Vale 40.81, 4.19 - Duskwood 44.5, 87.51 | CF 15 | Bridge; the zones touch only 690 yards away |
| Plaguelands path | path | The Hinterlands 24.94, 45.71 - Western Plaguelands 65.48, 88.64 | CF 40 | The regions on its two sides share no portal |

Not linked, because the zone has no terrain of its own at the crossing:

- Ironforge gate and Undercity lifts: the cities are building models inside the mountain and under the ruins; their area ids never appear on the ground tiles, so Ironforge and Undercity have no region.
- Stormwind gate: the city stands on building models. Its four terrain regions are harbour and park ground 600 to 1200 yards from the gate, with no portal to Elwynn Forest.

Stage 2 must keep stops in these three cities on today's rules (zone gates or a free walk), since the grid has no region for them, or only regions nothing reaches.

The kinds come from the crossing descriptions in `docs/zone-gates.md`; the last column is what the terrain data shows, not checked in game.

## Comparison with Data/ZoneGates.lua

Generated by `--report` for build 1.60.1.71309. "Nearest" is the closest portal or link joining the same two zones, measured from the crossing's point in `Data/ZoneGates.lua`.

55 of 60 crossings have a portal or link of the same zone pair within 300 yards: 36 by a terrain portal, 19 by a hand link.

| Crossing | Zones | Nearest | Yards |
| --- | --- | --- | --- |
| Darkshore road | Darkshore - Ashenvale | portal | 57 |
| Talondeep Path | Ashenvale - Stonetalon Mountains | link Talondeep Path | 3 |
| Felwood road | Ashenvale - Felwood | portal | 112 |
| Azshara road | Ashenvale - Azshara | link Azshara road | 1 |
| Mor'shan road | Ashenvale - The Barrens | portal | 68 |
| Timbermaw Hold tunnel | Felwood - Moonglade | link Timbermaw Hold tunnel | 2 |
| Timbermaw Hold tunnel | Felwood - Winterspring | link Timbermaw Hold tunnel | 2 |
| Timbermaw Hold tunnel | Moonglade - Winterspring | link Timbermaw Hold tunnel | 1 |
| Orgrimmar front gate | Durotar - Orgrimmar | link Orgrimmar front gate | 2 |
| Southfury River bridge | Durotar - The Barrens | portal | 163 |
| Orgrimmar west gate | Orgrimmar - The Barrens | link Orgrimmar west gate | 3 |
| Stonetalon road | The Barrens - Stonetalon Mountains | portal | 555 |
| Desolace road | Desolace - Stonetalon Mountains | portal | 86 |
| Mulgore north path | Stonetalon Mountains - Mulgore | portal | 256 |
| Mulgore west path | Desolace - Mulgore | portal | 46 |
| Feralas road | Desolace - Feralas | portal | 210 |
| Thalanaar road | Feralas - Thousand Needles | portal | 43 |
| Great Lift | The Barrens - Thousand Needles | link Great Lift | 7 |
| Shimmering Flats road | Tanaris - Thousand Needles | portal | 164 |
| Un'Goro ramp | Tanaris - Un'Goro Crater | portal | 263 |
| Silithus pass | Un'Goro Crater - Silithus | portal | 310 |
| Shady Rest road | Dustwallow Marsh - The Barrens | portal | 72 |
| Mulgore road | The Barrens - Mulgore | portal | 87 |
| Darnassus gate | Teldrassil - Darnassus | portal | 36 |
| Thunder Bluff south lift | Mulgore - Thunder Bluff | link Thunder Bluff south lift | 1 |
| Thunder Bluff north lift | Mulgore - Thunder Bluff | link Thunder Bluff north lift | 2 |
| Arathi Hillsbrad road | Arathi Highlands - Hillsbrad Foothills | portal | 22 |
| Thandol Span | Arathi Highlands - Wetlands | link Thandol Span | 2 |
| Westfall road | Westfall - Elwynn Forest | portal | 97 |
| Stormwind gate | Elwynn Forest - Stormwind City | none | - |
| Redridge road | Elwynn Forest - Redridge Mountains | portal | 37 |
| Three Corners road | Duskwood - Redridge Mountains | portal | 36 |
| Deadwind road | Duskwood - Deadwind Pass | portal | 40 |
| Swamp road | Deadwind Pass - Swamp of Sorrows | portal | 43 |
| Blasted Lands pass | Blasted Lands - Swamp of Sorrows | portal | 25 |
| Burning Steppes pass | Redridge Mountains - Burning Steppes | link Burning Steppes pass | 1 |
| Riverglades west path | Redridge Mountains - Riverglades | portal | 14 |
| Riverglades east path | Redridge Mountains - Riverglades | portal | 13 |
| Riverglades path | Badlands - Riverglades | portal | 45 |
| Swamp of Sorrows path | Redridge Mountains - Swamp of Sorrows | portal | 29 |
| Blackrock Mountain | Searing Gorge - Burning Steppes | link Blackrock Mountain | 57 |
| Badlands pass | Searing Gorge - Badlands | link Badlands pass | 30 |
| Badlands road | Loch Modan - Badlands | portal | 26 |
| South Gate Pass | Loch Modan - Dun Morogh | link South Gate Pass | 1 |
| North Gate Pass | Loch Modan - Dun Morogh | link North Gate Pass | 2 |
| Ironforge gate | Ironforge - Dun Morogh | none | - |
| Dun Algaz | Loch Modan - Wetlands | link Dun Algaz | 3 |
| Duskwood river swim | Elwynn Forest - Duskwood | portal | 37 |
| Westfall bridge | Duskwood - Westfall | portal | 115 |
| Duskwood bridge | Stranglethorn Vale - Duskwood | link Duskwood bridge | 2 |
| Tarren Mill road | Alterac Mountains - Hillsbrad Foothills | portal | 85 |
| Dalaran road | Alterac Mountains - Hillsbrad Foothills | portal | 40 |
| Hillsbrad gate | The Hinterlands - Hillsbrad Foothills | portal | 217 |
| Plaguelands path | The Hinterlands - Western Plaguelands | link Plaguelands path | 0 |
| Plaguelands road | Alterac Mountains - Western Plaguelands | portal | 49 |
| The Bulwark | Tirisfal Glades - Western Plaguelands | portal | 34 |
| Thondroril River road | Eastern Plaguelands - Western Plaguelands | portal | 83 |
| Silverpine Hillsbrad road | Silverpine Forest - Hillsbrad Foothills | portal | 32 |
| Tirisfal road | Silverpine Forest - Tirisfal Glades | portal | 52 |
| Undercity lifts | Undercity - Tirisfal Glades | none | - |

Zone pairs joined by the terrain that Data/ZoneGates.lua does not list:

- Alterac Mountains - Silverpine Forest (3 portals or links)
- Alterac Mountains - Tirisfal Glades (1 portals or links)
- Azshara - Durotar (3 portals or links)
- Darkshore - Teldrassil (2 portals or links)
- Desolace - Shen'dralas (4 portals or links)
- Dun Morogh - Wetlands (2 portals or links)
- Dustwallow Marsh - Thousand Needles (3 portals or links)
- Feralas - Mulgore (1 portals or links)
- Riverglades - Swamp of Sorrows (3 portals or links)
- Stranglethorn Vale - Westfall (2 portals or links)

Zone pairs Data/ZoneGates.lua lists that the terrain does not join:

- Tirisfal Glades - Undercity
- Dun Morogh - Ironforge
- Elwynn Forest - Stormwind City

Reading the report:

- The 19 link matches are the hand links themselves, so they only show that each link landed at its crossing (within 60 yards). The terrain alone matches 36 crossings within 300 yards.
- Stonetalon road (555 yards) and Silithus pass (310 yards) are the same crossings: the portal lies 6 and 112 yards from the line between the two side points of `docs/zone-gates.md`, whose Barrens and Un'Goro points sit deep inside the pass.
- Stormwind gate, Ironforge gate and Undercity lifts have no match: see the cities above.
- The zone pairs only the terrain has are ground the slope test accepts: coasts and channels a player can swim (Darkshore - Teldrassil, Azshara - Durotar, Stranglethorn Vale - Westfall, Dustwallow Marsh - Thousand Needles) and mountain crests or edges under 50 degrees (Feralas - Mulgore, Dun Morogh - Wetlands, Alterac Mountains - Silverpine Forest and Tirisfal Glades, Riverglades - Swamp of Sorrows, Desolace - Shen'dralas). Which of them a player can really use is not checked in game; stage 2 needs a decision on them (a block list in `links.py`, or a cost for swimming) before the zone gates go.

## Data test

`.tools/tests/terrain_data_test.lua` checks, per continent: every grid row covers `cols` and names only existing regions; every portal and link joins two existing, different regions; every link costs at least its straight line; every distance list has one value per node pair, its nodes belong to the region, and each value is finite, at least the straight line (2 yards of rounding allowed) and at most 5 times the straight line plus 1000 yards (the data peaks at 4.0 times for points over 200 yards apart); every portal and link end is a distance node of its region whenever the region has a distance list or more than that one node; every region's zone is 0, a zone of that continent in `Data/ZoneGates.lua`, or Mount Hyjal or Shen'dralas on Kalimdor. Each of these checks is shown failing on a seeded copy (a zone of the other continent, an unknown region in the grid, a node left out, distances ten times too long). The Un'Goro check looks up the crater floor at HBD (-1300, -7300) (nearest region within 3 coarse cells) and requires its portals and links to reach Tanaris and Silithus and no other zone, with exactly two distance nodes and a walk of 2800 to 3400 yards between them (3064 for build 1.60.1.71309, 2577 in a straight line). `retaildata_test.lua` checks the file loads nothing on retail.

## Not verified

- Nothing is checked in game: the extra zone pairs above, the link kinds and whether the 50 degree limit matches the client's own walkable slope everywhere.
- Building models (cities, bridges, tunnels, ramps) are not read; where they carry the only way, a hand link is needed. The report finds the ones on listed crossings only.
- Distances are 2D grid paths through walkable cells and swims alike; height and swim speed do not count.
