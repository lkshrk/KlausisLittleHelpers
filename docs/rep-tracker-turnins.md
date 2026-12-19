# Rep Tracker turn-in counts

`Features/RepTracker/Data/TurnInCounts.lua` holds what QuestieDB Forever lacks for the Rep Tracker's turn-in values: item counts per hand-in, a replacement rep where a source disagrees with Questie, item ids for a quest Questie lists without objectives (`items = true`), kill caps and the quests left out of v1. Everything else (quest ids, rep, repeatable flag, `minRep`, `maxRep`, item ids) comes from Questie through `ns.RepQuests.Repeatables`, with the Rep Finder's `QuestFixes.lua` applied.

Order at run time: a count learned from the hand-in dialog (`QUEST_PROGRESS`, saved account-wide), then this table. A quest with item ids but no count from either is "count unknown" and adds no value. Turn-ins without a sourced cap count as uncapped until a hand-in gives 0 rep on the character, which records the cap (decided).

Sources: Q = QuestieDB Forever (read 2026-12-06 with `scripts/rep-quests.py --list <factionId>`); WC = Wowhead Classic quest page, Progress section, read 2026-12-06; WB = wow-boost.com Timbermaw guide, 2026-11-25; BG = bald.gg Timbermaw guide (2026-12-06) and Gelkis or Magram guide; WP = wow-pro.com Barkskin Burrow guide, 2026-11-30; snippet = search result text only, the page returned 403; RF = `QuestFixes.lua` and `docs/rep-finder-gates.md`. For the rows of 2026-12-19 (goblin towns, cities, battlegrounds), read 2026-12-19: Q = QuestieDB 1.1.15; ATT = AllTheThings Forever `cost` on the quest (commit 39922d9); WC = Wowhead Classic quest description; WF = Wowhead Forever quest page; WCF = wowcalc.net Forever reputation page; CQ = conquestcapped.com Forever battleground reputation guides. Every item id is Questie's objective for the quest (checked against the fixture below).

## Counts

