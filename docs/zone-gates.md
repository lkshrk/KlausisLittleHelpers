# Zone gates data and sources

`Data/ZoneGates.lua` (`ns.Data.ZoneGates`) lists the walkable crossings between zones of Kalimdor (1414) and the Eastern Kingdoms (1415) in WoW Forever: 69 gates, 31 on Kalimdor and 38 on the Eastern Kingdoms, over 49 zones. The route planner walks between two listed zones only through a gate. Each gate is one point, given on one of its two zone maps as fractions (percent / 100). Names and descriptions are our own wording.

## Sources

- **CF**: Carbonite-Forever (https://github.com/Alexsir-Wolf/Carbonite-Forever), GPL-3.0, the same as KLH. `Carbonite/Data/camelot/ZoneConnections.lua` at commit 7de32a8ddf (2026-11-23), its WoW Forever data set. Each walk entry (`7|1|...`, both directions, both factions) gives a point on each side of the crossing in zone map percent. Primary source for every gate but the river swim, the four terrain-portal gates (KL, RG, LL, VB) and the two coast swims (BC, SB); the column says the line number. We keep the point on the map named in the Map column and list the other side for reference.
- **UM**: wago.tools `UiMap` for build 1.60.1.71037 (the WoW Forever build `Data/TaxiPaths.lua` uses), read from `https://wago.tools/db2/UiMap/csv?build=1.60.1.71037`. All 47 zone ids and names match a row whose `Type` is 3 (zone) and whose `ParentUiMapID` is 1414 or 1415, Riverglades included (`2548,Riverglades`, parent 1415, type 3). Capital cities are zones of their own there and get gates.
- **UW**: the Undercity building model of the client (`autogen-names/undercity/20736.wmo`, file 7675285, build 1.60.1.71346): its collision floor, read by `scripts/terrain/cityfloor.py`, runs from the canal ring up a tunnel to an open end at Tirisfal Glades 50.65, 71.54, 755 yards of walking from the Trade Quarter. Coordinates of the sewer gate.
- **JG**: joanasworld.com "1-15 Undead (Horde) - Tirisfal Glades & Silverpine Forest" (Classic): the sewer entrance at about Tirisfal 51, 73 and its inner end at about Undercity 46, 44. Confirms the sewer and both ends to the percent.
- **WW**: warcraft.wiki.gg "Duskwood (Classic)": Elwynn Forest and Duskwood share no road; the direct way is swimming the river south of Elwynn.
- **GG**: gamer-guides.com "Downstream Quest Guide: WoW Forever" (https://gamer-guides.com/warcraft-forever/downstream/): the Waterlogged Toolbox lies "on the riverbed where Elwynn meets Duskwood" at Elwynn 77.3, 86.9. Coordinates of the river swim.
- **WC**: wowcalc.net WoW Forever zone maps (https://wowcalc.net/en/forever/map/): the "How to get there" routes.
- **WHR**: Wowhead Forever "Riverglades Zone Overview" (2026-11-19), search summary: Riverglades is reached on foot by the road in the north of Redridge or the south of the Badlands.
- **CB**: chaosboost.com "How to Get to Desolace in WoW Forever": a new trail climbs northwest from Thunder Bluff to Skywatcher Plateau, crosses Stonetalon Pass at Camp Gev'rek and descends into northeast Desolace.
- **RD**: r/wowforever "New travel path between Mulgore and Stonetalon Mountains" (2026-10-14), title only.
- **KL**: kami-labs.fr "All 54 WoW Forever Maps Compared to Classic" (https://kami-labs.fr/en/wow-forever/cartes-de-wow-forever-comparees-classic/), citing the 720 Zone video of 2026-10-21 at about 5:12: "A new path runs along the east of Thousand Needles, from the south of Dustwallow Marsh to a freshly finished area above Shimmering Flats". The source also calls it a shortcut to Tanaris; the terrain shows no descent there, so no gate.
- **RG**: Warcraft Wiki "Riverglades" travel table ("By foot through Redridge Pass south of Bristle Hills, or by swimming south of Wheeler's Grange"); wowhandbook.com Swamp of Sorrows page ("there is a walking border between Riverglades and the swamp"); timesaver.gg Riverglades guide ("swim north from the swamp coast to the shore south of Wheeler's Grange").
- **LL**: Wowpedia "Alterac Mountains (Classic)" (Horde route: across the lake from Silverpine or the Undercity); WoW Forever City of Dalaran dungeon guides (wow-pro.com, howtovideogame.com): Horde reach the entrance by "a run and a short swim across the lake" from the Sepulcher; entrance at about Alterac 9, 60.
- **VB**: wowhandbook.com Shen'dralas page and the overgear.com and bytetavern.com guides: the Valley of Bones at Desolace's south end is the sole way in, entrance at Shen'dralas 21.2, 22.4, Nerlokh on the Desolace side at 58.4, 88.6; mountains wall the zone off from Feralas and Mulgore.
- **Terrain portal**: the gates sourced by KL, RG, LL and VB take their point from a portal of `Data/Maps/Terrain.lua` between the two zones, converted to zone map percent through `UiMapAssignment`. The source confirms only that the crossing exists, never the point. The points were taken from the data before its flat-ground fix; the regenerated portals lie 0 to 127 yards from them, well inside the 1000-yard range, so the points were not moved.
- **BC**: Barrens Chat "How to get to Winterspring" guide: the coast between Durotar and Azshara is swum.
- **SB**: Wowpedia "Stormwind to Booty Bay travel guide": the swim along the coast from Westfall into Stranglethorn Vale.
- **Terrain landfall**: the two coast swims (BC, SB) take their point from where the swim through the pair's terrain portal reaches the shore on the map named, measured on the 4.17-yard grid of `scripts/terrain/` (465 yards of water for the Durotar swim, 219 for the Westfall one). It is not a sourced coordinate; the source confirms only that the swim exists.
- **HY**: four WoW Forever Mount Hyjal guides that agree: conquestcapped.com "How to get to Mount Hyjal" (https://conquestcapped.com/guides/wow-forever/how-to-get-to-mount-hyjal/), raiddex.com "Mount Hyjal guide" (https://raiddex.com/en/wow-forever/guides/mount-hyjal-guide), mmonerds.com "Mount Hyjal guide" (https://mmonerds.com/guides/mount-hyjal-guide-wow-forever/) and timesaver.gg "Mount Hyjal zone guide" (https://timesaver.gg/blog/wow-forever-mount-hyjal-zone-guide). One way in on foot: from southern Winterspring through Darkwhisper Gorge (mouth at about Winterspring 59.9, 73.8) to a tunnel at the gorge's south-west tip, entered at Winterspring 50.2, 83.1 (ConquestCapped; RaidDex gives 51, 83.5) and left at Mount Hyjal 84.7, 73.3 in the Tainted Foothills. No way in from Felwood or Azshara. RaidDex on the way inside the zone: "The road to the summit runs in a loop: from the foothills west through Felblood Scar, then north past Mourning's Rest and east over Dae'gun." Zone 2482 itself is a `UiMap` row of type 3 under 1414 in the client tables of build 1.60.1.71346.
- **LP**: cmangos classic-db (https://github.com/cmangos/classic-db), `Full_DB/ClassicDB_1_12_1_z2815.sql.gz`, tables `gameobject` and `creature` (id, map, position_x, position_y, position_z): where the lift cars of Thunder Bluff and the Great Lift stand (entries 4170, 4171, 47296, 47297, 11898, 11899; `docs/terrain-routing.md`, Lifts) and the heights of the three cities' quest spawns (Cities). A database of the 2006 game, not WoW Forever data; used only for places the Forever client shows unchanged (the lift travel heights and the city floors agree with it).
- **US**: walked in WoW Forever by the user (2026-12-21): the lake shore south of the Ruins of Lordaeron joins Tirisfal Glades and Alterac Mountains on foot.
- **YT**: YouTube "How to get to Swamp of Sorrows from Redridge Mountains" (2023-12-17), title only: a walk from Redridge into the swamp predates Forever.

## Second sources for single-source gates

Each of these is in CF only for its coordinates. A second source confirms that the crossing exists, never its point.

| Gate | Confirms the crossing | Coordinates |
| --- | --- | --- |
| Riverglades west path, Riverglades east path (Redridge - Riverglades) | WHR (road north of Redridge); WC ("Fly to Lakeshire, head north-east into Riverglades") | single-source (CF) |
| Riverglades path (Badlands - Riverglades) | WHR (south of the Badlands); WC ("Fly to Kargath, head south-east into Riverglades") | single-source (CF) |
| Mulgore north path (Stonetalon - Mulgore) | RD; CB (the trail crosses Stonetalon Pass) | single-source (CF) |
| Mulgore west path (Desolace - Mulgore) | CB (the trail descends into northeast Desolace) | single-source (CF) |
| Swamp of Sorrows path (Redridge - Swamp of Sorrows) | YT | single-source (CF) |
| Dalaran road (second Alterac - Hillsbrad road) | none found | single-source (CF) |

## Left out

- Mount Hyjal (2482) is listed with one gate, the Darkwhisper Gorge tunnel (HY). CF's own walks for it are provisional ("check in game") and are not used.
- Shen'dralas (2652) is listed with one gate, the Valley of Bones (VB). CF's own provisional entry for it (Shen'dralas 75.4, 15.5 / Desolace 83.5, 85.5) is a different, unconfirmed point and is not used.
- Riverglades to Burning Steppes: one way only in CF (flags 6), not a two-way gate.
- Portals, boats, zeppelins and the Deeprun Tram: not walks.

## Islands

Teldrassil (1438) and Darnassus (1457) are linked to each other by the Darnassus gate and to no other zone: the island is reached by boat or portal only. `zonegates_data_test.lua` names them as the one exception to "each continent's gated zones form one connected component".

## Gates

A gate with `river = true` stands on a border that is a river along its whole length and can be swum anywhere, so the terrain model keeps every portal of that zone pair open instead of only those within 1000 yards of the gate (`docs/terrain-routing.md`, Runtime). Two gates carry it: the Southfury River bridge (Durotar - The Barrens: the Southfury River is the whole border) and the Duskwood river swim (Elwynn Forest - Duskwood: the river south of Elwynn, WW and GG). The gate model ignores the flag. The other swims (Wheeler's Grange, Lordamere Lake, the Durotar and Westfall coast swims) cross open water to one shore and keep the range.

| Gate | Zones | Map | x, y | Source | Description |
| --- | --- | --- | --- | --- | --- |
| Darkshore road | Darkshore - Ashenvale | Darkshore 1439 | 43.69, 94.7 | CF 6; other side Ashenvale 29.16, 14.99 | Road south out of Darkshore into northern Ashenvale |
| Talondeep Path | Ashenvale - Stonetalon Mountains | Ashenvale 1440 | 42.34, 70.96 | CF 7; other side Stonetalon Mountains 78.21, 42.94 | Tunnel from western Ashenvale to Stonetalon |
| Felwood road | Ashenvale - Felwood | Ashenvale 1440 | 55.85, 31.7 | CF 8; other side Felwood 54.91, 92.71 | Road north from Ashenvale into Felwood |
| Azshara road | Ashenvale - Azshara | Ashenvale 1440 | 94.56, 47.6 | CF 9; other side Azshara 10.72, 75.27 | Road east past Forest Song into Azshara |
| Mor'shan road | Ashenvale - The Barrens | Ashenvale 1440 | 68.63, 86.25 | CF 10; other side The Barrens 48.44, 11.33 | Road south past Mor'shan Rampart into the Barrens |
| Timbermaw Hold tunnel | Felwood - Moonglade | Felwood 1448 | 64.97, 8.36 | CF 11; other side Moonglade 35.77, 72.2 | Furbolg tunnel joining Felwood, Moonglade and Winterspring; the Timbermaw standing it needs is not modelled |
| Timbermaw Hold tunnel | Felwood - Winterspring | Felwood 1448 | 64.97, 8.36 | CF 12; other side Winterspring 27.96, 34.56 | Furbolg tunnel joining Felwood, Moonglade and Winterspring; the Timbermaw standing it needs is not modelled |
| Timbermaw Hold tunnel | Moonglade - Winterspring | Moonglade 1450 | 35.77, 72.2 | CF 61; other side Winterspring 27.96, 34.56 | Furbolg tunnel joining Felwood, Moonglade and Winterspring; the Timbermaw standing it needs is not modelled |
| Darkwhisper Gorge tunnel | Winterspring - Mount Hyjal | Winterspring 1452 | 50.2, 83.1 | HY; other side Mount Hyjal 84.7, 73.3 | Tunnel at the south-west tip of Darkwhisper Gorge, the only way into Mount Hyjal on foot |
| Orgrimmar front gate | Durotar - Orgrimmar | Durotar 1411 | 45.54, 12.28 | CF 13; other side Orgrimmar 52.49, 84.4 | Main gate of Orgrimmar onto Durotar |
| Southfury River bridge (`river`) | Durotar - The Barrens | Durotar 1411 | 37.2, 43 | CF 14; other side The Barrens 60.8, 19.8 | Bridge over the Southfury River to the Barrens |
| Orgrimmar west gate | Orgrimmar - The Barrens | Orgrimmar 1454 | 18, 60.43 | CF 47; other side The Barrens 63.88, 0 | Western gate of Orgrimmar onto the northern Barrens |
| Stonetalon road | The Barrens - Stonetalon Mountains | The Barrens 1413 | 39.42, 29.68 | CF 48; other side Stonetalon Mountains 82.78, 96.94 | Pass west from the Barrens into Stonetalon |
| Desolace road | Desolace - Stonetalon Mountains | Desolace 1443 | 53.4, 5.52 | CF 49; other side Stonetalon Mountains 30.21, 75.61 | Road north from Desolace into Stonetalon |
| Mulgore north path | Stonetalon Mountains - Mulgore | Stonetalon Mountains 1442 | 73, 99.1 | CF 50; other side Mulgore 40.7, 12.9 | Path between southern Stonetalon and northern Mulgore (Forever) |
| Mulgore west path | Desolace - Mulgore | Desolace 1443 | 80.7, 37.4 | CF 51; other side Mulgore 32, 22.5 | Path between eastern Desolace and western Mulgore (Forever) |
| Feralas road | Desolace - Feralas | Desolace 1443 | 40.91, 90.72 | CF 52; other side Feralas 45.45, 2.82 | Road south from Desolace into Feralas |
| Thalanaar road | Feralas - Thousand Needles | Feralas 1444 | 89.1, 41.14 | CF 53; other side Thousand Needles 7.98, 10.93 | Road east through Thalanaar into Thousand Needles |
| Great Lift | The Barrens - Thousand Needles | The Barrens 1413 | 44.15, 91.23 | CF 54; other side Thousand Needles 31.92, 24.22 | Lift down from the Barrens into Thousand Needles |
| Shimmering Flats road | Tanaris - Thousand Needles | Tanaris 1446 | 50.68, 24.29 | CF 55; other side Thousand Needles 74.24, 93.62 | Road from the Shimmering Flats south into Tanaris |
| Un'Goro ramp | Tanaris - Un'Goro Crater | Tanaris 1446 | 27.08, 57.2 | CF 56; other side Un'Goro Crater 71.44, 77.23 | Ramp down from western Tanaris into the crater |
| Silithus pass | Un'Goro Crater - Silithus | Un'Goro Crater 1449 | 29.43, 22.42 | CF 57; other side Silithus 83.68, 14.26 | Pass from northwest Un'Goro into Silithus |
| Shady Rest road | Dustwallow Marsh - The Barrens | Dustwallow Marsh 1445 | 30.02, 47.11 | CF 58; other side The Barrens 49.53, 78.41 | Road east from the Barrens past Shady Rest Inn |
| Mulgore road | The Barrens - Mulgore | The Barrens 1413 | 41.87, 58.62 | CF 59; other side Mulgore 64.27, 63.73 | Road from Camp Taurajo west into Mulgore |
| Darnassus gate | Teldrassil - Darnassus | Teldrassil 1438 | 36.32, 54.38 | CF 63; other side Darnassus 85.73, 35.93 | Path from the Teldrassil forest into Darnassus |
| Thunder Bluff south lift | Mulgore - Thunder Bluff | Thunder Bluff 1456 | 35.69, 63.08 | CF 64; other side Mulgore 38.39, 40.73 | Lift between Mulgore and the southwest rise of Thunder Bluff |
| Thunder Bluff north lift | Mulgore - Thunder Bluff | Thunder Bluff 1456 | 51.17, 31.54 | CF 66; other side Mulgore 39.54, 29.09 | Lift between Mulgore and the north rise of Thunder Bluff |
| Dustwallow south path | Dustwallow Marsh - Thousand Needles | Thousand Needles 1441 | 93.33, 19.31 | KL; terrain portal; other side Dustwallow Marsh 67.9, 71.4 | North end of the new path along the east of Thousand Needles, on the south-east coast of Dustwallow Marsh (Forever). Which terrain portal is the path's end is inferred from `Data/Maps/Terrain.lua` and agrees with the client's minimap tiles (build 1.60.1.71542, 2026-12-19) |
| Dustwallow path west branch | Dustwallow Marsh - Thousand Needles | Thousand Needles 1441 | 71.2, 50.2 | KL; terrain portal; other side Dustwallow Marsh 49.4, 97.3 | Where the path meets the rest of Thousand Needles, across the southern tip of the Dustwallow Marsh map (Forever). Inferred from the terrain; agrees with the client's minimap tiles (build 1.60.1.71542, 2026-12-19) |
| Valley of Bones | Desolace - Shen'dralas | Shen'dralas 2652 | 21, 19.5 | VB; terrain portal; other side Desolace 58.7, 87.4 | The only way into Shen'dralas, from the south end of Desolace (Forever) |
| Durotar coast swim | Azshara - Durotar | Azshara 1447 | 44.9, 96.4 | BC; terrain landfall; other side Durotar 65.7, -6.7 (off the map's north edge) | Swim along the coast between the north of Durotar and the south shore of Azshara |
| Arathi Hillsbrad road | Arathi Highlands - Hillsbrad Foothills | Arathi Highlands 1417 | 20.34, 29.73 | CF 4; other side Hillsbrad Foothills 81.96, 56.91 | Road west from Arathi into Hillsbrad |
| Thandol Span | Arathi Highlands - Wetlands | Arathi Highlands 1417 | 45.45, 89.06 | CF 5; other side Wetlands 51.06, 11.95 | Bridges over the Thandol channel |
| Westfall road | Westfall - Elwynn Forest | Westfall 1436 | 60.9, 19 | CF 17; other side Elwynn Forest 22.3, 78.2 | Road west from Elwynn into Westfall |
| Stormwind gate | Elwynn Forest - Stormwind City | Elwynn Forest 1429 | 32.33, 49.86 | CF 18; other side Stormwind City 76.42, 94.63 | Main gate of Stormwind onto Elwynn |
| Redridge road | Elwynn Forest - Redridge Mountains | Elwynn Forest 1429 | 93.21, 72.27 | CF 19; other side Redridge Mountains 3.86, 71.9 | Road east from Elwynn into Redridge |
| Three Corners road | Duskwood - Redridge Mountains | Duskwood 1431 | 93.75, 11.43 | CF 20; other side Redridge Mountains 2.01, 89.26 | Road south from Three Corners over the bridge into Duskwood |
| Deadwind road | Duskwood - Deadwind Pass | Duskwood 1431 | 89.88, 41.25 | CF 21; other side Deadwind Pass 33.05, 35.96 | Road east from Darkshire into Deadwind Pass |
| Swamp road | Deadwind Pass - Swamp of Sorrows | Deadwind Pass 1430 | 58.29, 41.44 | CF 22; other side Swamp of Sorrows 5.84, 60.78 | Road east out of Deadwind Pass into the Swamp of Sorrows |
| Blasted Lands pass | Blasted Lands - Swamp of Sorrows | Blasted Lands 1419 | 52.03, 5.6 | CF 23; other side Swamp of Sorrows 33.83, 66.07 | Pass south from the swamp into the Blasted Lands |
| Burning Steppes pass | Redridge Mountains - Burning Steppes | Redridge Mountains 1433 | 41.42, 6.56 | CF 24; other side Burning Steppes 78.85, 82.5 | Path north from Redridge into the Burning Steppes |
| Riverglades west path | Redridge Mountains - Riverglades | Redridge Mountains 1433 | 45.22, 8.11 | CF 25; other side Riverglades 16.1, 68.1 | Path north from Redridge into the Riverglades (Forever) |
| Riverglades east path | Redridge Mountains - Riverglades | Redridge Mountains 1433 | 66.62, 18.71 | CF 26; other side Riverglades 25.5, 73 | Second path from Redridge into the Riverglades (Forever) |
| Riverglades path | Badlands - Riverglades | Badlands 1418 | 54.7, 90.5 | CF 38; other side Riverglades 32.1, 30.4 | Path south from the Badlands into the Riverglades (Forever) |
| Swamp of Sorrows path | Redridge Mountains - Swamp of Sorrows | Redridge Mountains 1433 | 96.62, 68.81 | CF 28; other side Swamp of Sorrows 67, 0.41 | Path from eastern Redridge into the Swamp of Sorrows (Forever) |
| Blackrock Mountain | Searing Gorge - Burning Steppes | Searing Gorge 1427 | 34.81, 83.74 | CF 29; other side Burning Steppes 31.83, 50.44 | Through Blackrock Mountain between the two zones |
| Badlands pass | Searing Gorge - Badlands | Searing Gorge 1427 | 76.63, 56.67 | CF 30; other side Badlands 1.09, 62.92 | Pass east from Searing Gorge into the Badlands |
| Badlands road | Loch Modan - Badlands | Loch Modan 1432 | 47.19, 80.82 | CF 31; other side Badlands 49.36, 7.97 | Road south from Loch Modan into the Badlands |
| South Gate Pass | Loch Modan - Dun Morogh | Loch Modan 1432 | 19.61, 62.81 | CF 32; other side Dun Morogh 86.13, 51.16 | Main road through the south gate between Dun Morogh and Loch Modan |
| North Gate Pass | Loch Modan - Dun Morogh | Loch Modan 1432 | 19.23, 17.21 | CF 33; other side Dun Morogh 84.37, 31.09 | Northern gate pass between Dun Morogh and Loch Modan |
| Ironforge gate | Ironforge - Dun Morogh | Ironforge 1455 | 21.62, 77.79 | CF 34; other side Dun Morogh 53.4, 35.01 | Gate of Ironforge onto Dun Morogh |
| Dun Algaz | Loch Modan - Wetlands | Loch Modan 1432 | 25.57, 10.47 | CF 35; other side Wetlands 53.97, 70.33 | Pass and tunnels north from Loch Modan into the Wetlands |
| Duskwood river swim (`river`) | Elwynn Forest - Duskwood | Elwynn Forest 1429 | 77.3, 86.9 | GG (the riverbed where Elwynn meets Duskwood); WW names the swim; CF has a commented-out crossing on the same border (Elwynn 94.2, 81.9) | Swim across the river on the southern border of Elwynn |
| Westfall bridge | Duskwood - Westfall | Duskwood 1431 | 10.6, 63.8 | CF 16; other side Westfall 68.9, 63 | Bridge west from Duskwood into Westfall |
| Duskwood bridge | Stranglethorn Vale - Duskwood | Stranglethorn Vale 1434 | 40.81, 4.19 | CF 15; other side Duskwood 44.5, 87.51 | Road north from Stranglethorn over the bridge into Duskwood |
| Tarren Mill road | Alterac Mountains - Hillsbrad Foothills | Alterac Mountains 1416 | 51.2, 65.6 | CF 36; other side Hillsbrad Foothills 55.5, 16.6 | Road north from Tarren Mill into Alterac |
| Dalaran road | Alterac Mountains - Hillsbrad Foothills | Alterac Mountains 1416 | 23.6, 87.2 | CF 37; other side Hillsbrad Foothills 30.4, 27.9 | Road between western Alterac and Hillsbrad near Dalaran |
| Hillsbrad gate | The Hinterlands - Hillsbrad Foothills | The Hinterlands 1425 | 9.66, 55.77 | CF 39; other side Hillsbrad Foothills 85.06, 31.27 | Western entrance of the Hinterlands from Hillsbrad |
| Plaguelands path | The Hinterlands - Western Plaguelands | The Hinterlands 1425 | 24.94, 45.71 | CF 40; other side Western Plaguelands 65.48, 88.64 | Path between the Hinterlands and the Western Plaguelands |
| Plaguelands road | Alterac Mountains - Western Plaguelands | Alterac Mountains 1416 | 80.66, 36.42 | CF 41; other side Western Plaguelands 44.05, 86.19 | Road north from Alterac into the Western Plaguelands |
| The Bulwark | Tirisfal Glades - Western Plaguelands | Tirisfal Glades 1420 | 84.09, 70.49 | CF 42; other side Western Plaguelands 28.62, 57.46 | Road east from Tirisfal through the Bulwark |
| Thondroril River road | Eastern Plaguelands - Western Plaguelands | Eastern Plaguelands 1423 | 6.29, 55.8 | CF 43; other side Western Plaguelands 69.67, 50.24 | Road across the Thondroril River |
| Silverpine Hillsbrad road | Silverpine Forest - Hillsbrad Foothills | Silverpine Forest 1421 | 66.36, 79.8 | CF 44; other side Hillsbrad Foothills 14.35, 46.2 | Road southeast from Silverpine into Hillsbrad |
| Tirisfal road | Silverpine Forest - Tirisfal Glades | Silverpine Forest 1421 | 67.56, 5.45 | CF 45; other side Tirisfal Glades 54.14, 75.77 | Road north from Silverpine into Tirisfal |
| Undercity lifts | Undercity - Tirisfal Glades | Tirisfal Glades 1420 | 61.86, 64.95 | CF 46 (its Tirisfal side; the other side is Undercity 66.01, 36.85) | The entrance of the Ruins of Lordaeron; the way through the ruins and the lift ride down to the Trade Quarter are measured in `Data/Maps/Cities.lua` (`docs/terrain-routing.md`, Cities) |
| Undercity sewer | Undercity - Tirisfal Glades | Tirisfal Glades 1420 | 50.65, 71.54 | UW; JG | The sewer mouth west of the Ruins of Lordaeron, beside the Scarlet watchtower; the tunnel joins the canal ring at Undercity 46, 44 |
| Wheeler's Grange swim | Riverglades - Swamp of Sorrows | Riverglades 2548 | 52.4, 96.9 | RG; terrain portal | Swim between the swamp coast and the shore south of Wheeler's Grange (Forever) |
| Lordamere Lake swim | Silverpine Forest - Alterac Mountains | Silverpine Forest 1421 | 71.8, 39.3 | LL; terrain portal | Swim across Lordamere Lake between Silverpine and the Dalaran shore |
| Lordaeron lake shore | Tirisfal Glades - Alterac Mountains | Tirisfal Glades 1420 | 66.0, 82.0 | US | The open shore south of the Ruins of Lordaeron, along the lake into Alterac |
| Westfall coast swim | Westfall - Stranglethorn Vale | Westfall 1436 | 45.4, 97.4 | SB; terrain landfall; other side Stranglethorn Vale 12.9, 12.0 | Swim along the coast between the south of Westfall and the north-west of Stranglethorn Vale |
