# Library Books data and sources

`Features/Books/Data/Books.lua` (`ns.Data.Books`) holds the 40 library books, their 31 zones and the four milestone quests. Coordinates are fractions (percent / 100). Every value names its source. Hint texts are our own wording of facts the sources agree on; no text is copied. `scripts/books-check.py <QuestieDB_Forever.toc>` compares quest, item, object and object spawns with the installed QuestieDB; it prints one line per difference and exits 1 on any. Hand-in NPCs are not stored: a later task reads them from QuestieDB at run time.

## Sources

- **QDB**: QuestieDB for Forever, installed copy (`QuestieDB_Forever.toc` metadata, decoded read only; `src/corrections/Forever/foreverQuestFixes.lua`). License GPL-3.0, the same as KLH. Gives quest id, book item id (item `startQuest`), container object id (item `objectDrops`, quest `startedBy`), object spawns (area id and x, y in zone map percent) and the hand-in NPC per faction. Primary source for ids and coordinates.
- **FDB**: ForeverDB.net cache, build 1.60.1.71309 (read only). Quest level, side, hand-in NPC position. Its starters come from QuestieDB, so it is not independent for starters (vault pitfall "ForeverDB list omits records"). 33 of the 38 live book quests are in its list; the missing ones are list omissions, not proof of absence.
- **WH**: Wowhead Forever guide "Collecting Library Books: Locations and Rewards", updated 2026-12-01 (https://www.wowhead.com/forever/guide/library-book-locations-and-rewards). Coordinates, container names, rewards, librarians.
- **MG**: method.gg "WoW Forever: All Library Books Locations and Rewards", 2026-11-08 (https://www.method.gg/wow-forever/wow-forever-all-library-books-locations-and-rewards). Placement descriptions, path starts.
- **MM**: mmonster.co library books guide, as of 2026-11-24 (https://mmonster.co/wow-forever/guides/library-books). Tiers, "no quest" books, faction claims, placement descriptions.
- **LB**: the "Library Books" addon by Taraezor, v4.08 (installed). "All Rights Reserved": used only to cross-check, never copied. Not a primary source for any value.
- **BF**: the "Books Forever" CurseForge page (https://www.curseforge.com/wow/addons/books-forever). Feature reference only; no data read (no license stated).

Zone to map id: FDB `uiMapId` per zone name (all 31 zones resolved). Continents: Kalimdor 1414, Eastern Kingdoms 1415 (classic uiMap ids, as FDB uses).

## Hand-in NPCs

Reference only; the data file has no hand-in fields.

| Who | Side | NPC id | Map | x, y | Source |
| --- | --- | --- | --- | --- | --- |
| Garion Wendell, librarian | Alliance | 211033 | Stormwind City 1453 | 49.0, 86.4 | WH; FDB 48.9, 86.5 |
| Owen Thadd, librarian | Horde | 211022 | Undercity 1458 | 74.0, 32.4 | WH; FDB (QDB) 73.4, 33.0 |
| Jennea Cannon (level 60 books) | Alliance | 5497 | Stormwind City 1453 | 49.6, 85.8 | QDB finisher of 84395-84402; FDB position |
| Oran Snakewrithe (level 60 books) | Horde | 7825 | Undercity 1458 | unknown | QDB finisher; position not in FDB, to fill from QDB NPC spawns at build time |

WH: "Try to hand in your level 60 books to the Mage Trainer next to the Librarian if the Librarian does not take them." MM: the quest data names Jennea Cannon and Oran Snakewrithe; who takes them live is open.

## Milestone quests

| Books | Quest | Min level | Source |
| --- | --- | --- | --- |
| 10 | 78150 Friend of the Library | none | WH, QDB, MM |
| 20 | 79536 Greater Friend of the Library | 20 | WH, QDB; level MG and MM |
| 25 | 82208 Greater Friend of the Library | 35 (MM) or 30 (MG) | WH, QDB; level disputed |
| 35 | 84394 Greater Friend of the Library | unknown | WH only; not in QDB or FDB |

QDB objective text of 78150: hand in 10 books; books can be handed in one at a time.

## Books

Columns: tier = quest level (FDB). Coordinates are QDB unless the note says otherwise; other sources listed when they agree within 0.5, else under Disputes. Status `live` = has a Forever hand-in quest; `notLive` = no Forever quest.

| # | Book | Quest | Item | Object | Tier | Zone (map) | x, y | Status | Agrees |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Archmage Antonidas: The Unabridged Autobiography | 79091 | 203754 | 386691 | 20 | Ironforge (1455) | 76.0, 10.4 | live | WH, MG, MM |
| 2 | Archmage Theocritus' Research Journal | 79092 | 203755 | 386759 | 20 | Elwynn Forest (1429) | 65.4, 70.1 | live | WH, MG, MM |
| 3 | The Lessons of Ta'zo | 79094 | 207972 | 405149 | 20 | Orgrimmar (1454) | 38.7, 78.4 | live | WH, MG, MM |
| 4 | The Apothecary's Metaphysical Primer | 79095 | 208185 | 405879 | 20 | Tirisfal Glades (1420) | 59.42, 52.29 | live | WH, MG, MM |
| 5 | Baxtan: On Destructive Magics | 79097 | 208800 | 407566 | 20 | The Barrens (1413) | 62.7, 36.3 | live | WH, MG, MM |
| 6 | Rumi of Gnomeregan: The Collected Works | 79093 | 208860 | 408014 | 20 | Loch Modan (1432) | 35.6, 48.9 | live | MG, MM; second spot below |
| 7 | Nar'thalas Almanac, Vol. 74 | 78124 | 209843 | 409496 | 20 | Darkshore (1439) | 59.6, 22.2 | live | WH, MG, MM |
| 8 | The Dalaran Digest, Vol. 23 | 78127 | 209844 | 409501 | 20 | Silverpine Forest (1421) | 63.5, 63.2 | live | WH, MG, MM |
| 9 | Bewitchments and Glamours | 78142 | 209845 | 409562 | 20 | Westfall (1436) | 45.4, 70.4 | live | WH, MG, MM |
| 10 | Secrets of the Dreamers | 78143 | 209846 | 409692 | 20 | The Barrens (1413) | 49.3, 33.04 | live | disputed |
| 11 | Arcanic Systems Manual | 78145 | 209847 | 409700 | 20 | The Barrens (1413) | 56.3, 8.8 | live | WH, MG, MM |
| 12 | Goaz Scrolls | 78146 | 209848 | 409717 | 20 | Wetlands (1437) | 33.6, 47.9 | live | WH, MG, MM |
| 13 | Crimes Against Anatomy | 78147 | 209849 | 409735 | 20 | Duskwood (1431) | 16.7, 28.4 | live | WH, MG, MM |
| 14 | Runes of the Sorcerer-Kings | 78148 | 209850 | 409731 | 20 | Loch Modan (1432) | 77.4, 14.0 | live | WH, MG, MM |
| 15 | Fury of the Land | 78149 | 209851 | 409711 | 20 | Stonetalon Mountains (1442) | 74.4, 85.7 | live | WH, MG, MM |
| 16 | Ataeric: On Arcane Curiosities | 79096 | 210177 | 410299 | 20 | Silverpine Forest (1421) | 43.4, 41.2 | live | WH, MM |
| 17 | Basilisks: Should Petrification be Feared? | 79535 | 213165 | 421526 | 35 | Stranglethorn Vale (1434) | 41.52, 50.84 | live | WH, MG, MM |
| 18 | Geomancy: The Stone-Cold Truth | 79947 | 215683 | 423895 | 35 | Thousand Needles (1441) | 34.4, 40.1 | live | WH, MG, MM |
| 19 | Defensive Magics 101 | 79948 | 215815 | 423896 | 35 | Alterac Mountains (1416) | 48.4, 57.6 | live | WH, MG, MM |
| 20 | A Web of Lies: Debunking Myths and Legends | 79949 | 215816 | 423897 | 35 | Arathi Highlands (1417) | 73.6, 65.2 | live | WH, MG, MM |
| 21 | Demons and You | 79950 | 215817 | 423898 | 35 | Desolace (1443) | 55.0, 26.2 | live | WH, MG, MM |
| 22 | Mummies: A Guide to the Unsavory Undead | 79951 | 215820 | 423899 | 35 | Badlands (1418) | 56.7, 39.9 | live | WH, MG, MM |
| 23 | RwlRwlRwlRwl! | 79952 | 215822 | 423900 | 35 | Dustwallow Marsh (1445) | 57.2, 20.8 | live | WH, MG, MM |
| 24 | A Luddite's Guide to Caring for Your Demonic Pet | 79953 | 215824 | 423901 | 35 | Swamp of Sorrows (1435) | 61.5, 22.5 | notLive | WH 61.4, 22.4; MM 61.0, 22.0 |
| 25 | Sanguine Sorcery | 81947 | 220345 | 441247 | 45 | Swamp of Sorrows (1435) | 70.0, 51.0 | live | WH; MG 70.2, 51.9; MM 70.1, 51.8 |
| 26 | Legends of the Tidesages | 81949 | 220346 | 441248 | 45 | Tanaris (1446) | 72.65, 47.81 | live | WH, MG, MM |
| 27 | The Liminal and the Arcane | 81951 | 220347 | 441249 | 45 | Feralas (1444) | 50.6, 15.7 | notLive | WH, MM |
| 28 | Everyday Etiquette | 81952 | 220348 | 441250 | 45 | Azshara (1447) | 20.7, 62.0 | live | WH, MG, MM |
| 29 | Stonewrought Design | 81953 | 220349 | 441251 | 45 | Burning Steppes (1428) | 28.96, 28.93 | live | WH, MM; MG 31.1, 30.1 (mountain entrance) |
| 30 | Venomous Journeys | 81954 | 220350 | 441252 | 45 | The Hinterlands (1425) | 36.0, 72.8 | live | WH, MG, MM |
| 31 | A Mind of Metal | 81955 | 220352 | 441253 | 45 | Searing Gorge (1427) | 37.8, 49.3 | live | WH, MG, MM |
| 32 | Conjurer's Codex | 81956 | 220353 | 441254 | 45 | Blasted Lands (1419) | 55.4, 32.2 | live | WH, MM |
| 33 | Undead Potatoes | 84395 | 228132 | 463213 | 60 | Western Plaguelands (1422) | 38.2, 54.6 | live | WH, MG, MM |
| 34 | Magma or Lava? | 84396 | 228133 | 463206 | 60 | Burning Steppes (1428) | 26.4, 24.45 | live | disputed |
| 35 | Northern Kalimdor - A Comprehensive Guide | 84397 | 228134 | 463209 | 60 | Felwood (1448) | 65.2, 3.3 | live | WH, MG, MM |
| 36 | A Study of the Light | 84398 | 228135 | 463207 | 60 | Eastern Plaguelands (1423) | 71.86, 48.27 | live | WH, MG, MM |
| 37 | Ka-Boom! | 84399 | 228136 | 463214 | 60 | Winterspring (1452) | 60.7, 37.7 | live | WH, MG, MM |
| 38 | The Knight and the Lady | 84400 | 228138 | 463208 | 60 | Eastern Plaguelands (1423) | 47.3, 42.23 | live | WH, MG, MM |
| 39 | Scourge: Undead Menace or Misunderstood? | 84401 | 228140 | 463212 | 60 | Eastern Plaguelands (1423) | 26.43, 15.13 | live | MG, MM; WH stale |
| 40 | Necromancy 101 | 84402 | 228141 | 463211 | 60 | Western Plaguelands (1422) | 69.41, 72.84 | live | WH, MG, MM |

Counts: 40 books with id, zone and coordinates (all 40); 38 live, 2 notLive. Hand-in for 1-32 at the librarian, 33-40 at Jennea Cannon or Oran Snakewrithe (QDB).

Ids: quest -> item -> object chain checked in QDB for every live book (item `startQuest` = the quest, item `objectDrops` = the object, object quest list = the quest). notLive books: QDB item 215824 has no start quest and no object link; item 220347 links its object but no start quest.

## Extra spots and path starts

| Book | Kind | Map | x, y | Source |
| --- | --- | --- | --- | --- |
| 6 Rumi of Gnomeregan | second spot, Sentinel Hill inn | Westfall 1436 | 52.7, 53.8 | QDB (second object spawn); WH lists only this spot; MG: "the same book, only counts as one"; LB v4.08 drops it ("didn't make it into Forever") |
| 10 Secrets of the Dreamers | cave mouth (Cavern of Mists) | The Barrens 1413 | 46.0, 36.5 | MG, MM |
| 17 Basilisks | path start | Stranglethorn Vale 1434 | 37.1, 48.8 | MG |
| 18 Geomancy | path start | Thousand Needles 1441 | 31.9, 38.5 | MG; MM 31.0, 37.0 |
| 22 Mummies | path start | Badlands 1418 | 56.0, 45.0 | MM |
| 29, 34 Blackrock Mountain books | mountain entrance | Burning Steppes 1428 | 31.1, 30.1 | MG |

## Hints

The hint column of the data file, in our own wording; the sources are in brackets.

1. Hall of Explorers, on the large centre table. (MG, MM)
2. Tower of Azora, on a table about halfway up. Nothing to fight. (MG "third floor", MM)
3. A large stone tablet with red writing against the wall, near the mage trainers; click it to copy the book. (MG, MM)
4. Brill, on the shelf of the alchemy shop as you enter. (MG, MM)
5. Ratchet, in the engineering building near Gazlowe, on the table behind the flight master. (MG, MM)
6. Thelsamar inn, upper floor, on the table. Also reported at the Sentinel Hill inn in Westfall; either copy counts once. (MG, MM)
7. Ruins of Mathystra, down the stairs, before the flooded bottom floor. (MG, MM)
8. Ambermill, main hall inside the walls, on the shelf facing the entrance. (MG, MM)
9. Moonbrook, the first house as you enter from the east. (MG, MM)
10. In the Cavern of Mists, the cave with the Wailing Caverns portal; at the far side, outside the dungeon. Cave mouth at 46.0, 36.5. (MG, MM)
11. The Sludge Fen, control room at the top of the oil rig. (MG, MM)
12. Whelgar's Excavation Site, lowest level, keep right; an urn. (MG, MM)
13. Raven Hill crypt, western entrance, down the stairs to the last room, on a bench. The undead there are high level. (MG, MM)
14. Mo'grosh Stronghold, the ogre cave; take the left passage. (MG, MM)
15. Grimtotem Post, on a barrel in the tent next to the large totem. (MG, MM)
16. The Sepulcher, on a table. (MM)
17. Crystalvein Mine area, on a large table outside the basilisk cave; path starts at 37.1, 48.8. (MG, MM)
18. Darkcloud Pinnacle, inside the largest hut, left side; ramps and rope bridges lead up from 31.9, 38.5. (MG, MM)
19. Gallows' Corner, inside the first ogre tower, on a crate. One level 40 ogre guards the room. (MG, MM)
20. Witherbark Village, east side, beside a tent entrance near the mountain. (MG, MM)
21. Thunder Axe Fortress, in the large inner building, on a bench by a cauldron. (MG, MM)
22. A crypt high on the mesa; climb past the dwarf camp, path starts near 56.0, 45.0. (MG, MM)
23. Witch Hill murloc camp, on the ground by the camp's east side. (MG "furnace in the middle", MM "east edge"; see Disputes)
24. Not in Forever yet: no hand-in quest. The cage at Fallow Sanctuary was reported empty. (MM)
25. On the top level of the Temple of Atal'Hakkar, at the back. (MG)
26. Lost Rigger Cove, on a bookshelf in the middle of the three pirate buildings. (MG)
27. Not in Forever yet: no hand-in quest; a player found no book here. (MM)
28. North of the Azshara flight point, before the ruins; on a crate in the Haldarr camp. (MG; LB agrees)
29. Inside Blackrock Mountain, outside the dungeons: the tomb next to Franclorn Forgewright, near the meeting stone. (MG, MM)
30. Inside the half-circle wall of the first pyramid on the left, guarded by one mob on the wall. (MG)
31. Inside a tent with a Dark Iron dwarf beside it. (MG)
32. Gap: no placement description in an independent source. Coordinates only.
33. Felstone Field, upper floor of the house beside the barn. One mob guards it. (MG, MM)
34. Inside Blackrock Mountain, past Lothos Riftwaker, before the mobs of the main Blackrock Depths area. (MG, MM)
35. Timbermaw Hold tunnel, about halfway, left of the bridge above the vendor. (MG, MM)
36. Light's Hope Chapel, back left corner. (MG, MM)
37. Everlook, on the shelf in the alchemy building. (MG, MM)
38. The burnt house by the lake; bats patrol. (MG)
39. On the table by the gallows on the zone side of the Stratholme bridge, outside the dungeon. (MG, MM)
40. On the roof level of the Scholomance building on Caer Darrow, outside the dungeon. No enemies. (MG, MM)

Hints sourced: 37 of 40 described (2 of them notLive), 1 gap (32).

## Disputes

- **10 Secrets of the Dreamers.** QDB 49.3, 33.04 on The Barrens; WH and MG give 52.8, 54.7 on a cave map; MG and MM give the cave mouth 46.0, 36.5 on The Barrens. Plan: map point = QDB, path start = cave mouth, hint says where in the cave. Settle the map point with another source (for example the Wowhead world map tool's book layer); do not ask the user to check in game.
- **34 Magma or Lava?** QDB 26.4, 24.45; WH 29.6, 28.2; MG 31.1, 30.1 (the mountain entrance); MM 48.4, 63.6 on a Blackrock Mountain map. Plan: QDB point plus the entrance path start.
- **39 Scourge.** WH 31.3, 21.0 is the old Eastern Plaguelands map (Forever redrew the zone, MM). QDB, MG and MM agree on about 26.5, 15.
- **6 Rumi.** One or two spots (see above). Plan: two spots, primary Loch Modan.
- **7 Nar'thalas Almanac.** MM lists the Mo'grosh cave and Grimtotem Post as "also" spots; QDB, WH and MG only Darkshore. Plan: Darkshore only; note it.
- **23 RwlRwlRwlRwl!** Same coordinates; MG "furnace in the middle", MM and LB "east edge". Hint keeps it short.
- **Faction.** MM: Antonidas Alliance only; Ta'zo, Apothecary and Ataeric Horde only ("Alliance can hand in 35, Horde 37"). FDB marks all "both" but takes QDB data. WH and MG say nothing. LB tips say "was Alliance/Horde only". Plan: data field `side`, default nil (both); fill only when a second independent source confirms.
- **Level 60 books and milestones.** Whether books 33-40 count toward the milestone quests, and who takes them, is unconfirmed (WH, MM).
