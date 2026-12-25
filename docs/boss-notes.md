# Boss Notes: boss data sources

Sources for `Features/BossNotes/Data/Bosses.lua`, written by hand for Forever build 1.60.1.71542. A raid added to Forever later needs a data edit. KLH itself has checked none of this in game.

## Sources

| What | Source | Read |
|---|---|---|
| Which raids exist: Onyxia's Lair (map 249), The Barrow Deeps (3052), Hyjal Summit (2981) | `docs/rep-finder-gates.md`; BigWigs_Forever covers the same three | 2026-12-24 |
| Encounter ids | client table `DungeonEncounter` (wago.tools) | 2026-12-24 |
| Area ids | client table `AreaTable` (wago.tools) | 2026-12-24 |
| Which boss is in which area and room | the addon Biome Trinkets, `docs/raids.md` (each boss's pull noted in game by 2026-12-21) | 2026-12-24 |
| Hyjal Summit order | wowcalc.net and Warcraft Tavern raid guides | 2026-12-25 |
| The Barrow Deeps order | Winterspring route, wowforeverraid.com | 2026-12-24 |

The `DungeonEncounter` table still has rows for Classic raids that are not in Forever, and its order mixes Hyjal Summit's wings, so it gives ids only, never the list or the order. The Journal tables (`JournalInstance`, `JournalEncounter`) are not in the Forever build.

## Order

- Hyjal Summit: Bandalar (3337) first; then three wings in any order: Verdant Labyrinth (3344, 3339, 3340), The Undergrove (3338, 3345, 3346), Southern Peaks (3341, 3342, 3343); then Council of Thorns (3347), Nythus (3348) and The Wild King (3349), which need all wings cleared.
- The Barrow Deeps: five open bosses in any order (3491, 3484, 3486, 3489, 3483); then three behind a locked door (3485, 3487, 3490); then the hidden Umbrinoth (3488) after Sonya Darkhallow. The client calls 3485 "Torment of the Sayaad".
- Onyxia's Lair: Onyxia (1084).

Bandalar's `wing` differs from the last three bosses' although both are on the Rootspire; otherwise the Council would follow Bandalar.

## Areas and rooms

| Raid | Area (id) | Bosses or rooms |
|---|---|---|
| Hyjal Summit | Verdant Labyrinth (16590) | 3344, 3339, 3340 |
| Hyjal Summit | The Undergrove (16805) | 3338, 3345, 3346; rooms The Sunken Monolith, Burial Chamber, Hyjal Caverns |
| Hyjal Summit | Southern Peaks (16587) | 3341, 3342, 3343 |
| The Barrow Deeps | Shimmering Cavern (17179) | Chillhowl, Amethrax |
| The Barrow Deeps | Lair of the Seer (17188) | Elder Tangleclaw |
| The Barrow Deeps | Silken Hollow (17187) | Khalith |
| The Barrow Deeps | Fungi Forest (17185) | Well of Sorrow |
| The Barrow Deeps | Vor'danar Prison (17181) | room Prison of Desire: Ravus and Darlissa; room Enfeeblement Chamber: Del'lynar |
| The Barrow Deeps | Seat of the Raven (17184) | Sonya Darkhallow |
| The Barrow Deeps | Vault of Chains (17182) | Umbrinoth |

Bandalar, the last three Hyjal bosses and Onyxia have no area; list order covers them. Room names have no area id, so on a client that is not English they are not matched and list order decides.
