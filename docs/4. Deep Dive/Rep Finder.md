# Deep Dive: Rep Finder

## Overview

The Rep Finder (feature key `RepFinder`, namespace `ns.RepFinder`, alias `R`, title "Rep Finder", Forever only, `alwaysOn`) lists the reputation quests the player can still do for 32 factions: WoW Forever, Classic, battleground and Merchant's Favor (writ) factions, each shown only to the side that can earn it. It shows what each quest needs, folds quest chains into one entry, marks quest givers and drop NPCs on the map, and lists each faction's rewards by standing.

It needs no other addon to load. Its `optional` addons are `Questie` (the quest lists) and `BtWQuests` (quest chain names). Waypoints go through `ns.Waypoints` and whatever provider the Waypoints option resolves (TomTom, Shortest Path, EllesmereUI or the game's own waypoint; see [Waypoints](<Waypoints.md>)). Without Questie the page still opens and shows the factions, standings and rewards, with a notice instead of quests.

Open it with `/klh rep`, the key binding "Toggle Rep Finder" (Key Bindings, section Klausi's Little Helpers) or the Reputation page of the hub window (`/klh`, then the rail). It opens the Reputation page of the hub window (`KLHHubWindow`, see [Core](<Core.md>)); it has no window of its own and no options page.

The files are in `Features/RepFinder/`:

- `Data/`: faction identity, currencies, quest fixes, reward catalog, reward vendors and giver hints.
- `Logic/`: pure standing, requirement, chain and grouping rules, `ns.RepFinderLogic` (`L`).
- `Questie.lua`, `Professions.lua`, `Givers.lua`, `ChainNames.lua`, `RewardItems.lua`, `Vendors.lua`: readers of Questie, BtWQuests and the item cache.
- `Model.lua`, `Currencies.lua`, `State.lua`, `Map.lua`, `MapMarks.lua`, `RewardQuest.lua`, `RouteGivers.lua`, `RepQuests.lua`, `Events.lua`, `RepFinder.lua`: the model, view state, map actions, route source, the index offered to other features, refresh and registration, all on `ns.RepFinder` (`R`).
- `UI/`: the Reputation page (`Page.lua`) and its components, `R.UI`.

## Responsibilities

- Index Questie's quests by reputation reward and build one record per quest that is not done and not gone.
- Correct Questie where it is wrong for WoW Forever (`Data/QuestFixes.lua`), and skip quest ids that are not live.
- Work out each quest's requirements (level, standing, earlier quests, start item, profession) and whether it can be picked up now.
- Fold quest chains into one entry and name them from BtWQuests when it is loaded.
- Time each giver from the player with the Turn-in Route's travel graph and sort by travel time.
- Show an overview of all factions, a faction page with its quests and quest details, and a rewards page with the reward vendors.
- Mark one quest's NPC, or every NPC of the quests to pick up, on the map.
- Offer its Questie index to the Rep Tracker (`ns.RepQuests`) and its quest givers to the Turn-in Route (`repgivers`).
- The Rep Finder plans no routes itself; the Turn-in Route covers hand-ins and givers.

## Architecture

```mermaid
graph TB
    RF["RepFinder.lua: registration, Toggle, Render, Redraw"]
    EV["Events.lua: throttled refresh"]
    MO["Model.lua: BuildModel, travel times"]
    CU["Currencies.lua: currency entries"]
    QU["Questie.lua: index, records, states"]
    PR["Professions.lua: profession checks"]
    GI["Givers.lua: givers, finishers, drop sources, hints"]
    CN["ChainNames.lua: BtWQuests chain names"]
    RI["RewardItems.lua: item data loads"]
    VE["Vendors.lua: reward vendors"]
    LO["Logic: Standing, Requirements, Chains, Grouping, PostRace"]
    ST["State.lua: view and settings"]
    MP["Map.lua and MapMarks.lua"]
    RG["RouteGivers.lua: repgivers source"]
    RQ["RepQuests.lua: index for the Rep Tracker"]
    UI["UI: page, overview, faction page"]
    DA["Data: Factions, Currencies, QuestFixes, Rewards, RewardVendors, Hints"]
    QS["Questie: QuestieDB, ZoneDB, DistanceUtils, QuestieProfessions"]
    RP["RoutePlanner.TravelTimes"]
    WP["ns.Waypoints"]

    RF --> MO
    RF --> UI
    EV --> RF
    MO --> QU
    MO --> CU
    MO --> LO
    MO --> CN
    MO --> RI
    MO --> RP
    QU --> GI
    QU --> PR
    QU --> QS
    QU --> DA
    LO --> DA
    UI --> ST
    UI --> MP
    UI --> VE
    MP --> WP
    RG --> MO
    RQ --> QU
```

## Key Files

- **`RepFinder.lua`**: `ns.RegisterFeature` (with `hub = { section = R.HubSection, ... }`), `R.Toggle` (`ns.Hub.Toggle("reputation")`, opens in combat too), `R.ShowPage(target)` (the section's `show`), `R.Render` (rebuilds the model, on data events, open and reset) and `R.Redraw` (redraws the cached model at once, on view actions; no rebuild). `R.Render` builds the model as an `ns.Async` job (key `KLH_RepFinderBuild`): it redraws the cached model at once (or `R.LoadingModel()`, "Loading quests from Questie...", when there is none), and when the job ends draws the new one (`R.Reconcile`, `win:Render`) and asks `ns.Hub.Refresh()`. A render while the job runs builds once more after it (`R.again`). A quiet render (an event) with a model already drawn skips the immediate redraw and only draws when the build ends. Only the build's end clears `R.memo`; the loading placeholder drawn meanwhile leaves it. Until then the page and every hub reader keep the previous model. A build error (Questie or travel times) shows "Rep Finder: couldn't read Questie (...)." and goes to the error handler through the runner. After login, once `ns.OnQuestieReady` fires (key `KLH_RepFinderPrebuild`, given up when Questie is not loaded), 45 s later (`PREBUILD_DELAY`) and out of combat, `R.Prebuild` starts the index quietly and builds the model as the same job without a page; it is kept in `R.model`, which `R.CachedModel()` (and so every hub reader) reads until the page is built. It reuses an index another feature already built, and runs again when the cached model is only a loading or notice model. The first open takes it over: drawn at once, and rebuilt only when an event marked it `R.outdated` (also an event during the background build, or a background rebuild that gave no real model). An open while the background build still runs shows the loading model and waits for that build instead of starting another. While the hub shows another page, events rebuild `R.model` in the background every 5 s like a built page (`Background()` in `Events.lua`). Tests: `repfinder_prebuild_test.lua`, `repfinder_prebuild_stale_test.lua`, `repfinder_prebuild_join_test.lua`.
- **`Events.lua`**: `R.WatchEvents`, the throttled refresh. Quest, level and skill events queue one rebuild after 0.5 s while the page is shown, deferred in combat through `UI.Defer`; `SKILL_LINES_CHANGED` waits 2.5 s, because Questie reads the new professions two seconds after that event, and `UNIT_QUEST_LOG_CHANGED` counts only for the player. The others are classified: `PLAYER_MONEY` and a reward item's info redraw only the shown rewards pane; `BAG_UPDATE_DELAYED` rebuilds only when the held count of an item the model uses changed, else redraws the shown rewards pane (item costs); `CURRENCY_DISPLAY_UPDATE` only for a tracked currency, updated in place; `UPDATE_FACTION` rebuilds only when a standing crosses a gate the build used or a faction's reaction changes (`R.StandingCrossed` over `model.gates`), else `R.UpdateStandings` sets `fm.standing` in place and redraws. Only a settled model (`R.CachedModel()`, no build running) is changed in place. `ZONE_CHANGED_NEW_AREA` resets the travel times (`R.Retime`) and rebuilds. Tests: `repfinder_reward_events_test.lua`, `repfinder_build_cost_test.lua`.
- **`RepQuests.lua`**: `ns.RepQuests`, the index offered to the Rep Tracker (see [Offered index](#offered-index-repquestslua)). Standing thresholds and colours are in `Core/Reputation.lua`. See [Rep Tracker](<Rep Tracker.md>).
- **`Questie.lua`**: `R.Connect` (also keeps `R.modules = { QuestieDB, QuestieProfessions }`), `R.MissingApi`, `R.StartIndex`/`R.BuildIndex`, `R.Static`, `R.State`, `R.Record`, `R.FactionQuests`, `R.StepRep`, `R.Prereqs` (= `L.Prereqs`), `R.ApplyFix`. Givers come from the `startedBy` field of `QueryQuest`, never from `GetQuest`; item names and icons are cached for the session.
- **`Professions.lua`** (TOC after `Questie.lua`): `R.AfterRace(id)` (the `L.PostRace` checks, with Questie's profession module as the environment), `R.QuestProfession(id)` (the profession a blocked quest needs) and `R.SourceProfession` (the profession of a reward quest QuestieDB lacks).
- **`Givers.lua`**: `R.GiverOf`, `R.FinisherOf`, `R.ItemDrop`, `R.PickDrop`, `R.DropOf`, `R.HintFor`.
- **`ChainNames.lua`**: `R.NameChains`, `R.ChainName`, `R.WatchChainNames`.
- **`RewardItems.lua`**: `R.RewardItems` (`Get`, `Failed`, `Retry`, `SetChanged`).
- **`Vendors.lua`**: `R.RewardVendors(factionId)`, `R.LocateNpc`, `R.ForgetVendorLocations()`.
- **`Currencies.lua`**: `R.CurrencyModel(entry)`, `R.AddCurrencies(model, list)`.
- **`Model.lua`**: `R.BuildModel`, `R.LoadingModel`, `R.Retime`, `R.RetimeIfMoved`, `R.UpdateTravel`, `R.TravelTime`, `R.Today`, `R.ChainContext`, `R.Memo`, `R.TrackGates`, `R.StandingCrossed`, `R.UpdateStandings`. During a build `R.Memo(true)` caches `R.State` and `R.Standing` per id and collects the standing gates the build used (Questie min and max rep, a fix's `maxRep`) into `model.gates`; `R.Memo(false)` at the end and in the draw drops the cache. The build calls `ns.Async.Yield()` per faction, record and finished quest (and `R.FactionQuests` per quest id), outside any `pcall`; it writes only into fresh records, so the drawn model never changes under it. `R.UpdateTravel` fills a fresh travel table and swaps it in at the end; it calls `TravelTimes` through `ns.Async.Try`, so a travel error is reported and leaves those times unknown instead of failing the build; a `R.Retime` while it runs keeps the next build retiming.
- **`State.lua`**: the view (`R.view`), the settings accessors, the build job key `R.BUILD` and the model readers `R.CachedModel()` (the page's model, else the background one) and `R.CurrentModel()` (the same, queueing a rebuild while outdated).
- **`Map.lua`**, **`MapMarks.lua`**: map actions. **`RewardQuest.lua`** (TOC after `Map.lua`): the quest behind a quest reward (`R.RewardQuest`, `R.RewardQuestText`, `R.RewardQuestAction`, `R.RewardQuestLines`, `R.ShowRewardQuestOnMap`). **`RouteGivers.lua`**: the `repgivers` Turn-in Route source.
- **`Logic/Standing.lua`**, **`Requirements.lua`**, **`Chains.lua`**, **`Grouping.lua`**, **`PostRace.lua`**: `ns.RepFinderLogic`, no game calls.

## Data

`Data/RewardVendors.lua` (the reward vendors per faction) is generated by `scripts/rep-rewards.py`, and `Data/Rewards.lua` is updated by it. The other data files are hand-maintained Lua tables. Values come only from a named source or in-game observation; every value names its source in [rep-finder-gates.md](../rep-finder-gates.md) or [rep-finder-rewards.md](../rep-finder-rewards.md).

### Factions (`Data/Factions.lua`)

`ns.Data.RepFactions`, the 32 factions in display order. Each has:

- `id`, `name`, an optional `side`.
- `group`: its kind, `forever`, `classic`, `cities`, `writs` or `battlegrounds` (`currencies` is for `Data/Currencies.lua`).
- `icon`: the faction's only identity in the UI. There are no faction colours.
- `home` zone and `start` (the standing before discovery).
- `notLive` (optional): quest id ranges that are not in WoW Forever, by the liveness rule in `docs/rep-finder-gates.md`.
- `note` (optional): shown in the faction page header.
- `noQuests = true` (optional): a faction with no reputation quests in Forever. These are the writ factions, and Emerald Wardens, Zandalar Tribe and Hydraxian Waterlords, whose quests are all not live.
- `upcoming = { text, date = { year, month, day } }` (optional): announced content, sourced only, shown through that day by the realm calendar date. It shows in the overview row's tooltip, as a clock marker on the row (when nothing can be picked up and quest data is available), in the faction page header and in its empty state.

### Currencies (`Data/Currencies.lua`)

`ns.Data.RepCurrencies`, hand-written and sourced in docs/rep-finder-rewards.md "Currencies": currencies sold for at a vendor (Tarnished Undermine Real). Fields:

- `id` = minus the currency id, so it is never a faction id; `currency` (the currency id).
- `group = "currencies"` (the last overview group, "Currencies"), `noQuests`, `name`, `icon`, `home`, `note`.
- `vendors`: `{ npc, name, mapID, x, y, zone }`. `R.RewardVendors(id, list)` takes them and uses the point while QuestieDB has none.
- `rewards`: ordered `{ name, items = { { itemID, amount } } }`.

See [Currency entries](#currency-entries-currencieslua) for how they become model entries.

### Quest fixes (`Data/QuestFixes.lua`)

`ns.Data.RepQuestFixes`, per-quest corrections over QuestieDB Forever data, written with small helpers:

- `minRep`, `repeatable`, `rep` (a reputation reward).
- `side` = "Horde", "Alliance" or "both", for a quest Questie masks to the wrong race.
- `notRaces`: races that can never take it (the quest is excluded).
- `maxRep = { faction, value }`: at or above that standing the quest is dropped, unless it is in the log.
- `quest`: name, giver NPC and level for a quest Questie lacks.
- `starter(npc, ids)`: sets only the giver NPC of a Questie quest without one.
- `startItem(item, ids, dropFrom)`: the start item of a Questie quest without a starter, with an optional drop source:
  - `{ npc, name }`: an NPC, located from QuestieDB's NPC spawns at run time.
  - `{ place = { name, zone, mapID, x, y, entrance, instanceID } }`: an item that drops all over one instance. `R.DropOf` gives `{ place = true, name, zone, via = entrance, instanceID, mapID, x, y }`; Notes reads "Drops in <place>", and the pin and Mark all mark the entrance, titled "<item> via <entrance>" through `dropFrom.title`.

`notRaces` and `maxRep` run in `L.FixGate` before Questie's verdict. Any quest whose standing requirement is unmet is blocked, whatever Questie says. Every value is recorded in `docs/rep-finder-gates.md`.

### Rewards catalog (`Data/Rewards.lua`)

- `ns.Data.RepRewards`: item ids by faction and standing id (5 to 8).
- `ns.Data.RepRewardCosts`: money, item or currency costs per item. A money component with `base = true` is a client `BuyPrice` base price, marked `*` on the Rewards page.
- `ns.Data.RepRewardSources`: how a reward without a vendor is obtained, `{ kind = "quest", quest, name }` or `{ kind = "drop" }`. The Rewards page shows them as "Quest reward: <name>" (fallback "Quest N") or "World drop" instead of the n/a dash "-". A quest entry may carry `profession = { id, name }` and `giver = { npc, name, mapID, x, y, zone }` for a quest QuestieDB lacks.
- `ns.Data.RepRewardRaces`: per faction and item, the races (`ChrRaces` file tokens, the second value of `UnitRace`) that buy the item at any standing; every other race needs the catalog standing. Today the eight capital cities' racial mounts at Exalted (`docs/rep-finder-rewards.md`, Race exemptions). The model sets `fm.raceFree` (item -> true for the player's race, read through `ns.Plain`; `ns.Reputation.PlayerRace()`) and `fm.raceName`; `ns.Reputation.RaceFree(races, race)` (Core, shared with `ns.ItemSources`), `L.RaceGroups(groups, free)` and `L.RaceLine(raceName, standing)` are pure. `L.RewardGroupsOf(fm)` puts the free items in a first group (`reaction = 0`, `race = true`, `from` = each item's catalog standing label, title `L.ANY_STANDING`), and `L.NextCatalogReward(catalog, reaction, free)` skips them.

The catalog is sourced in `docs/rep-finder-rewards.md` and updated by `scripts/rep-rewards.py` (see [Data and Generators](<Data and Generators.md>)). Its rules live in `scripts/rep_rewards_sources.py`:

- `NOT_IN_FOREVER` items = `NO_CLIENT_DATA` plus `NO_FOREVER_SOURCE` (item -> rule `vendor` or `season`); the updater also removes them from the catalog.
- `REWARD_SOURCES`: the sourced quest and drop entries, which it validates and writes as `ns.Data.RepRewardSources` (with their `profession` and `giver`).
- `REWARD_RACES` (built from `RACE_MOUNTS`): `{ races, standing, source }` per catalog item; `--source races` adds the standing with that provenance, and the updater writes `ns.Data.RepRewardRaces` after `ns.Data.RepRewardSources` for every entry still in the catalog.
- `NO_FOREVER_VENDOR`: factions without a Forever vendor.
- `CLIENT_PRICE_VENDORS`: the sourced gold vendor items an unpriced reward needs for its client `BuyPrice` base price (the `base = true` money component).
- A vendor-skipped item is added once the ForeverDB cache shows it sold in Forever, whatever `--source` selects.

### Reward vendors (`Data/RewardVendors.lua`)

`ns.Data.RepRewardVendors`, generated by `scripts/rep-rewards.py` through `scripts/rep_rewards_vendors.py` from the ForeverDB cache plus the sourced `MANUAL_VENDORS` (rows in docs/rep-finder-rewards.md "Reward vendors"). It lists each faction's reward vendors as `{ npc, name, side? }`. Never edit it by hand.

### Hints (`Data/Hints.lua`)

`ns.Data.RepHints`, keyed by giver NPC id: a short `text` and an optional `entrance = { mapID, x, y, name, instanceID }` that the map pin marks when the client lacks the giver's map. A giver QuestieDB lists without spawns (an NPC inside a raid) is placed at its hint's entrance and carries `via`, the entrance name (`Givers.lua`); its waypoint reads "<NPC> via <Entrance>".

## Logic (`Logic/`)

`ns.RepFinderLogic` (`L`) is pure: standing, requirements, chains, grouping and faction order, with no game calls.

- **Requirements**: a prerequisite reads "Complete <quest>" on its requirement line and as the row reason. A prerequisite outside the faction's quest set carries `outside` (`available`, `progress` or `unavailable`) and `stateText` ("To pick up now", "In progress", "Not available yet"). Unknown names fall back to "Quest N" and "Faction N".
- **Chains**: `L.FoldChains` folds each chain into one entry, `rec.entry`: `key` (the chain head, which keys `R.view.expanded`), `chain`, `also` (branch steps), `members`, `ownGates` and `sharedWith`. Steps with a gate of their own carry `ownGate` and `gateReason`. `fm.entries` and `fm.memberOf` (quest id -> representative id) hold the result.
- **Grouping**: groups and their counts are per entry: `groups.available` (one-time quests) and `groups.repeatableNow` (repeatables that can start now), and so `fm.available` and `fm.repeatableNow`. `fm.open` stays per quest. The overview filter "To pick up now" (key `quests`) keeps a faction with either. `L.OVERVIEW_FILTERS` in `Logic/Grouping.lua` is the one ordered filter list; `R.SetOverviewFilter` validates against it. `L.OverviewLayout` lays out the overview; `L.OrderFactions` puts factions with open quests first.
- **Rewards**: `L.RewardGroupsOf(fm)` and `L.RewardCostsOf(fm)` pick a faction's or a currency's reward groups and costs (`kind = "currency"` costs for a currency).
- **PostRace** (`Logic/PostRace.lua`): `L.PostRace` applies Questie's checks after the race check (class, exclusiveTo, disabledByQuest, availableUntilCompleted, skill, spell, max level) to a quest a `side` fix opens.
- **Profession**: `L.Profession(q, env)` (`env.hasSkill(id, value)`, `env.hasRanks(ranks)`, `env.hasSpec(spec)`) returns what a quest needs of a profession from `requiredSkill`, `requiredRanks` and `requiredSpecialization`: `{ id, missing }`, `{ id, skill }`, `{ id, rank }` or `{ spec, missing }`, else `nil, "unknown"` or `nil, "other"`. `L.ProfessionText` writes "Requires <Profession> <skill>". `L.InheritProfessions(recs)` is in `Logic/Grouping.lua` (see [Professions](#professions-professionslua)).

## Implementation Notes

### Index and records (`Questie.lua`)

`enable` calls `R.Connect(QuestieLoader)`, which imports `QuestieDB`, `ZoneDB` and `DistanceUtils` and keeps `R.modules = { QuestieDB, QuestieProfessions }`. The first open starts `R.StartIndex`: it checks the Questie API (`R.MissingApi`), then walks every quest in `QuestieDB.QuestPointers` (plus fix-only quests) as the `ns.Async` job `KLH_RepFinderIndex` (yield per quest, one `QueryQuestSingle` of `reputationReward` each) and keeps those that reward one of the factions. The index (quest ids per faction) is saved account-wide in `global.RepFinder.index` by `IndexCache.lua` (`R.IndexCache`: `Key`, `Digest`, `Load`, `Save`) under a key of the client build, the versions of KLH, Questie and QuestieDB, and a digest of the wanted factions and the fixes that decide the index (`rep`, `quest`). A later session with the same key takes the saved index on the next frame instead of walking Questie; any change of the key walks Questie again and saves the new index. A damaged save, or one naming a faction no longer wanted, is ignored. Without `GetBuildInfo` or a database (tests) there is no key and nothing is saved. Only the index is saved: quest records and the model read Questie and the character state each session. Until the index is ready the window shows "Loading quests from Questie...". A missing loader or API, or an empty index, becomes a notice in the window and in chat. `R.StartIndex(onDone, quiet)` takes `quiet` (see [Offered index](#offered-index-repquestslua)).

`R.State(id)` maps Questie's `IsDoableVerbose` state to `open`, `log`, `progress`, `blocked`, `dropped` or `excluded`, after the fix gates. A quest Questie rejects for its race but a `side` fix opens runs the remaining Questie checks through `L.PostRace` (`R.AfterRace`).

`R.Record` builds a quest record: name, rep for the faction and losses to other factions, repeatable flag, prerequisites, giver, level, objective text, next quest in the chain, required items, and for an item-start quest the start item (`rec.startItem`) and where it comes from (`rec.dropFrom`). The start item also carries its icon and how many the player holds (`have`). A quest in the log gets its finisher and whether it is complete (`rec.complete`, `C_QuestLog.IsComplete`, refreshed on the player's `UNIT_QUEST_LOG_CHANGED`).

Start item sources (`Givers.lua`): `rec.dropFrom` is a fix's `dropFrom`, else QuestieDB's item data. `R.ItemDrop(itemId, QuestieDB)` reads the item's `npcDrops`, else `objectDrops`. `R.PickDrop` picks the source with the most QuestieDB spawns, then the lowest id, skipping ids without data (`others` = the other source names). `R.DropOf` locates it from QuestieDB spawns: `npcId` or `object`, `name`, `others`, and `mapID`, `x`, `y`, `zone` when known. A fix's `place` gives the place form described under [Quest fixes](#quest-fixes-dataquestfixeslua). `Givers.lua` also finds givers, finishers and hints.

Each required item carries `have` (`C_Item.GetItemCount`) and `need` from `ns.QuestItemCounts.Need` (`QIC`, `Core/QuestItemCounts.lua`), since QuestieDB's item objectives carry no count. It takes, in order: the quest log objective's `numRequired` (`QIC.Objectives`, read once per quest and only while `C_QuestLog.GetLogIndexForQuestID` finds it in the log, then `C_QuestLog.GetQuestObjectives`, matched by the item name in the objective text, or the only item objective when the quest asks for one item), the count learned from a hand-in dialog, then `ns.Data.RepTurnInCounts`; otherwise `need` stays unset. Hand-in items Questie's objectives lack (`extra` on a `RepTurnInCounts` entry, read through `QIC.Extra`) join the required items after Questie's, once each, with their declared count as the table fallback (8385 and 8388: 3 Darkspear Islands Mark of Honor 274895). `QUEST_PROGRESS` learns the required counts of every quest's dialog (`QIC.OnProgress`, account-wide in `global.RepTracker.counts`), whether or not the Rep Tracker runs, and a learned count refreshes the shown window; accepting a quest refreshes it through the quest log events.

`ChainNames.lua`: `R.NameChains` sets `rec.chainName` from BtWQuests' chain names when that optional addon is loaded. KLH never loads it, calls it only in `pcall`, and clears the cache on a BtWQuests `ADDON_LOADED`.

### Offered index (`RepQuests.lua`)

`ns.RepQuests` offers the Rep Finder's Questie index to other features (the Rep Tracker).

- `RepQuests.Ensure(onDone, quiet)` calls `onDone` at once and returns true when `R.index` exists. Else it starts `R.StartIndex(onDone, quiet)` and returns whether a build is running. `quiet = true` shows no notice when Questie is not ready, because the Rep Tracker asks without the user opening the Rep Finder.
- `RepQuests.Repeatables(factionID)` lists the faction's repeatable quests with a positive rep, sorted by id, as `{ id, rep, items, minRep, maxRep }`. `items` are the objective item ids; the bounds are the ones naming this faction, and a `QuestFixes` `maxRep` wins over Questie's. Excluded quests, shared quests (`L.SharedFrom`), `noQuests` factions and a missing index give none.

### Professions (`Professions.lua`)

`R.QuestProfession(id)` reads a blocked quest's `requiredSkill`, `requiredRanks` and `requiredSpecialization` through Questie's `QuestieProfessions` module (`HasProfessionAndSkillLevel`, `HasProfessionAndRankLevel`, `HasSpecialization`, and the name functions), every function checked with `type(...) == "function"`. It does this because `IsDoableVerbose` gives only the first failing reason and tests level and reputation before professions. Only when the module's functions are missing does it fall back to Questie's `DoableStates.PROFESSION_*` verdict. `R.Record` sets `rec.profession = { name, rankName?, skill?, rank?, missing? }`.

- With the profession but too little skill or rank, the quest is an ordinary locked one whose first requirement is "Requires <Profession> <skill>" (`L.ProfessionText`, reason `profession`).
- Lacking the profession or specialisation (`missing`), it is not counted in `fm.total`, `fm.done` or `fm.open`, never blocks `fm.allDone`, and is never available, a mark target or a route stop.
- `L.InheritProfessions(recs)` (called by `Model.lua` before decorating) passes a missing profession on to the later quests of its chain, not to quests in the log, and returns the count.
- `L.Group` lists them as `groups.professions = { { name, quests } }` by name ("Other professions" without one). The quest list shows them after Completed as one `UI.ZoneHeader` each, key `profession:<name>`, collapsed by default (`R.IsCollapsed`).
- `S.EmptyText(groups, fm)` reads "Nothing to pick up now." for a faction with only such quests, and the overview row's locked tooltip reads "The quests left need a profession you do not have."
- `Events.lua` refreshes 2.5 s after `SKILL_LINES_CHANGED` (Questie reads the professions 2 s after it).

`R.SourceProfession` (for a reward quest neither in the faction's records nor known to Questie) runs `L.Profession` on `{ requiredSkill = { id, 1 } }` with the source entry's own `profession = { id, name }`; the name comes from Questie, else the entry. It is nil without Questie's profession module.

### Shared quests (`kin`)

Sibling factions pass a share of their quests' reputation to each other: the four Alliance cities, the four Horde cities and the Steamwheedle towns. QuestieDB lists those shares as rewards of their own, so such a faction carries `kin` in `ns.Data.RepFactions` (`"alliance-cities"`, `"horde-cities"`, `"steamwheedle"`).

- `L.SharedFrom(factionId, rewards)` (`Logic/Grouping.lua`) returns the sibling of the same `kin` that gets strictly more reputation from the quest (the most, then the lowest id), else nil: a tie is not shared, a faction without `kin` never is, and a faction of another kin or none never takes a quest away. `R.Record` stores it as `rec.sharedFrom`.
- Like a quest behind a missing profession, a shared quest is not counted in `fm.total`, `fm.done` or `fm.open`, never blocks `fm.allDone`, is never one to pick up (`fm.available`, `fm.repeatableNow`, the overview row), not in progress (`fm.inProgress`) while it is in the log, and never a mark target or a route stop for that faction. A completed shared quest is not listed under Completed. `ns.RepQuests.Repeatables` leaves it out too, so the Rep Tracker offers a turn-in only under the faction it gives the most to.
- After folding, an entry is shared (`rec.shared`) when at least one of its steps is shared and every other step is either shared or a lead-in from outside the faction's set (`outside`, in `fm.extra`) that gives it nothing, so a chain started by such a lead-in is shared too (`repfinder_shared_leadin_test.lua`); a shared step inside a chain of the faction's own stays in that chain. `L.Group` lists shared entries as `groups.shared`, which the quest list shows last, after the profession groups, as one `UI.ZoneHeader`, key `shared`, collapsed by default. Its title is `L.SharedTitle(kin)`: "Shared from other towns" for `steamwheedle`, else "Shared from other cities" (`L.KIN_PLACES`).
- A faction with nothing left but shared quests reads "Nothing to pick up now." in its list and "The quests left give more to other cities." (`L.SharedLine(kin)`) in its overview row tooltip.

### Totals over factions

One quest can reward several listed factions. `L.Group` returns the ids it counts as `groups.availableIds` and `groups.repeatableIds`, and `R.BuildModel` counts each id once in `model.available` and `model.repeatableNow`. So the overview headline, `R.HubCount`, the Today "Reputation quests" line, `R.HubCell` and `helper.state` count distinct quests, while each faction's `fm.available` and `fm.repeatableNow` (its row, "Most: ...", `R.HubFactions`) stay per faction.

### Model (`Model.lua`)

`R.BuildModel` builds one faction model (`fm`) per faction of the player's side:

- Each record is decorated with its requirements (`L.Requirements`), `inProgress`, `canStart`, the first unmet reason, `awaitsItem` (not in progress, and the start item is the only unmet requirement), its chain and chain rep, and its hint.
- Chain steps that give the faction no reputation get records in `fm.extra`; they are not counted in totals or groups. `R.Rec(fm, id)` looks in `fm.recs`, then `fm.extra`.
- `L.FoldChains` folds each chain into one entry (see [Logic](#logic-logic)).
- `R.UpdateTravel` times every giver and located drop NPC with `ns.RoutePlanner.TravelTimes`, using the Turn-in Route's hearth and teleport settings. A quest awaiting its item is timed to its drop source as `rec.dropTime` (chain steps in `fm.extra` too), shown in the map pin tooltip. Times are cached until `R.Retime`; `R.ShowPage` calls `R.RetimeIfMoved()`, which retimes only when the player's map changed or the times are 10 minutes old.
- `L.Group` sorts entries into zones (by travel time), repeatables and later quests, and counts `available` (one-time quests to pick up now) and `repeatableNow`.
- Profession quests are handled as described under [Professions](#professions-professionslua).
- Each `fm` also gets its standing, rewards, next reward group, `repNow`, `discovered`, `upcoming`, `allDone` and `exalted`. `L.OrderFactions` puts factions with open quests first.

Without quest data a fallback model keeps the factions, standings and rewards with the notice in `questsUnavailable`. While the Questie index builds, the fallback model carries `indexing = true`, never `loading`, which would hide the Overview list. A real model is one with `loading == false`, no `questsUnavailable`, no `R.notice` and not `R.outdated` (`R.RealModel`, shared with `RouteGivers.lua`).

### Currency entries (`Currencies.lua`)

`R.CurrencyModel(entry)` and `R.AddCurrencies(model, list)`, called by both `R.BuildModel` paths, turn each `ns.Data.RepCurrencies` entry into a model entry whose one flag is `fm.currency` (`id`, `held`, `max`, `groups`, `costs`):

- Read from `C_CurrencyInfo.GetCurrencyInfo` through `ns.Plain`. `max` is nil unless the client gives one above 0; no cap is stored. Discovered = the client flag, or held above 0.
- It never calls `C_Reputation`, Questie, the Rep Tracker, `RepQuests` or a route source; those read only `ns.Data.RepFactions`.
- `L.RewardGroupsOf(fm)` and `L.RewardCostsOf(fm)` pick its groups and `kind = "currency"` costs.
- Its overview row shows the held amount ("80" or "80 / 250", `R.UI.CurrencyText`) in white where the standing sits, no bar, and the dash; tooltip: gold name, white "N held", grey note.
- Its page shows "N held" instead of the standing bar, opens on Rewards (the page's `activeView` is kept for factions) and hides Quests, Rewards, Track this faction and Add givers to route (`noQuests`). Its reward headers have no status.
- The overview filter All shows it, Discovered when discovered, To pick up now never, and Hide completed never hides it.

### Map and marking (`Map.lua`, `MapMarks.lua`)

`Map.lua` holds `R.Located(npc)` (the NPC when it has a map id) and nothing else about waypoints: `R.ShowOnMap`, `R.MarkAll` and the mark control ask `ns.Waypoints` through `Wp.Can("marks")`, `Wp.Provider()` and `Wp.ManyMarksReason()`. The map verb is "Mark" everywhere, and the map actions show no message. `R.MarkAll`, `R.ShowOnMap` and `R.ShowPrereqOnMap` return nothing.

- `R.MapNpc(rec)`: the finisher while in progress, else the giver, else a located drop source only while the quest awaits its item (`rec.awaitsItem`). A place source is titled "<item> via <entrance>".
- `R.MapPoint(npc, hint)` returns the point and its waypoint title: the NPC's point when the client knows its map (it needs its map, x and y; "<NPC> via <Entrance>" for a giver placed at its entrance), else the hint's entrance with the title "<NPC> via <Entrance>". An NPC with neither is no target.
- `R.CanShowOnMap(rec)` and `R.CanShowPrereqOnMap(req)` tell whether such a point exists; they gate the detail pin and the prerequisite line.
- `R.ShowOnMap(rec)` places its point through `ns.Waypoints.Show` under the defer key `KLH_RepFinderMap`, through whatever provider is chosen (with the arrow unless a route uses it). It never opens the world map. `R.ShowPrereqOnMap(req)` does the same for an earlier quest outside the faction that can be picked up now.
- `R.CanShowVendorOnMap` and `R.ShowVendorOnMap` (defer key `KLH_RepFinderVendor`) mark a reward vendor; `R.ShowRewardQuestOnMap` (`RewardQuest.lua`, defer key `KLH_RepFinderRewardQuest`) marks a reward quest's giver.

Mark all (`MapMarks.lua`):

- `R.GiverStops(fm)` (each quest id once) returns stops (`mapID`, `x`, `y`, `name`, `hint`, `quests`, `questIds`, `levels`, one per point) and the unlocated count.
- `R.MarkTargets(fm)` lists one point per located giver of a quest to pick up and per located drop NPC of a quest awaiting its item (no repeatables), at the point `R.MapPoint` gives, and returns the count of targets without a map point second. `R.Unmarked` = `ns.Waypoints.Unmarked`.
- `R.MarkAll` goes through `ns.Waypoints.AddAll` under the defer key `KLH_RepFinderMarks_<faction id>` and adds a waypoint through a `marks` provider for each target that is not already a waypoint (`WaypointExists`). It never removes any; marks go the provider's way.
- `R.RefreshMarks` registers with `ns.Waypoints.OnChanged`: the provider's added and removed events repaint only the Mark all control and the detail's map button, coalesced into one `C_Timer.After(0)` per frame, so the mark count follows waypoints added or removed anywhere without rebuilding the list. A provider change (`Wp.OnProviderChanged`) redraws the shown window. Mark all itself redraws nothing.

### Route givers (`RouteGivers.lua`)

- `R.GiverStops` is the base of `R.MarkTargets`, so Mark all and the route use the same givers. A quest id seen twice (a chain representative) is listed once.
- `RouteGivers.lua` registers the source `repgivers` (title "Rep givers", order 30, verb "Pick up", `stopIcon` `questAvailable`, `refresh = true`, `questLog = false`) through `R.RegisterRoutes()` (called by `enable`).
- Per character in `ns.CharData("repFinder")`: `routeFactions` (id -> true, the chosen factions) and `routedGivers` (quest id -> faction id, written by `collect`).
- `R.RouteFactions()` gives the sorted chosen ids. `R.AddFactionToRoute(id)` sets `routeFactions[id]` and calls `RP.AddSources({ "repgivers" })`; it returns false without a ready planner. `R.RemoveFactionFromRoute(id)` unchooses it and calls `RP.StopDone` for every quest of `routedGivers` for that faction: it reassigns quests another chosen faction offers and drops the rest through `RP.StopDoneMany(ids, key)` (one refresh). Without a real cached model it cannot see a quest another chosen faction shares, and drops it.
- `collect` reads the cached model (`R.CachedModel()`) and never builds: an outdated one still counts and queues `R.QueueRefresh()`; without a real model it starts `R.Prebuild` on the next frame and returns `nil, reason`, so the planner keeps the faction's stops and shows the reason. It is safe inside an `ns.Async` job. It unchooses a faction with no giver left (no stop and no unlocated giver), only from a real model.
- `count` is the number of giver stops and reads only the cached model. It is nil without `R.index` or without a real model, so a refresh carries the stops.
- `done(questId)` is true when the quest is completed or in the log, and forgets its `routedGivers` entry.
- None of them starts the index. `R.GiverPlan` is memoised per model and skipped while Questie is not ready.
- **Choosing factions**: the faction page has no route button. The Rep givers add tool on the Route page (`Features/TurnInRoute/RouteSourcesPanel.lua`) opens a menu to add or remove a faction, which calls `R.AddFactionToRoute` or `R.RemoveFactionFromRoute`. Tests: `repfinder_route_test`, `repfinder_givers_button_test` (the page has no button and the source still works; `repfinder_givers_load.lua` loads the source for other tests).

### State and settings (`State.lua`)

- `R.view` holds the open faction, the selected quest per faction, the expanded chain (at most one open), the search text and the step trail. The open faction is kept five minutes after the hub closes or another section is selected.
- Selection: `R.SelectRow` and `R.ToggleChain` for rows and the chain icon, `R.SelectStep` for step rows and other selections; opening a chain selects its first step not done. `R.Reconcile` keeps the view valid after each model build and reopens the chain holding a selected step. `R.SelectQuest(factionId, questId)` selects a quest from outside the list (the Rewards page's quest link). A click that leaves the open chains as they were repaints the selection on the existing rows (`page:Reselect(view)`) instead of rebuilding the list; quest rows lay out once each.
- Profile settings (`ns.GetSettings("RepFinder")`): `lastFaction`, `hideFinished` (the Hide completed toggle: hides Exalted factions and factions whose quests are all completed, `fm.allDone`; the Favourites shelf and search ignore it) and `collapsed` (quest list headers by key: `repeatable`, `later`, `zone:<name>`, `profession:<name>`; repeatable, later and every profession group start collapsed).
- Per character (`ns.CharData("repFinder")`, surviving profile switches): `favourites` (faction ids in star order; `R.ToggleFavourite`), `filter` (`all`, `discovered` or `quests`) and `kindCollapsed` (overview groups by kind key), plus the route keys above.
- Search: the text lives in `R.view.search`. It clears on each real open (not a repeated `show`) and when the closed view expires. `R.SetSearch` trims through `R.Trim`, which the search box shares; a blank text clears it.
- Stepping: `R.OverviewOptions()` feeds `L.OverviewLayout`, and `R.StepFaction` steps in its display order. When the open faction has left that order (filter, Hide completed, collapse), it walks on from its place in `R.view.trail`, else in the unfiltered layout. The trail is the last order that held it, kept by `R.Reconcile` and `R.StepFaction` only while no search is active, and cleared by `R.SessionStart`, `R.ShowOverview` and `R.SelectionOpened`. `R.StepTarget(model, delta)` gives the target `R.StepFaction` would open, without opening it.

### Hub

- **Hub section**: `R.HubSection` registers `reputation` (group `track`, order 10, title "Reputation", icon `hubReputation`) with `build` = `R.UI.CreatePage`, `show` = `R.ShowPage(target)`, `count` = `R.HubCount` and `refresh` = `R.RefreshActions` (refreshes the shown faction page's actions, `Page.lua`). `R.HubCount()` reads only the cached model: `model.available` (one-time quests to pick up now, repeatables not counted) as a bare number string when above 0, else nil (also before the session's first model). While the model is outdated it keeps reading the last model.
- **`R.ShowPage(target)`**: the hub may call `show` again while the page is current (selecting Reputation again, a deep link), so it keeps the view. `R.SelectionOpened()` (clears the search and the step trail) runs only on the first show or after a real close or section switch (an ancestor hide leaves the view open). Then `Retime` and the index start; `target.faction` opens that faction. It redraws the cached model when the page is open and the model is a real one (`loading == false`), else it rebuilds through `R.Render`, so selecting Reputation on a notice retries the build.
- **Reset**: the view resets only after a real hub close or a switch to another section. An ancestor hide (the UI hidden) or another section's failed build keeps it; the page's `OnHide` tells them apart (it checks again one frame later). It also closes an open Show menu.
- **Hub entries** (all from the cached model, read through `R.CurrentModel()`; never build the index or call Questie):
  - `hub.today`: one "Reputation quests" line (value the total to pick up, detail "Most: <name> (<n>)" for the two factions with most, so empty until the Reputation page has rendered once in the session), then one line per start item in the bags whose quest can start (text the item, `iconFile` the item icon, detail "Starts <quest> (<faction>)", target that faction; once per quest, sorted), from the cached `R.window.model`; it walks only `model.starts`, the records with a start item that could start, which the build lists.
  - `hub.progress`: the "To pick up" cell (`R.HubCell`; see [Core](<Core.md>), hub progress data).
  - `hub.helper.state`: "N to pick up", or "Open Reputation to count quests" before the session's first model.
  - The Factions panel of Today is filled by `R.UI.FillHubFactions` (`UI/HubFactions.lua`, from `R.HubFactions(limit)`): starred factions, the ones with the most quests to pick up and, as many as fit, the ones closest to their next standing.
- **Outdated model**: a data event while the page is hidden marks the model outdated (`R.outdated`). Every hub reader (`today`, `helper.state`, `R.HubCount`, `R.HubCell`, `R.HubFactions`) then keeps reading the last model, so the numbers may be a few seconds old but never blank. When the hub shows another page and `R.index` exists, `R.QueueRefresh` rebuilds the model once in the background, at most once per 5 seconds (the shown page keeps its half second), and the rebuild's `R.Render` calls `ns.Hub.Refresh()` once. The rebuild is deferred in combat, so after reopening the hub in combat with an outdated model the Rep Finder numbers on Today, the rail and Helpers keep their last values until combat ends. Nothing runs while the hub is hidden, and the index is never started from a hub function.
- **Before the first model**: only a session without a built model shows the Factions empty state "Open Reputation to list factions here." ("Loading factions..." while the Questie index builds, when the fallback model carries `indexing = true`; the cell's detail and the helper state then read "Loading quests"), and the cell "-". The index-done callback renders only while the page shows, else calls `R.QueueRefresh()`, so Today gets its factions from that background rebuild without another open.

### Page (`UI/`)

`R.UI.CreatePage(host, width, height)` (`UI/Page.lua`) builds the Reputation page: an unnamed 800x470 frame that fills the hub's page host, in the Dungeon Journal's style (Journeys tab). It is the old window body, with `win.body = win`: no title bar, gear or position of its own; the hub window, title bar, Escape and settings gear are the hub's (see [Core](<Core.md>)), and the hub's gear opens the options. Escape closes the hub from any page, and the Factions button goes back. Hiding the page or switching to a faction page closes an open Show menu.

With EllesmereUI (EUI) loaded the controls are skinned through `Core/Skin.lua` and content stays flat (no bordered panels); otherwise Blizzard atlases are used, each with a plain fallback when the client lacks it. Every Rep Finder control uses `UIMenuButtonStretchTemplate`. `ZoneHeader`, `HideToggle`, `EmptyState` and `MarkButton` moved to `Core/UI/` when the Library Books window needed them. The page uses the core components of `Core/UI/` (see [UI](<UI.md>)).

#### Style (`UI/Style.lua`)

`R.UI.Layout` is the shared geometry. Shared spacing lives there; file-local constants cover single-use offsets. It copies `PAD`, `GROUP_GAP`, `ROW_GAP`, `BOTTOM`, `LABEL_X`, `HEADER_H`, `STATUS_ICON` and `SMALL_ICON` from `UI.Layout`, and adds the window width, nav, header, divider and content top, `NAV_GAP` and `NAV_TOP`:

| Constant | Value | Use |
| --- | --- | --- |
| `PAD` | 14 | the one content edge of every page |
| `GROUP_GAP` | 10 | before every group header after the first, on the overview, quest list and rewards |
| `ROW_GAP` | 4 | after a header and between rows and columns, reward rows included |
| `BOTTOM` | 10 | the bottom inset of every scroll area |
| `LABEL_X` | 10 | the x of header labels, hints and empty lines |
| `HEADER_H` | 26 | header and title rows |
| `TILE_PAD` | 14 | a tile's inner edge |
| `HEAD_GAP` | 16 | between the faction header text and the standing column |
| `SECTION_GAP` | 14 | between detail sections |
| `COLUMN_GAP` | 16 | between detail columns |
| `STATUS_ICON` | 14 | status, loss and rep icons |
| `SMALL_ICON` | 12 | step, requirement and outside-state icons |

`R.UI.Style` (`S`): the shared text roles, `NORMAL_FONT_COLOR` and friends, `FACTION_BAR_COLORS` by reaction, `GetQuestDifficultyColor`, template buttons, page buttons, and the Journeys divider at `DIVIDER_X` (733 wide), else a flat 1 px rule from `PAD` to the right `PAD`, placed by the divider itself on every looks change. Helpers:

- `S.NpcText(npc)` writes every NPC as "Name (Zone)" (Start, End, drop source, the map pin tooltip).
- `S.EmptyText(groups, fm)`: "All quests completed.", "Only repeatable quests to pick up now." or "Nothing to pick up now.".
- `R.UI.MarkDone(texture, size)` calls `UI.Textures.ApplyDone`. `R.UI.Plural` calls the core `UI.Plural(n, one, many)`. `UI.Minutes(minutes)` writes "N min" under 60, else "<h>h <mm>m", zero-padded (the Route cell adds " left", the Route running entry shows it as its value).
- `S.SEP` falls through to `UI.Style.SEP`, the middle dot separator.
- `S.ButtonFace` is the core `UI.Style.ButtonFace`, reached through the feature Style's fallthrough (the mark control and the Hide completed toggle). `UI.Style.Button`'s `SetActive(false)` dims that face to `UI.DISABLED_ALPHA`, so no caller dims its own icons.
- `S.PaintRule(tex)` (= `UI.PaintRule`) paints every Rep Finder rule (divider, `ZoneHeader` rule, detail rule) with `UI.RuleColor()`: the accent at `UI.RULE_ALPHA` while skinned, else the palette line.
- `R.UI.QuestLevel`: the quest level when it is a number above 0, else the required level; rows, steps and the detail all use it.

#### Shared frame (`TopFrame.lua`, `PageActions.lua`)

- `R.UI.TopFrame`: the nav row (22 px arrows and Factions), header slot, divider (centred in its 16 px slot) and content top, which the overview and the faction page share. On the overview Factions is pressed and the arrows open the first or last faction. Each arrow's tooltip is the gold "Previous faction"/"Next faction" and, in grey, the faction it opens, from the `stepName(delta)` handler (`R.StepTarget`).
- `R.UI.Call(handlers, name, ...)` is the one handler caller the overview and faction page share; it returns the handler's results.
- `R.UI.PageActions(buttons)`: `actions:Refresh(fm)` calls each button's `Refresh(fm)`. The faction page passes only the Plan writs link (`UI/WritLink.lua`), anchored `NAV_GAP` left of the Quests button. Faction tracking starts from the Tracking page (or the Rep Tracker watcher menu, `RT.Track(factionID)`) and route givers are chosen on the Route page's Rep givers add tool. Test: `repfinder_track_test.lua` (the page has no track button).

#### Overview (`Overview.lua`, `FactionRow.lua`, `SearchBox.lua`, `FilterButton.lua`)

Header: the "Factions" title at the header's left edge and the summary on the left of the header slot; the search box, the "Show: <filter>" button and the Hide completed toggle on the right, each 8 px apart, the toggle on the header's right edge (the 786 content edge), right of the Show button.

- Summary: "N quests to pick up now" counts one-time quests; "Only repeatable quests to pick up now" when there are none but `model.repeatableNow > 0`. No summary state has a trailing period.
- Search and the Favourites shelf ignore the filter and Hide completed. Search and filter changes redraw from the cached model.

The list from `L.OverviewLayout`:

- The Favourites shelf: always shown, its header a permanently locked `ZoneHeader`, and "Star a faction to keep it here." at x 10 when empty and no search. A starred faction shows only on the shelf.
- Then one `ZoneHeader` per kind, 10 px below the previous group, collapsible (`onKindToggle`) and locked while searching (`h:SetLocked`: no expand art and no toggle). Its count reads "shown/total" when the filter or Hide completed hides some; `group.total` counts the kind without starred factions. A group the filter empties stays as "0/n"; a search drops groups without a match. `layout.empty` = nothing visible.
- Rows in two 384 px columns at x 0 and 388 inside the grid at `PAD` (the scroll thumb in the right margin), left to right then down, 4 px between lines.
- No match shows "No faction matches <text>." in small grey at x 10, like the shelf hint.

**`FactionRow.lua`** (`R.UI.FactionRow`, the 384x26 overview row):

- A flat tile (`UI.PanelFill`, never `UI.SkinPanel`, which would fade its regions), with everything but the star on `row.content`, so dimming and EUI skins never reach the star.
- A 20 px masked icon (desaturated for an undiscovered faction), the gold name (146 px), the standing name at x 182 over a 60x6 standing bar (fill and track in the standing colour, the fill repainted on EUI looks changes).
- Then fixed status columns. `row.state` is `exalted`, `none`, `nodata`, `available`, `done`, `repeatable`, `progress` or `locked`, in that priority: something to pick up beats in progress. `repeatable` = only repeatables can be picked up now (`fm.repeatableNow`; tooltip "Only repeatable quests to pick up now.", no rep). The state draws a 14 px status icon centred at x 261 (`row.statusIcon.iconName`: `questAvailable`, `questRepeatableNow`, `questInProgress`, `lockQuest`, or the done check from `R.UI.MarkDone`), or a body grey "-" for `none`/`nodata`. The count sits at x 271 (available, repeatable or in-log quests). At right -26 sits the rep now (`fm.repNow`), or the 12 px clock marker when the upcoming text applies (nothing, repeatables included, to pick up) and quest data is available.
- Exalted dims `row.content` to `UI.IDLE_ALPHA`.
- Tooltip: the name, the faction `note`, the upcoming text, one line saying what the state means ("N quests to pick up now", "N quests in progress", "Not available yet: needs a higher level, more standing or an earlier quest."), and "Not met yet" for an undiscovered faction. The state line is white for a state with something to do (`available`, `progress`, `repeatable`) and grey for every other state and for "Not met yet". An `available` or `repeatable` row with quests in progress adds a "N quests in progress" line.
- A 16 px star (`star`/`starEmpty`: EUI's star glyphs while skinned, gold when starred, else the Blizzard atlases at 16x14; never accent-tinted, hover included: while skinned the star's hover colour is gold) at `UI.IDLE_ALPHA` unless starred. It calls `onStar` and never opens the faction. Tooltip: gold "Add to favourites"/"Remove from favourites" and the faction name in grey. Without any star texture an 8 px gold square stands in, filled when starred.

**`SearchBox.lua`** (`R.UI.SearchBox`): a `Layout.BAR_WIDTH` (180) x 22 host button skinned as a button (`UI.SkinButton`, the template caps in `UI.SkinReplaces`) holding a `SearchBoxTemplate` edit box (`host.box`, inset 6/2/1) with its magnifier, clear button and the `Instructions` placeholder "Search factions", both at `body`.

- The template's scripts are hooked, never replaced: `onChange` runs on every typed change, Escape clears a non-empty box and searches again, the clear button searches again when the box had text.
- `host:Sync(text)` follows the view's search without eating a trailing space.
- The box locks the host's highlight on OnEnter and unlocks it on OnLeave, so EUI's button hover covers the field.

**`FilterButton.lua`** (`R.UI.FilterButton(parent, handlers)`): a thin wrapper of the shared `UI.FilterButton` (`Core/UI/FilterButton.lua`): the "Show: <filter>" button, fixed at `Layout.BAR_WIDTH` like the search box beside it, `b:SetState(filterKey)`, and its `UI.DropdownMenu` of All, Discovered and To pick up now. Its entries come from `L.OVERVIEW_FILTERS`. It has one width, 150 to 220 px, fitting the widest "Show: <filter>" label plus padding, so it never changes with the state. That width is measured on a hidden font string `b.measure` given the label's own font (`UI.Style.MatchFont`, again on each fit and looks change), never on the shown label. The label is centre-justified and centred, truncating inside the button. Tooltip: gold "Show", the filter in grey (it names only the filter).

**Hide completed** (`UI.HideToggle(parent, { title, shownText, hiddenText, onToggle })`, `Core/UI/HideToggle.lua`, shared): the Rep Finder passes "Hide completed" and its two factions lines, and `onToggle` calls `onHideFinished`.

- A 22 px stretch button like the mark control, with no label. Its icon carries the state like the star and the chain icon, and it is never pressed (pressed means the current view).
- An open eye (`completedShown`: EUI `icons\eui-visible`, else the `socialqueuing-icon-eye` atlas, 24x25) at `UI.IDLE_ALPHA` while completed factions show, and a crossed-out eye (`completedHidden`: EUI `icons\eui-invisible`, else `transmog-icon-hidden`, 36x30) at 1 while they hide, drawn through `UI.Textures.DrawDims(name, 14)` on a `UI.Style.ButtonFace` child frame. With neither (no EUI, no atlas, and the Forever client has no eye file) a plain 6 px dot at the same alphas, never the done check.
- `t:SetState(on)`, `t.on`. Tooltip: gold "Hide completed" and the grey "Exalted and completed factions are shown." or "... are hidden.". A click calls `onToggle`.

#### Faction page (`FactionPage.lua`, `Crest.lua`, `EmptyState`)

- The nav row: arrows, Factions, Quests and Rewards. The Quests and Rewards view buttons are stretch buttons like Factions, the current view pressed, not EUI tabs, both `Layout.VIEW_WIDTH` 88 px wide like the Plan writs button beside them, at the nav row's `NAV_TOP` like Factions and the arrows.
- The header: the crest, name, home and the 335x18 standing bar, its fill always in the standing colour like its track and the crest (repainted on EUI looks changes, which recolour skinned fills), never a bordered panel. The faction `note` sits right under the bar (no "Next:" label), in full on hover only when cut. An announced `upcoming` text shows under the home line in small white after a 12 px `upcoming` clock (gold square fallback), in full on hover when cut.
- `Crest.lua`: the 60 px ring with a standing `Cooldown` swipe in the standing colour around a 40 px masked icon; no completed state.
- A faction that lists nothing (no zones, repeatables or later quests) hides the list and the detail pane and shows `UI.EmptyState` centred in the content area (`page.emptyArea`), with no line (the header carries the upcoming text). Heading: `noQuests` first, then `questsUnavailable` (the overview row's priority): "No reputation quests in WoW Forever." for `noQuests`, else the `questsUnavailable` text, else `S.EmptyText`.
- With only repeatable or later quests the list starts with the one-line `S.EmptyText` in small grey at x 10.
- `UI.EmptyState(parent, width)` (`Core/UI/EmptyState.lua`; width default 360, the heading follows it) is the one centred empty state of the Quests and Rewards views: the faction icon at 48, desaturated at `UI.DISABLED_ALPHA`, and a gold heading. `e:Set({ icon, heading })` sizes the frame to its content; the caller anchors and shows it.

#### Quest list (`QuestList.lua`, `QuestRow.lua`, `StepRow.lua`, `ZoneHeader`, `MarkButton`)

**`QuestList.lua`**, the left pane, with no heading:

- The done check and "N/M" in small white (hover "N of M quests completed").
- The mark control, then the list: quests by zone (`UI.ZoneHeader` headers), then repeatables, later quests, completed quests and one collapsed group per profession the player lacks. A chain row expands into its step rows.
- One chain is open at a time: a row click or the chain icon opens a chain (selecting its first step not completed) or collapses the open one (selecting its row), a step click selects that step, and selecting another entry collapses the open chain.

**Mark control** (`UI.MarkButton(parent, { state = fn -> active, line, count; onClick })`, `Core/UI/MarkButton.lua`; `:Refresh()` repaints count and state):

- A 52 px stretch button with no label: the `mapPin` at 14 (else a plain dot) and the target count in small white, centred together on a fixed two-digit slot width measured on a hidden "00" string (`b.measure`). The count keeps its own width, so three digits are never cut, and the pin never moves when the count changes. Both sit on a child frame so EUI restrips keep them, dimmed to `UI.DISABLED_ALPHA` while inactive.
- Mark only: never pressed, its count always shown, and a click only marks.
- Active while some target is not yet a waypoint. Else inactive with a reason: `Wp.ManyMarksReason()` while the resolved provider has no `marks` ("Install TomTom to mark many places.", "<provider> shows one waypoint at a time. Choose TomTom in the General settings.", "Update TomTom to 4.4.0 or newer."), "Every NPC is already marked.", "No map location known." when there are quests to pick up but no target has a map point (the count `R.MarkTargets` returns second), else "No quests to pick up now.".
- Tooltip: gold "Mark all on the map", then in grey the count ("N NPCs to mark": targets without a waypoint, givers and drop NPCs together) or the reason. While `InCombatLockdown()` the active control adds "Runs after combat.".

**`QuestRow.lua`**: 36 px quest log rows tinted by difficulty, with no route buttons.

- The rep sits right-aligned in a fixed column (`row.repBox`: as wide as the hidden "+00,000" measure string that `R.UI.RepSlot` hides, or the rep text when wider, as high as the text). The loss icon sits 3 px left of that column, centred on the rep line, so the icons of all rows form one column.
- Every loss icon (rows, steps, the detail header and the body's reputation lines) is drawn by `R.UI.PaintLoss(icon, size, relativeTo, relativePoint, x, y)`, centred with the `repLoss` glyph offset, else a red square.
- `R.UI.QuestIcon`: in the log, `questActive` (gold ?) only when `rec.complete`, else `questInProgress` (`SideInProgressquesticon`, 16x18, drawn through `UI.Textures.DrawDims`; fallback a desaturated ?); a complete repeatable `questRepeatable` (blue ?). Not in the log: `lockQuest` when it cannot start for a reason other than its start item (the lock wins), else `questItem` for an item-start quest (`rec.awaitsItem` or startable), a startable repeatable `questRepeatableNow` (blue !), as on the overview row.
- Line 2 never says "In progress" (the icon does). It shares its room between "Next: <quest>" and the state, which never runs past the row edge.
- Hover is the white `UI.HOVER_ALPHA` wash and the selection the difficulty colour at `UI.SELECTED_ALPHA`, both BLEND on one full-height manual `UI.HoverWash` (`row.hl`, step rows too), in both looks.
- A row whose title or line 2 is cut shows both in full on hover (`UI.IsCut`), only a blocking state part in red.
- A chain entry shows its name, the inline chain icon, "Next:" on line 2 and the chain rep still to earn. The chain icon is our own `Media/chain.png` (source `scripts/media/chain.svg`) in both looks, drawn at 16, full colour when expanded and desaturated at `UI.IDLE_ALPHA` when collapsed: a `UI.IconButton` that tints with the accent on hover only, its expansion kept in `expanded` (`SetExpanded`), never the accent-pressed state.

**`StepRow.lua`**: 18 px chain step lines: marker, number, name and rep (a fixed column as wide as the hidden `row.repSlot`, so loss icons line up). Number and name are white for the current step, else the grey colour (no extra alpha). A cut step name shows in a tooltip. It also draws the "Also unlocks" label.

**`ZoneHeader`** (`UI.ZoneHeader`, `Core/UI/ZoneHeader.lua`): 26 px headers.

- The `options_listexpand` 3-slice in the Blizzard look; with EUI or without the atlases a flat header, no fill or border, with a 1 px rule at the bottom (`S.PaintRule`). Repainted through `UI.OnLooksChanged`.
- A 12 px fold arrow (`foldOpen`/`foldClosed`: EUI's down and right arrows while skinned, else the `ChatFrameExpandArrow` triangle, rotated down when open). Never +/- text, which read like the rows' n/a dash.
- `SetStatus(name)` shows a 14 px icon 6 px after the count: `done` for the done check or a texture name such as `lockQuest`; nil hides it.
- `SetLocked` = not collapsible: no fold arrow, disabled.

#### Detail (`DetailPage.lua`, `DetailBody.lua`, `DetailMapButton.lua`, `ItemEntry.lua`)

**`DetailPage.lua`**: hidden while no quest is selected, so it has no empty text. One flat tile like the overview rows: a plain frame with `UI.PanelFill` in the raise colour at 0.6, no inset art and no EUI panel border.

- The state icon (`R.UI.QuestIcon`, at 16 before the title; hovering the title names the quest and its state in words), the title in the row's difficulty colour (`R.UI.QuestLevel`), the quest's own rep with the loss icon at the right edge (never a chain sum; the chain shows only in the list), "Level N" in white and the zone (no state words; the title tooltip adds them in grey when the title or the meta is cut). The title leaves room for the pin and the loss icon.
- A reputation line's faction name shows in a tooltip when cut.
- A rule, then the body down to the inset's bottom. There is no footer.

**`DetailBody.lua`** (`R.UI.DetailBody`), the scrolling body:

- Objectives full width, then Start/End, Required items and Notes on the left and Requirements and Reputation (only when the quest lowers a reputation) on the right; one column below 380 px. Its headings are in `R.UI.DetailText`, all plain labels, Notes without an icon.
- An item-start quest whose item is held (`startItem.have > 0`) without a giver reads "Use <item> from your bags." as its Start, and counts as to pick up now.
- Notes adds the source line "Dropped by <NPC> (<zone>)" or "Contained in <object>", with "and N others", or "Drops in <place>" for a place source.
- Requirement lines: a prerequisite outside the faction's quest set says its state on its "Complete <quest>" line. Its `stateText` is drawn as a 12 px (`SMALL_ICON`) state icon at the line end (`line.outsideIcon`: `questAvailable`, `questInProgress`; none for `unavailable`, whose line lock already says it), its tooltip the words; `RequirementLine:SetEndRoom` keeps the text clear of it. When it is available now and `R.CanShowPrereqOnMap` finds a map point, a click on the line marks its giver (`R.ShowPrereqOnMap`; hover: gold "Mark on the map" and the giver as "Name (Zone)" in grey).

**`DetailMapButton.lua`** (`R.UI.DetailMapButton`): the map pin, a 20 px `UI.IconButton` with the `mapPin` texture (EUI's `icons\coordinates` while skinned, else the `Waypoint-MapPin-Untracked` atlas, native 30, else a plain dot) immediately after the quest title, idle-dimmed.

- Disabled only when `R.CanShowOnMap` is false. `R.ShowOnMap` shows one point through whatever provider is chosen, as the prerequisite line does; only Mark all needs a `marks` provider, and with no provider at all nothing is marked, which the tooltip says.
- Tooltip: gold "Mark on the map", then in grey the reason an action is unavailable, or the target as "Name (Zone)", with ", N min away" for a giver or drop NPC not in progress. "No map location known." when there is no target NPC, or it has no map the client knows and no entrance. While `InCombatLockdown()` an active pin adds the grey line "Runs after combat.", as the active mark control does.

**`ItemEntry.lua`** (`R.UI.ItemEntry`): the 147x41 large item button with the shared hover wash.

- A 39 px icon with the count of what the player has: "have/need" with a `need` field (from `QIC.Need` in `R.Record`), red while short; else "have/?" with the "?" in the grey Style colour, and the item tooltip adds the grey line "Amount shown once the quest is in your log or you talk to its quest giver.".
- The quest frame's name frame art, or while skinned a flat `UI.PanelFill` in the raise colour, never a bordered EUI panel.

#### Rewards (`RewardsPage.lua`, `RewardQuest.lua`, `Vendors.lua`, `VendorLine.lua`)

- **Vendors**: the Rewards page starts with a collapsible "Vendors" `ZoneHeader` and one `R.UI.VendorLine` per vendor (`UI/VendorLine.lua`, 20 px: "Name (Zone)" at `LABEL_X` and a 16 px `mapPin` icon button `Layout.ROW_GAP` after the text, tooltip like the detail pin, inactive without a map point). `R.RewardVendors(factionId)` gives the vendors without a `side` plus those of the player's side (only those without a `side` when the side can't be read), each `{ name, npcId, side, npc }` with `npc` located from QuestieDB spawns through `R.LocateNpc` (nil before Questie is ready and not cached, so the next redraw retries). Locations are cached per NPC and dropped by `R.ForgetVendorLocations()`, which `R.Render` calls on every model rebuild.
- **Groups**: items under one `ZoneHeader` per standing: its name, the count, and the done check once reached, else the lock. Each header sits `GROUP_GAP` below the previous group. A currency's reward headers have no status. For a race in `fm.raceFree`, its items come first under "Any standing for your race" with the done check, and the row tooltip adds `L.RaceLine` ("Human characters can buy this at any standing; other races need Exalted."); every other race sees them in their standing group. A faction without catalog rewards shows `UI.EmptyState` centred: "No reputation rewards in WoW Forever.", the heading only.
- **Rows**: the `UI.HOVER_ALPHA` wash and cropped icons (`UI.Textures.CropIcon`), the columns a 4 px gutter (`R.UI.Layout.ROW_GAP`). The row wash stays while the mouse is on a price token. A click retries loading only when an item failed to load. Item data loads through `R.RewardItems`, at most 8 requests at a time with a 15 s timeout. Opening a faction (`page:Update` with a different faction) queues all its reward items and item costs (`L.RewardItemIds(fm)`) through `R.RewardItems.Prefetch`, so they load in the background while the Quests view shows; items the client already has are skipped, and a finished load redraws only a shown rewards pane.
- **Prices**: each price part is red when you cannot afford its own cost component (a split gold, silver and copper amount follows its money component). A currency price shows `UI.ShowCurrencyTooltip`; a money price shows the gold unit name and, for a base price (`*`), the base hint in grey.
- **Quest rewards** (`RewardQuest.lua`): `R.RewardQuest(fm, source)` -> `{ quest, rec, done, name, profession?, giver?, point?, title? }`. For a quest neither in the faction's records nor known to Questie, the source entry's own `profession` (through `R.SourceProfession`) and `giver` stand in. `R.RewardQuestText` gives the "Quest reward: <name>" text, `R.RewardQuestAction(info)` is `"quest"` when the faction lists it, `"map"` when its giver has a map point, else nil, and `R.RewardQuestLines` the tooltip lines.
- **Quest link**: the row's quest text is `row.link`, a plain 18 px Frame over the cost (no Button, so no size rule) with a data tooltip: gold quest name, white "Completed", "Requires <Profession>" or "Not completed", grey "Click to show the quest." or "Click to mark <title> on the map.". Its left click calls `handlers.onQuest(info, action)`: the faction page switches to Quests and `R.SelectQuest(factionId, questId)` selects it, or the giver is marked (`R.ShowRewardQuestOnMap`); without an action it does nothing. `row.sourceDone` is the done check (`SMALL_ICON`, `done:rewardRow.sourceDone` in the design walk) left of the cost once the quest is completed. A quest needing a profession the player lacks adds " (<Profession>)", with the cost at `UI.IDLE_ALPHA`.

## Dependencies

- Internal: `ns.UI` and `Core/UI/` components, `ns.Waypoints`, `Core/Skin.lua`, `ns.RoutePlanner.TravelTimes` and `RP.AddSources`, `ns.QuestItemCounts`, `ns.Plain`, `ns.Reputation`, `ns.GetSettings`, `ns.CharData`, `ns.RegisterSlashCommand`, `Bindings.xml`.
- External: Questie (optional: `QuestieDB`, `ZoneDB`, `DistanceUtils`, `QuestieProfessions`), BtWQuests (optional, read in `pcall`, never loaded by KLH), the waypoint providers through `ns.Waypoints`, WoW quest, reputation, item, currency, map and calendar APIs.

## Testing

- Logic: `repfinder_standing_test`, `repfinder_requirements_test`, `repfinder_chains_test`, `repfinder_fold_test`, `repfinder_leadin_chain_test`, `repfinder_grouping_test`, `repfinder_overview_logic_test`, `repfinder_professions_test`.
- Data: `repfinder_data_test`, `repfinder_rewards_test`.
- Questie, model and state: `repfinder_test`, `repfinder_questie_test`, `repfinder_model_test`, `repfinder_state_test`, `repfinder_chainnames_test`, `repfinder_reward_items_test`, `repfinder_reward_model_test`, `repfinder_reward_events_test`, `repfinder_rewardquest_test`, `repfinder_professions_window_test` (the full stack on `repfinder_setup.lua`: profession groups, place sources, held start items, the reward quest link). `repquests_test` covers `ns.RepQuests`.
- Map and route: `repfinder_map_test`, `repfinder_mapmarks_test`, `repfinder_route_test`, `repfinder_givers_button_test`.
- Hub: `repfinder_hub_test` (on `repfinder_setup.lua`, shared with `repfinder_test`), `hub_factions_test`, `hub_progress_test`, `hub_cheap_test`.
- UI components: `repfinder_factionrow_test`, `repfinder_filterbutton_test`, `repfinder_hidetoggle_test`, `repfinder_searchbox_test`, `repfinder_overview_test`, `repfinder_row_test`, `repfinder_steprow_test`, `repfinder_zoneheader_test`, `repfinder_itementry_test`, `questitemcounts_test`, `repfinder_detail_test`, `repfinder_page_test`, `repfinder_empty_state_test`, `repfinder_rewards_ui_test`, `repfinder_layout_test`, `repfinder_track_test`.
- Window fixture: `.tools/tests/repfinder_window_fixture.lua` builds the hub window with the Reputation page; it shows a completed quest reward, a linked one and a profession group.
- Design guards over the hub window with the Reputation page (`KLHHubWindow`): `repfinder_design_walk_test`, `repfinder_tooltip_shape_test`, `repfinder_layout_constants_test`, `repfinder_literals_test`, plus `typescale_test`, `textures_test` and `ui_button_contract_test` (see [Tooling and Tests](<Tooling and Tests.md>)).
- Updaters (Python): `repfinder_catalog_test.py`, `repfinder_price_merge_test.py`, `repfinder_rewards_sources_test.py`, `repfinder_quests_script_test.py`.

The tests use stub frames (`.tools/tests/frames.lua`) and do not prove what the game draws; check the hub window in game after UI changes.

## Potential Improvements

- Quest data depends on QuestieDB Forever; each wrong value needs a sourced fix in `Data/QuestFixes.lua`.
- Travel times come from the Turn-in Route graph and share its estimates.
