# Rep Finder reward data provenance

`ns.Data.RepRewards` maps faction IDs to numeric standing IDs (5 Friendly, 6 Honored, 7 Revered, 8 Exalted) to lists of item IDs. These are sourced reputation requirements, not proof of vendor availability. The dataset is incomplete; absence means unknown, not no rewards. The Rep Finder model passes the catalog to the Rewards page, which displays all listed standings and items.

## Sources and scope

- Guardians of Hyjal: 274379 Revered, [WoW Forever Atlas](https://wowforever.gg/en/atlas/knowledge/items/rousing-seed-pod-i274379/); 274025 Exalted, [Out of Games](https://outof.games/realms/forever/item/274025-guardians-of-hyjal-tabard/).
- Barkskin Burrow: 274415 Recipe: Sweetpaw Jam Friendly, [WarcraftMaps](https://warcraftmaps.com/item/274415/recipe-sweetpaw-jam) and the [Barkskin guide](https://bald.gg/wow-forever/blog/wow-forever-barkskin-burrow-reputation#barkskin-burrow-rewards); 262801, 254134 and 274424 Honored; 274417-274420 Revered; 268873 and 13517 Exalted. The [Barkskin guide](https://www.zockify.com/forever/reputation/barkskin-burrow/) lists standings by name; [WarcraftMaps](https://warcraftmaps.com/factions/barkskin-burrow) supplies the four gear IDs. Forever item pages identify the [Mooncloth Reagent Bag pattern](https://www.gamemaps.net/game/wow_forever/items/254134-pattern-mooncloth-reagent-bag), [Lotus Claw formula](https://www.gamemaps.net/game/wow_forever/items/274424-formula-enchant-gloves-lotus-claw), [Defender](https://www.gamemaps.net/game/wow_forever/items/268873-defender-of-the-barkskin) and [Alchemist's Stone recipe](https://www.wowhead.com/forever/item=13517/recipe-alchemists-stone).
- The Watchers: all listed entries by item and standing in the [Forever faction database](https://warcraftmaps.com/factions/the-watchers). Quest item 277153's use and consumable 277519's effect remain unconfirmed. The [Watchers guide](https://www.zockify.com/forever/reputation/the-watchers/) corroborates the signet tiers.
- Theramore Expeditionary Force: all listed entries by item and standing in [ForG Forever](https://forg.gg/en/forever/reputations/theramore-expeditionary-force). That page labels 271954 only by number; its [item page](https://forg.gg/en/forever/item/271954) identifies it as Theramore Shoulders. Its level ranges imply additional variants not individually enumerated in its table.
- Darkspear Raiders: all listed entries by item and standing in [ForG Forever](https://forg.gg/en/forever/reputations/darkspear-raiders). Its level ranges imply additional variants not individually enumerated in its table.
- Timbermaw Hold: entries by item and standing in the [Forever faction database](https://warcraftmaps.com/factions/timbermaw-hold), except 228982, whose [Forever item tooltip](https://www.wowhead.com/forever/item=228982/formula-enchant-shield-law-of-nature) states Revered. The [Defender item page](https://foreverchanges.pro/item/21326/defender-of-the-timbermaw) independently shows its Exalted gate.
- Argent Dawn: all listed entries by item and standing in the [Forever faction database](https://warcraftmaps.com/factions/argent-dawn). Item 22014 is sold by the Argent quartermasters; the source identifies no seller for 12698, 22704 or 22703. Their acquisition and current phase availability are unconfirmed. The [ForG table](https://forg.gg/en/forever/reputations/argent-dawn) also lists some entries but includes test items and duplicate-name variants requiring scrutiny.

## Purchase costs

`ns.Data.RepRewardCosts` maps faction and item IDs to lists of cost components. Barkskin Burrow costs are Deadwood Tribal Beads (item 263439): 274415 costs 5; 262801 costs 15; 254134, 274424, 274417 and 274418 cost 10 each; 274419 and 274420 cost 20 each; 268873 costs 25 and 13517 costs 10. The [Barkskin guide](https://bald.gg/wow-forever/blog/wow-forever-barkskin-burrow-reputation#barkskin-burrow-rewards) lists the costs by item name and attributes them to Wowhead. 

Timbermaw and Argent Forever vendor prices come from ForeverChanges item pages, for example [22392](https://foreverchanges.pro/de/item/22392/x), [20253](https://foreverchanges.pro/de/item/20253/x), [19203](https://foreverchanges.pro/de/item/19203/x), [19446](https://foreverchanges.pro/de/item/19446/x) and [19447](https://foreverchanges.pro/de/item/19447/x); substitute the item ID in those URLs for the other listed prices. The pages report vendor prices, but their discount basis and agreement with live prices are unknown; no extra discount is applied.

Hallowed Brazier (22014) costs 133 gold 33 silver 33 copper before the reputation discount, from the Forever vendor rows of all three Argent quartermasters on [WarcraftDB](https://forever.warcraftdb.com/api/data/node/item/22014/tab/sold-by), corroborated by [warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/Hallowed_Brazier) (120 gold at the required standing).

For Argent Dawn, the [Classic reputation rewards table](https://warcraft.wiki.gg/wiki/Classic_reputation_rewards#Argent_Dawn) is a fallback when a Forever-specific purchase price is unavailable. Item IDs are matched by name against the Forever faction database above: 13724, 13810 and 13813 cost 60 silver per five; 13482 costs 1 gold 50 silver; 19216 and 19328 cost 2 gold 20 silver; 19442 costs 10 gold; 19205, 19217 and 19329 cost 4 gold. The Classic table does not establish its discount basis or prove current Forever prices, and its profession requirements differ from the Forever database for some recipes. The listed amounts are used as quoted without another reputation discount. Future verified Forever costs take precedence over these fallback values.

The claimed Guardians prices of 10 gold for 274379 and 25 gold for 274025 could not be independently verified from a credible accessible Forever vendor source and are not included. Other costs are unknown, not zero; no item sell prices are used.

## Updating the catalog

Run `python3 -I scripts/rep-rewards.py` to fetch the Knowledge Base and the two ForG Darkspear Islands standing tables and update the catalog. The script prints a diff, counts and source URLs; `--dry-run` previews without writing. Select one faction with `--faction 2799` or `--faction 2798`. `--output /path/to/new-file.lua` instead writes an exclusive candidate file. The merge only adds standings and items, preserving corrections, other factions and all costs. Conflicting standings or invalid sources abort without writing. Missing entries mean unknown, not no reward; ranked variants and incorrect or test items require independent research. The source checks cannot detect a structurally complete but incomplete item list. A temporary file and atomic replacement protect against partial writes, with a stale-content check before replacement; a concurrent edit in the narrow interval after that check can still be lost. Review changes and source provenance. The updater does not import purchase costs.

For prices researched separately, prefer an explicitly sourced Forever vendor purchase price to a Classic purchase price; Classic is a fallback only when no Forever price is known. Record the provenance here, not in the player UI. Do not infer purchase prices from item sell prices, and do not apply a reputation discount to a price that is already discounted.

Run `python3 -I .tools/tests/repfinder_catalog_test.py` for the offline parser tests; `scripts/test.sh` includes them.

## Items not in Forever

Items that have an Item row but no ItemSparse row (no name, level or reputation requirement) in any Forever client build on [wago.tools](https://wago.tools) (product `wowf`, builds 1.60.1.70245 to 1.60.1.71309) are not in the game and are left out of the catalog. The Forever Knowledge Base and the Forever WarcraftDB item pages have no entry for them either. This removed 227813 (Argent Dawn) and the Theramore and Darkspear entries that ForG and earlier WarcraftDB vendor lists still showed, including every Revered reward of both factions. `NOT_IN_FOREVER` in `scripts/rep-rewards.py` lists them; the updater skips and counts them as "not in Forever". Take an item off that list once a Forever build gives it ItemSparse data.

## Unverified and unknown

Shen'dralar has no verified standing-gated reward entry; libram quest rewards should not be inferred to have a standing gate. Other items for every faction remain unresearched, including ranked variants on both Darkspear Islands factions. A faction association or vendor listing alone is not evidence of a reputation requirement.

Theramore and Darkspear reward variants and base prices are joined by item ID
from the Forever WarcraftDB faction item lists ([Theramore](https://forever.warcraftdb.com/api/data/node/faction/2799/tab/items),
[Darkspear](https://forever.warcraftdb.com/api/data/node/faction/2798/tab/items))
and both pages of their vendor inventories ([Theramore page 1](https://forever.warcraftdb.com/api/data/node/npc/263569/tab/sells?page=1),
[page 2](https://forever.warcraftdb.com/api/data/node/npc/263569/tab/sells?page=2),
[Darkspear page 1](https://forever.warcraftdb.com/api/data/node/npc/263570/tab/sells?page=1),
[page 2](https://forever.warcraftdb.com/api/data/node/npc/263570/tab/sells?page=2)).
Prices are database vendor base prices in copper and may differ in game, including
from reputation discounts. Vendor-only supplies have no verified standing and
are excluded; quest tabards do not receive vendor prices. Existing rewards not
listed by these vendors remain included without an inferred price.

Faction IDs and names are discovered from `Features/RepFinder/Data/Factions.lua`; the Knowledge Base matches those names automatically. ForG still has only two explicitly configured faction URLs. The updater reports per-faction additions and unchanged candidates. Exit 2 means coverage is partial: purchase-source adapters are not configured, even if standing candidates were found. Exit 1 means an error. Generated Lua is syntax-checked before writing. Cooperative writer locking uses a persistent hidden `.Rewards.lua.lock` file in the catalog directory; do not remove it while writers are active. It does not prevent non-cooperating editors from racing the final stale-content check.

The optional `python3 -I scripts/rep-rewards.py --source kb` updates candidates
from the [Forever Knowledge Base](https://github.com/gBlaku/wow-forever-kb)
`api/items.csv` and `api/item_sources.csv`, checked against `api/meta.json` row
counts and generation metadata. These are full exports, not paginated responses.
Its metadata attributes item data to Forever client DB2 tables via wago.tools,
vendor data to QuestieDB, and Classic loot and items to vmangos. The updater
requires both an explicit faction and standing in `required_reputation` and a
vendor source. It covers the seven catalog factions with matching names; it does
not infer Shen'dralar rewards, standing from vendor identity, quest rewards,
non-vendor rewards, or completeness. The exports may include Classic fallback
and hidden or unavailable items, so each candidate needs independent Forever
verification. `buy_price_copper` is not imported: it does not establish a
vendor-specific or alternative-currency cost. Existing prices remain untouched.
Select supported factions with `--faction`; use `--dry-run` to preview or `--output` to save a separate candidate. The default combines both sources; use `--source forg` or `--source kb` to select one.