| Faction | Quest(s) | Count per set | Rep (from Questie) | Cap | Count source |
| --- | --- | --- | --- | --- | --- |
| Timbermaw Hold 576 | 8466, 8467 Feathers for Grazle / Nafien | 5 Deadwood Headdress Feather 21377 | 50 | none | WC 8466; WB (works to Exalted) |
| Timbermaw Hold 576 | 8469 Beads for Salfa | 5 Winterfall Spirit Beads 21383 | 50 | none | WC 8469; WB |
| Timbermaw Hold 576 | 86747 Legashi Horns (`items = true`) | 5 Severed Legashi Horn 235256 | 100 | none | WB (5, 100, Exalted); item id from Questie item names; RF (repeatable) |
| Timbermaw Hold 576 | 96246 Blackmaw Pouches | 5 Blackmaw Pouch 273050 | 100 | none | WB, BG (5 per 100); RF (repeatable). 97327, the one-time first turn-in (150), is not repeatable and is not a turn-in entry |
| Timbermaw Hold 576 | kill cap | - | 5 per kill | `RepKillCaps` 21000 (Revered) | WB, BG |
| Barkskin Burrow 2747 | 93925 Beads for Brerufa (`items = true`) | 8 Deadwood Tribal Beads 263439 | 150 | `minRep` -3000 (RF) | WP (8 beads, to Exalted); item id from Questie item names |
| Nightclaw Druids 2758 | 93459 More Al'Aketh Ears | 5 Al'Aketh Cultist's Ear 258771 | 200 | none known | snippet: Wowhead Forever guide and conquestcapped (5 ears, 200) |
| Argent Dawn 529 | 5402, 5408, 5510 Minion's Scourgestones | 20 Minion's Scourgestone 12840 | 25 | uncapped until observed | WC 5402 |
| Argent Dawn 529 | 5403, 5407, 5509 Invader's Scourgestones | 10 Invader's Scourgestone 12841 | 25 | unknown | WC 5403 |
| Argent Dawn 529 | 5404, 5406, 5508 Corruptor's Scourgestones | 1 Corruptor's Scourgestone 12843 | 25 | unknown | WC 5404 |
| Cenarion Circle 609 | 8319 Encrypted Twilight Texts | 10 Encrypted Twilight Text 20404 | 100 | unknown | WC 8319 |
| Cenarion Circle 609 | 8362 Abyssal Crests | 3 Abyssal Crest 20513 | 50 | unknown | WC 8362 |
| Cenarion Circle 609 | 8363 Abyssal Signets | 3 Abyssal Signet 20514 | 100 | `minRep` 3000 (Q) | WC 8363 |
| Cenarion Circle 609 | 8364 Abyssal Scepters | 3 Abyssal Scepter 20515 | 150 | `minRep` 21000 (Q) | WC 8364 |
| Ravenholdt 349 | 8249 Junkboxes Needed | 5 Heavy Junkbox 16885 | 50 | unknown | WC 8249; RF notes its repeatable flag is unverified |
| Wildhammer Clan 471 | 2881 Troll Necklace Bounty | 5 Troll Tribal Necklace 9259 | 25 | unknown | WC 2881 |
| Wintersaber Trainers 589 | 4970 Frostsaber Provisions | 5 Shardtooth Meat 12622 + 5 Chillwind Meat 12623 | 50 | unknown | WC 4970 |
| Darkmoon Faire 909 | 7899 Small Furry Paws | 5 Small Furry Paw 5134 | 100 | `maxRep` 500 (Q) | WC 7899 |
| Darkmoon Faire 909 | 7907, 7927, 7928, 7929 decks | 1 deck (19228, 19277, 19257, 19267) | 150 | none | Q: the deck item is the whole objective; count 1 to confirm by a learned count |
| Magram 93 / Gelkis 92 | 92811 / 92812 Economic Warfare | 5 Carved Centaur Totem 254432 | 750 (-3750 to the other clan) | `minRep` 0 (Q) | BG Gelkis or Magram guide (5 totems; 28 turn-ins Revered to Exalted) |
| High Order 2779 / Windshapers 2778 | 99195 / 99200 Additional Runecloth | 20 Runecloth 14047 | 50 | unknown | snippet: classic city quest 7796 "an additional stack of twenty runecloth"; to confirm by a learned count |
| Theramore Exp. Force 2799 / Darkspear Raiders 2798 | 98888, 98890, 98892, 98894 (Horde) and 98896, 98898, 98900, 98902 (Alliance) | 3 Darkspear Islands Mark of Honor 274895 | 150 base (decided, table `rep = 150` overrides Questie's 100); the observed value corrects it | uncapped until observed | snippet: Wowhead Forever 98895 (3 marks, 150) |
| Goblin towns and Powderfuse 21, 369, 470, 577, 2827 | 1878 Water Pouch Bounty | 5 Wastewander Water Pouch 8483 | 5 (10 Gadgetzan) | Steamwheedle Exalted (ATT) | ATT; WC ("five more Wastewander water pouches") |
| Goblin towns and Powderfuse | 5519 The Gordok Ogre Suit | 4 Bolt of Runecloth 14048 + 8 Rugged Leather 8170 + 2 Rune Thread 14341 + 1 Ogre Tannin 18240 | 50 | Steamwheedle Exalted (ATT) | ATT; WC ("the same things I asked for from before") |
| Goblin towns and Powderfuse | 7429 Free Knot! | 1 Gordok Shackle Key 18250 | 150 | Steamwheedle Exalted (ATT) | ATT; WC |
| Goblin towns and Powderfuse | 7725 Again With the Zapped Giants | 10 Miniaturization Residue 18956 | 25 | Steamwheedle Exalted (ATT) | ATT; WC ("Bring 10 Miniaturization Residues") |
| Goblin towns and Powderfuse | 7726 Refuel for the Zapping | 6 Water Elemental Core 18958 | 25 | Steamwheedle Exalted (ATT) | ATT; WC ("Collect 6 Water Elemental Cores") |
| Booty Bay 21 | 9259 Traitor to the Bloodsail | 40 Silk Cloth 4306 + 4 Red Dye 2604 | 499 | `maxRep` 0 (Q) | ATT |
| Everlook 577 | 9266 Making Amends | 40 Runecloth 14047 + 4 Coal 3857 | 499 | `maxRep` 0 (Q) | ATT |
| Ratchet 470 | 9267 Mending Old Wounds | 40 Linen Cloth 2589 + 4 Empty Vial 3371 | 499 | `maxRep` 0 (Q) | ATT |
| Gadgetzan 369 | 9268 War at Sea | 40 Mageweave Cloth 4338 + 4 Strong Flux 3466 | 499 | `maxRep` 0 (Q) | ATT |
| Stormwind 72 / Ironforge 47 / Gnomeregan Exiles 54 / Darnassus 69 | 7796 / 7801 / 7806 / 7812 Additional Runecloth | 20 Runecloth 14047 | 50 | none (to Exalted) | ATT cost 20 and `maxReputation` Exalted on all four; snippet: classic city quest 7796 "an additional stack of twenty runecloth" |
| Orgrimmar 76 / Thunder Bluff 81 / Undercity 68 / Darkspear Trolls 530 | 7832 / 7825 / 7819 / 7837 Additional Runecloth | 20 Runecloth 14047 | 50 | none (to Exalted) | WF 7832 ("an additional stack of twenty runecloth"); ATT cost 20 on all four; WCF "20 x Runecloth, +50, Exalted" |
| Darnassus 69 | 3803 Morrowgrain to Darnassus | 10 Morrowgrain 11040 | 50 | none | WF 3803 comment (EU PvE Forever: "20 Runecloth give the same rep as 10 Morrowgrain"); to confirm by a learned count |
| Thunder Bluff 81 | 3804 Morrowgrain to Thunder Bluff | 10 Morrowgrain 11040 | 50 | none | ATT cost 10; WCF "10 x Morrowgrain, +50" |
| Thunder Bluff 81 | 7738 Perfect Yeti Hide (`items = true`) | 1 Perfect Yeti Hide 18972 | 100 (25 to the others) | none | WCF "1 x Perfect Yeti Hide, +100"; ATT `qs = 18972`; Questie has no objectives, the item is its field 11 |
| Orgrimmar 76 | 822 Chen's Empty Keg | 5 Lightning Gland 4898, 1 Thunderhawk Saliva Gland 4897, 1 Kodo Liver 4896 | 50 (12.5 to the others) | none (to Exalted) | WCF Orgrimmar |
| Thunder Bluff 81 / Darkspear Trolls 530 / Darnassus 69 | 2747, 2749, 2750 (81) and 2748 (530) eggs | 1 egg (8643, 8645, 8646, 8644) | 10 | none | ATT cost 1; WCF "1 x Fine Egg" |
| Undercity 68 | 95042 Seeking the Kor Gem | 1 Corrupted Kor Gem 6995 | 75 (18.75 to the others) | none known | WF 95042 ("Corrupted Kor Gem (1)"); Horde paladins only |
| League of Arathor 509 / Defilers 510 | 8384, 8391, 8392, 8397, 8398 (Alliance) and 8390, 8440, 8441, 8442, 8443 (Horde) | 3 Arathi Basin Mark of Honor 20559 | 100 | uncapped until observed | CQ AB and WSG guides: "Three marks are worth 100 reputation" |
| Silverwing Sentinels 890 / Warsong Outriders 889 | 8386, 8404, 8405, 8406, 8407, 8408 (Alliance) and 8389, 8431, 8432, 8433, 8434, 8435 (Horde) | 3 Warsong Gulch Mark of Honor 20558 | 100 | uncapped until observed | CQ WSG guide; WF 8405, "Warsong Gulch Mark of Honor (3)" |
| Stormpike Guard 730 / Frostwolf Clan 729 | 8383 (Alliance), 8387 (Horde) | 3 Alterac Valley Mark of Honor 20560 | 100 | uncapped until observed | CQ AV guide |

## Left without counts in v1

These show "?" in the Rep column until a hand-in dialog teaches the count: the Darkmoon Faire tiered turn-ins other than paws (7881-7903, 8222), Ravenholdt 6701 Syndicate Emblems and Shen'dralar librams 7483-7485. Since 2026-12-19 also: Darnassus 3792 Morrowgrain to Feathermoon Stronghold, 708 The Black Box, 1423 The Lost Supplies, 7735 Pristine Yeti Hide; the Alterac Valley item turn-ins (5892, 5893, 6741, 6781, 6801, 6825, 6826, 6827, 6881, 6941, 6942, 6943, 6982, 6985, 7001, 7002, 7026, 7027, 7385, 7386), which the battleground research found no count for (wowcalc.net alone gives 10 for 5893 and 6985, 20 for 6741 and 1 for 6801 and 6825-6827, not taken without a second source or the item ids checked); and 8385 Concerted Efforts and 8388 For Great Honor (one mark of each battleground, maybe plus the Darkspear Islands mark).

## Skipped: Cenarion Circle Silithus field quests

`ns.Data.RepTurnInSkip` drops the Cenarion Circle Silithus field quests from the turn-ins (decided, v1): 8496-8541, 8548, 8572-8574, 8770-8787, 8804-8810, 8829, 9338, every id inside those ranges, so one Questie adds there later is skipped too. Listed explicitly as well, the ids Questie lists there for faction 609 (Q, 2026-12-06: 8496, 8497, 8498, 8501, 8502, 8507, 8534-8541, 8548, 8572-8574, 8770-8783, 8785-8787, 8804-8810, 8829, 9338). Reason: their liveness in WoW Forever is not checked yet. Many neighbouring Silithus and Ahn'Qiraj quest ids are already `notLive` for the Cenarion Circle and the Brood of Nozdormu, and these field quests belong to the same war effort content. They stay out until each is checked by the liveness rule in `docs/rep-finder-gates.md`.

## Skipped: Argent Dawn Western Plaguelands cauldrons

`ns.Data.RepTurnInSkip` also drops the four Argent Dawn cauldron quests (decided, 2026-12-06): 5218 Felstone Field Cauldron, 5221 Dalson's Tears Cauldron, 5224 Writhing Haunt Cauldron and 5227 Gahrron's Withering Cauldron, with the range 5218-5227 so every id between them is skipped too. Each takes 1 Arcane Quickener 13320, a reagent (6 Osseous Agitator 13357, 5 Somatic Intensifier 13356 or 4 Ectoplasmic Resonator 13354) and 4 Runecloth 14047 for 25 rep, no standing cap (Q; Wowhead Classic quest pages 5218, 5221, 5224, 5227). Reason: their liveness in WoW Forever is not confirmed (no ForeverDB sighting, only the lead-ins 5215 and 5228 are seen), and without them Runecloth is no Argent Dawn turn-in item: Runecloth alone gives Argent Dawn no rep, so it gets no Argent Dawn row and no Argent Dawn loot credit.

## Checks

`.tools/tests/reptracker_data_test.lua` compares every table entry with `.tools/tests/fixtures/reptracker_questie_objectives.lua`, the objective item ids QuestieDB Forever gave for each table quest on 2026-12-06 (the 2026-12-19 rows: QuestieDB 1.1.15 on 2026-12-19): the table's items must match Questie's, and `items = true` is used only where Questie has no objectives (86747, 93925, 7738).
