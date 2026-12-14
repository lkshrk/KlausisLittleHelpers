# Deep Dive: Rep Finder

## Overview

The Rep Finder (feature key `RepFinder`, title "Rep Finder", Forever only, `alwaysOn`) lists the reputation quests the player can still do for 32 factions: WoW Forever, Classic, battleground and Merchant's Favor (writ) factions, each shown only to the side that can earn it. It shows what each quest needs, folds quest chains into one entry, marks quest givers and drop NPCs on the map, and lists each faction's rewards by standing.

It needs no other addon to load. `Questie` gives the quest lists, `TomTom` the waypoints and `BtWQuests` the chain names; all three are `optional`. Without Questie the page still opens and shows the factions, standings and rewards, with a notice instead of quests.

Open it with `/klh rep`, the key binding "Toggle Rep Finder" (Key Bindings, section Klausi's Little Helpers) or the Reputation page of the hub window (`/klh`, then the rail). It opens the Reputation page of the hub window (`KLHHubWindow`, see [Core](<Core.md>)); it has no window of its own and no options page.

The files are in `Features/RepFinder/`:

- `Data/`: faction identity, quest fixes, reward catalog and giver hints.
- `Logic/`: pure standing, requirement, chain and grouping rules, `ns.RepFinderLogic` (`L`).
- `Questie.lua`, `Givers.lua`, `ChainNames.lua`, `RewardItems.lua`: readers of Questie, BtWQuests and the item cache.
- `Model.lua`, `State.lua`, `Map.lua`, `MapMarks.lua`, `Events.lua`, `RepFinder.lua`: the model, view state, map actions, refresh and registration, all on `ns.RepFinder` (`R`).
- `UI/`: the Reputation page (`Page.lua`) and its components, `R.UI`.

## Responsibilities

- Index Questie's quests by reputation reward and build one record per quest that is not done and not gone.
- Correct Questie where it is wrong for WoW Forever (`Data/QuestFixes.lua`), and skip quest ids that are not live.
- Work out each quest's requirements (level, standing, earlier quests, start item) and whether it can be picked up now.
- Fold quest chains into one entry and name them from BtWQuests when it is loaded.
- Time each giver from the player with the Turn-in Route's travel graph and sort by travel time.
- Show an overview of all factions, a faction page with its quests and quest details, and a rewards page.
- Mark one quest's NPC, or every NPC of the quests to pick up, on the map.

## Architecture

```mermaid
graph TB
    RF["RepFinder.lua: registration, Toggle, Render, Redraw"]
    EV["Events.lua: throttled refresh"]
    MO["Model.lua: BuildModel, travel times"]
    QU["Questie.lua: index, records, states"]
    GI["Givers.lua: givers, finishers, drop sources, hints"]
    CN["ChainNames.lua: BtWQuests chain names"]
    RI["RewardItems.lua: item data loads"]
    LO["Logic: Standing, Requirements, Chains, Grouping, PostRace"]
    ST["State.lua: view and settings"]
    MP["Map.lua and MapMarks.lua"]
    UI["UI: page, overview, faction page"]
    DA["Data: Factions, QuestFixes, Rewards, Hints"]
    QS["Questie: QuestieDB, ZoneDB, DistanceUtils"]
    RP["RoutePlanner.TravelTimes"]
    TT["TomTom"]

    RF --> MO
    RF --> UI
    EV --> RF
    MO --> QU
    MO --> LO
    MO --> CN
    MO --> RI
    MO --> RP
    QU --> GI
    QU --> QS
    QU --> DA
    LO --> DA
    UI --> ST
    UI --> MP
    MP --> TT
```

## Key Files

- **`RepFinder.lua`**: `ns.RegisterFeature`, `R.Toggle` (`ns.Hub.Toggle("reputation")`, opens in combat too), `R.ShowPage(target)` (the section's `show`), `R.Render` (rebuilds the model, on data events, open and reset, then asks `ns.Hub.Refresh()`) and `R.Redraw` (redraws the cached model, on view actions). A model error shows "Rep Finder: couldn't read Questie (...)." and goes to the error handler.
- **`Events.lua`**: `R.WatchEvents`. Quest, faction, bag, zone, level, money, currency and item events queue one refresh after 0.5 s while the page is shown, deferred in combat through `UI.Defer`. `SKILL_LINES_CHANGED` queues it 2.5 s later, because Questie reads the new professions two seconds after that event. Quest, faction and zone events also reset the travel times (`R.Retime`). Item events refresh only when the item belongs to a shown quest or reward.
- **`RepQuests.lua`**: `ns.RepQuests.Ensure(onDone, quiet)` and `Repeatables(factionID)`, the index offered to the Rep Tracker (`quiet` suppresses the notice). Standing thresholds and colours are in `Core/Reputation.lua`. See [Rep Tracker](<Rep Tracker.md>).
- **`Questie.lua`**: `R.Connect` (also keeps `R.modules = { QuestieDB, QuestieProfessions }`), `R.MissingApi`, `R.StartIndex`/`R.BuildIndex`, `R.Static`, `R.State`, `R.Record`, `R.FactionQuests`, `R.ChainContext`, `R.StepRep`, `R.Prereqs`, `R.ApplyFix`.
- **`Professions.lua`**: `R.AfterRace(id)` (the `L.PostRace` checks, with Questie's profession module as the environment) and `R.QuestProfession(id)` (the profession a blocked quest needs, see below).
- **`Givers.lua`**: `R.GiverOf`, `R.FinisherOf`, `R.ItemDrop`, `R.PickDrop`, `R.DropOf`, `R.HintFor`.
- **`ChainNames.lua`**: `R.NameChains`, `R.ChainName`, `R.WatchChainNames`.
- **`RewardItems.lua`**: `R.RewardItems` (`Get`, `Failed`, `Retry`, `SetChanged`).
- **`Model.lua`**: `R.BuildModel`, `R.Retime`, `R.UpdateTravel`, `R.TravelTime`, `R.Today`.
- **`State.lua`**: the view (`R.view`) and the settings accessors.
- **`Map.lua`**, **`MapMarks.lua`**: map actions. **`RewardQuest.lua`**: the quest behind a quest reward (`R.RewardQuest`, `R.RewardQuestText`, `R.RewardQuestAction`, `R.RewardQuestLines`, `R.ShowRewardQuestOnMap`). **`RouteGivers.lua`**: the `repgivers` Turn-in Route source.
- **`Logic/Standing.lua`**, **`Requirements.lua`**, **`Chains.lua`**, **`Grouping.lua`**, **`PostRace.lua`**: `ns.RepFinderLogic`, no game calls.

## Data

`Data/RewardVendors.lua` (the reward vendors per faction) is generated by `scripts/rep-rewards.py` from the ForeverDB cache. All the other data files are hand-maintained Lua tables; every value names its source in [rep-finder-gates.md](../rep-finder-gates.md) or [rep-finder-rewards.md](../rep-finder-rewards.md).

- **`Data/Factions.lua`**: `ns.Data.RepFactions`, the 32 factions in display order. Each has `id`, `name`, `group` (its kind: `forever`, `classic`, `cities`, `writs` or `battlegrounds`; `currencies` is for `Data/Currencies.lua`), an optional `side`, `icon` (a faction's only identity in the UI), `home` zone and `start` (standing before discovery). Optional fields: `notLive` (quest id ranges that are not in WoW Forever), `note` (shown in the faction page header), `noQuests = true` (a faction with no reputation quests in Forever) and `upcoming = { text, date = { year, month, day } }` for announced content, shown through that day.
- **`Data/Currencies.lua`**: `ns.Data.RepCurrencies`, hand-written entries for currencies sold for at a vendor (Tarnished Undermine Real): an id that cannot be a faction id (minus the currency id), `currency`, `group = "currencies"`, `noQuests`, `name`, `icon`, `home`, `note`, `vendors` (`{ npc, name, mapID, x, y, zone }`; the point stands in while QuestieDB has none) and `rewards` (ordered `{ name, items = { { itemID, amount } } }`). `R.CurrencyModel` (`Currencies.lua`) turns each into a model entry flagged by `fm.currency` (`held`, `max` (nil unless the client gives one above 0), `groups`, `costs`), read through `ns.Plain`; it never calls `C_Reputation` or Questie. Its row shows the held amount instead of the standing bar, its page opens on Rewards without the Quests and Rewards buttons, Track this faction and Add givers to route. It is in the overview's Currencies group, shown by All, by Discovered when the client says discovered or the amount is above 0, never by To pick up now, never hidden by Hide completed.
- **`Data/QuestFixes.lua`**: `ns.Data.RepQuestFixes`, per-quest corrections over QuestieDB Forever, written with small helpers: `minRep`, `repeatable`, `side` (a quest Questie masks to the wrong race), `notRaces` (races that can never take it), `maxRep` (dropped at or above a standing unless it is in the log), `startItem` (with an optional drop source: an NPC `{ npc, name }`, or `{ place = { name, zone, mapID, x, y, entrance, instanceID } }` for an item that drops from many creatures of one instance), `starter` (a giver NPC for a Questie quest without one), plus `rep` rewards and whole `quest` entries for quests Questie lacks. `notRaces` and `maxRep` are checked in `L.FixGate` before Questie's verdict.
- **`Data/Rewards.lua`**: `ns.Data.RepRewards` (item ids by faction and standing id 5 to 8), `ns.Data.RepRewardCosts` (money, item or currency costs per item; a money cost with `base = true` is a client base price, marked `*` on the Rewards page) and `ns.Data.RepRewardSources` (a reward without a vendor: `{ kind = "quest", quest, name }` or `{ kind = "drop" }`; a quest entry may carry `profession = { id, name }` and `giver = { npc, name, mapID, x, y, zone }` for a quest QuestieDB lacks). Updated by `scripts/rep-rewards.py` (see [Data and Generators](<Data and Generators.md>)).
- **`Data/Hints.lua`**: `ns.Data.RepHints`, keyed by giver NPC id: a short `text` and an optional `entrance = { mapID, x, y, name, instanceID }` that the map uses when the client lacks the giver's map. A giver QuestieDB lists without spawns (an NPC inside a raid) is placed at its hint's entrance and carries `via`, the entrance name.

## Implementation Notes

### Index and records (`Questie.lua`)

`enable` calls `R.Connect(QuestieLoader)`, which imports `QuestieDB`, `ZoneDB` and `DistanceUtils`. The first open starts `R.StartIndex`: it checks the Questie API (`R.MissingApi`), then walks every quest in `QuestieDB.QuestPointers` (plus fix-only quests) in steps of 500 per frame and keeps those that reward one of the factions. Until the index is ready the window shows "Loading quests from Questie...". A missing loader or API, or an empty index, becomes a notice in the window and in chat.

`R.State(id)` maps Questie's `IsDoableVerbose` state to `open`, `log`, `progress`, `blocked`, `dropped` or `excluded`, after the fix gates. A quest Questie rejects for its race but a `side` fix opens runs the remaining Questie checks through `L.PostRace` (class, exclusiveTo, disabledByQuest, availableUntilCompleted, skill, spell, max level). `L.Profession(q, env)` is the pure profession check both use: it returns what the quest needs (`{ id, missing }`, `{ id, skill }`, `{ id, rank }` or `{ spec, missing }`) from `requiredSkill`, `requiredRanks` and `requiredSpecialization`.

`R.QuestProfession(id)` runs it for a blocked quest through Questie's `QuestieProfessions` module (`HasProfessionAndSkillLevel`, `HasProfessionAndRankLevel`, `HasSpecialization`, and the name functions), because `IsDoableVerbose` reports only the first failing check and tests level and reputation before professions. Only when the module's functions are missing does it fall back to Questie's `DoableStates.PROFESSION_*` verdict. The result is `rec.profession = { name, rankName?, skill?, rank?, missing? }`.

`R.Record` builds a quest record: name, rep for the faction and losses to other factions, repeatable flag, prerequisites, giver, level, objective text, next quest in the chain, required items, and for an item-start quest the start item and where it drops (`dropFrom`: the fix's NPC, else QuestieDB's item `npcDrops`, else `objectDrops`, picked by `R.PickDrop`: most spawns, then lowest id; a fix's `place` gives `dropFrom = { place = true, name, zone, via, instanceID, mapID, x, y }`, the entrance point, titled with the item's name). The start item also carries its icon and how many the player holds (`have`). A quest in the log gets its finisher and whether it is complete.

Each required item carries `have` (`C_Item.GetItemCount`) and `need` from `ns.QuestItemCounts.Need` (`Core/QuestItemCounts.lua`), since QuestieDB's item objectives carry no count. It takes, in order: the quest log objective's `numRequired` (`QIC.Objectives`, read once per quest and only while `C_QuestLog.GetLogIndexForQuestID` finds it in the log, then `C_QuestLog.GetQuestObjectives`, matched by the item name in the objective text, or the only item objective when the quest asks for one item), the count learned from a hand-in dialog, then `ns.Data.RepTurnInCounts`; otherwise `need` stays unset. `QUEST_PROGRESS` learns the required counts of every quest's dialog (`QIC.OnProgress`, account-wide in `global.RepTracker.counts`), whether or not the Rep Tracker runs, and a learned count refreshes the shown window; accepting a quest refreshes it through the quest log events.

### Model (`Model.lua`)

`R.BuildModel` builds one faction model (`fm`) per faction of the player's side:

- Each record is decorated with its requirements (`L.Requirements`), `inProgress`, `canStart`, the first unmet reason, `awaitsItem` (not in progress, and the start item is the only unmet requirement), its chain and chain rep, and its hint.
- Chain steps that give the faction no reputation get records in `fm.extra`; they are not counted. `R.Rec(fm, id)` looks in `fm.recs`, then `fm.extra`.
- `L.FoldChains` folds each chain into one entry (`rec.entry`: head key, chain, branch steps, members, own gates). `fm.entries` and `fm.memberOf` hold the result.
- `R.UpdateTravel` times every giver and located drop NPC with `ns.RoutePlanner.TravelTimes`, using the Turn-in Route's hearth and teleport settings. Times are cached until `R.Retime`.
- `L.Group` sorts entries into zones (by travel time), repeatables and later quests, and counts `available` (one-time quests to pick up now) and `repeatableNow`.
- Profession quests: a quest whose profession the player has but at too low a skill or rank is an ordinary locked quest with the requirement "Requires <Profession> <skill>" (`L.ProfessionText`). A quest whose profession or specialisation the player lacks (`rec.profession.missing`) is not counted in `total`, `done` or `open`, does not keep the faction from `allDone`, and is never available, a mark target or a route stop. `L.InheritProfessions(recs)` passes the missing profession on to the later quests of its chain (not to quests in the log) and returns how many it found; `L.Group` lists them in `groups.professions = { { name, quests } }`, sorted by profession name ("Other professions" without one).
- Each `fm` also gets its standing, rewards, next reward group, `repNow`, `discovered`, `upcoming`, `allDone` and `exalted`. `L.OrderFactions` puts factions with open quests first.

Without quest data a fallback model keeps the factions, standings and rewards with the notice in `questsUnavailable`.

### Map and marking (`Map.lua`, `MapMarks.lua`)

- `R.MapNpc(rec)`: the finisher while in progress, else the giver, else a located drop source while the quest awaits its item (`rec.awaitsItem`). A place source is titled "<item> via <entrance>". `R.MapPoint(npc, hint)` returns the NPC's point when the client knows its map (titled "<NPC> via <Entrance>" for a giver placed at its entrance), else the hint's entrance with the title "<NPC> via <Entrance>".
- `R.ShowOnMap(rec)` places its point through `ns.Waypoints.Show` under the defer key `KLH_RepFinderMap`: a TomTom waypoint (the arrow only when no route uses it), or without TomTom the game's own user waypoint, then the world map. `R.ShowPrereqOnMap(req)` does the same for an earlier quest outside the faction that can be picked up now.
- `R.MarkTargets(fm)` lists one point per located giver of a quest to pick up and per located drop NPC of a quest awaiting its item (no repeatables), and counts targets without a map point. `R.MarkAll` goes through `ns.Waypoints.AddAll` (defer key `KLH_RepFinderMarks_<faction id>`) and adds a TomTom waypoint for each one that is not already a waypoint. It never removes waypoints. The redraw registers with `ns.Waypoints.OnChanged`: TomTom's `WaypointAdded` and `WaypointRemoved` callbacks redraw the shown window once per frame, so the mark count follows waypoints changed anywhere.

### Route givers (`RouteGivers.lua`)

- `R.GiverStops(fm)` (in `MapMarks.lua`) returns the located giver stops of the quests to pick up and the number of unlocated givers; `R.MarkTargets` is built on it, so Mark all and the route use the same givers. A quest id seen twice (a chain representative) is listed once.
- `RouteGivers.lua` registers the source `repgivers` (title "Rep givers", order 30, verb "Pick up", icon `questAvailable`, `refresh`, `questLog = false`) through `R.RegisterRoutes()` (called by `enable`). The factions the player chose are kept per character in `ns.CharData("repFinder")` (`routedGivers` maps a routed quest to its faction). `R.AddFactionToRoute(id)` chooses the faction and adds it with `RP.AddSources`; `R.RemoveFactionFromRoute(id)` unchooses it and removes its quests that no other chosen faction offers; both need a ready planner to add.
- `count` is the number of giver stops and is nil unless the cached model is real (loaded, current, no notice). `collect` builds a fresh model when the index exists, else returns `nil, reason`, so the planner keeps the faction's stops and shows the reason. A faction is unchosen only from a real model, and only when it has no stop and no unlocated giver left. `done(questId)` is true when the quest is completed or in the log. Neither `count` nor `done` starts the index or builds a model (`R.GiverPlan` is memoised per model and skipped while Questie is not ready).
- **Choosing factions**: the faction page has no route button. The Rep givers add tool on the Route page (`Features/TurnInRoute/RouteSourcesPanel.lua`) opens a menu to add or remove a faction, which calls `R.AddFactionToRoute` or `R.RemoveFactionFromRoute`. Tests: `repfinder_route_test`, `repfinder_givers_button_test` (the page has no button and the source still works; `repfinder_givers_load.lua` loads the source for other tests).

### State and settings (`State.lua`)

- `R.view` holds the open faction, the selected quest per faction, the expanded chain (at most one), the search text and the step trail. The open faction is kept five minutes after the hub closes or another section is selected. The search clears on each open.
- Profile settings (`ns.GetSettings("RepFinder")`): `lastFaction`, `hideFinished` (Hide completed: hides Exalted factions and factions whose quests are all done) and `collapsed` (quest list headers by key: `repeatable`, `later`, `zone:<name>`, `profession:<name>`; repeatable, later and every profession group start collapsed). `R.SelectQuest(factionId, questId)` selects a quest from outside the list (the Rewards page's quest link).
- Per character (`ns.CharData("repFinder")`, not touched by profile switches): `favourites` (faction ids in star order), `filter` (`all`, `discovered` or `quests`) and `kindCollapsed` (overview groups).
- `R.SelectRow`, `R.ToggleChain` and `R.SelectStep` change the selection; opening a chain selects its first step not done. `R.Reconcile` keeps the view valid after each model build. `R.StepFaction` moves to the previous or next faction in the overview order.

### Page (`UI/`)

`R.UI.CreatePage(host, width, height)` (`UI/Page.lua`) builds the Reputation page: an unnamed 800x470 frame that fills the hub's page host, in the Dungeon Journal's style. The hub window, title bar, Escape and settings gear are the hub's (see [Core](<Core.md>)); Escape closes the hub from any page, and the Factions button goes back. With EllesmereUI loaded its controls are skinned through `Core/Skin.lua`; otherwise Blizzard atlases are used, each with a plain fallback.

- **Hub section**: `R.HubSection` registers `reputation` (group `track`, order 10, title "Reputation") with `build` = `R.UI.CreatePage`, `show` = `R.ShowPage(target)` and `count` = `R.HubCount`. `R.HubCount()` reads only the cached model: `model.available` (one-time quests to pick up now, repeatables not counted) as a bare number string, nil when 0, before the first open, or while the cached model is outdated.
- **`R.ShowPage(target)`**: the hub may call `show` again while the page is current (selecting Reputation again, a deep link), so it keeps the view. `R.SelectionOpened()` (clears the search and the step trail) runs only on the first show or after a real close or section switch (an ancestor hide leaves the view open); `target.faction` opens that faction. A page that was hidden since its last render, or shows a notice or loading model rebuilds through `R.Render` (selecting Reputation on a notice retries the build); otherwise it only redraws the cached model.
- **Hub entries**: `hub.today` is one "Reputation quests" line: the total to pick up, with "Most: A (n), B (m)" as its detail (from the cached model only, so empty until the Reputation page has rendered once in the session), then one line per start item in the bags whose quest can start (the item's name and icon, "Starts <quest> (<faction>)", opening that faction); `hub.progress` is the "To pick up" cell (`R.HubCell`); `hub.helper.state` reads "N to pick up", or "Open Reputation to count quests" before the session's first model. The Factions panel of Today is filled by `R.UI.FillHubFactions` (`UI/HubFactions.lua`, from `R.HubFactions(limit)`): starred factions, the ones with the most quests to pick up and, as many as fit, the ones closest to their next standing. A data event while the page is hidden marks the model outdated (`R.outdated`); every hub reader (`R.CurrentModel`) then queues a rebuild and keeps reading the last model, so the numbers may be a few seconds old but never blank. Only before the first build of the session does the Factions panel read "Open Reputation to list factions here." ("Loading factions..." while the Questie index is still building; the fallback model then carries `indexing = true`, and the cell's detail and the helper state read "Loading quests") and the cell "-". When the index finishes while the hub shows another page, the callback queues the same background rebuild, so Today lists the factions without another open. When the hub shows another page and the Questie index already exists, a separate queue rebuilds the model once and asks `ns.Hub.Refresh()`, at most once per 5 seconds (the shown page keeps its half second). The rebuild is deferred in combat, so after reopening the hub in combat with an outdated model the Rep Finder numbers on Today, the rail and Helpers keep their last values until combat ends; nothing runs while the hub is hidden, and the index is never started from a hub function.
- **Page actions** (`UI/PageActions.lua`): `R.UI.PageActions(buttons)` refreshes the faction page's nav actions through `:Refresh(fm)` (`R.RefreshActions`); only the Plan writs link is left. Tracking a faction starts from the Tracking page or the Rep Tracker watcher menu (`RT.Track(factionID)`). Test: `repfinder_track_test.lua` (the page has no track button).
- **Reset**: the view resets only after a real hub close or a switch to another section. An ancestor hide (the UI hidden) or another section's failed build keeps it; the page's `OnHide` tells them apart (it checks again one frame later). It also closes an open Show menu.

- **Overview** (`Overview.lua`, `FactionRow.lua`, `SearchBox.lua`, `FilterButton.lua`): a header with the summary, a search box, the "Show: <filter>" button (All, Discovered, To pick up now; `FilterButton.lua` wraps the shared `UI.FilterButton` in `Core/UI/`) and the Hide completed eye (`UI.HideToggle` in `Core/UI/`). Below it the Favourites shelf (always shown) and one collapsible group per kind, laid out by `L.OverviewLayout` in two columns. A faction row shows its icon, name, standing bar, a status icon with a count, and the rep to earn now; the star adds it to Favourites. Search and the shelf ignore the filter and Hide completed.
- **Faction page** (`FactionPage.lua`, `TopFrame.lua`, `Crest.lua`): the nav row (arrows, Factions, Quests, Rewards), a header with the crest, name, home, standing bar, note and upcoming text, then the Quests or Rewards view. A faction that lists nothing shows `UI.EmptyState` from `Core/UI/`.
- **Quest list** (`QuestList.lua`, `QuestRow.lua`, `StepRow.lua`): the done count, the Mark all control (`UI.MarkButton`) with its target count, and the quests by zone (`UI.ZoneHeader` headers), then repeatables, later quests, completed quests and one collapsed group per profession the player lacks. A chain row expands into its step rows. A faction whose only quests need a missing profession reads "Nothing to pick up now.", and its overview row's tooltip says "The quests left need a profession you do not have."
- **Detail** (`DetailPage.lua`, `DetailBody.lua`, `DetailMapButton.lua`, `ItemEntry.lua`): state icon, title, rep, level and zone, the map pin, then Objectives, Start/End, Required items, Notes, Requirements and Reputation. A required item shows "have/need" (red while short), or "have/?" with a grey "?" while the amount needed is unknown; its item tooltip then adds the grey line "Amount shown once the quest is in your log or you talk to its quest giver." A prerequisite line outside the faction says its state and can mark its giver. An item-start quest whose item is in the bags reads "Use <item> from your bags." as its Start and counts as to pick up now; a place source reads "Drops in <place>" in Notes.
- **Rewards** (`RewardsPage.lua`): items grouped by standing with their costs; prices you cannot afford are red. A reward from a quest reads "Quest reward: <name>", with the done check once the quest is completed and " (<Profession>)" at `UI.IDLE_ALPHA` when it needs a profession the player lacks. That text is its own hit region (`row.link`): its tooltip names the quest, its state and what a click does, and a click shows the quest in the Quests view when it belongs to this faction, else marks its giver on the map; without either it does nothing. For a quest QuestieDB lacks, the source entry's own `profession` (checked through `R.SourceProfession`, unknown without Questie's profession module) and `giver` stand in. Item data loads through `R.RewardItems`, at most 8 requests at a time with a 15 s timeout.

Shared geometry and text roles are in `UI/Style.lua` (`R.UI.Layout`, which copies `PAD`, `GROUP_GAP`, `ROW_GAP`, `BOTTOM`, `LABEL_X`, `HEADER_H`, `STATUS_ICON` and `SMALL_ICON` from `UI.Layout`; `R.UI.Style`). `ZoneHeader`, `HideToggle`, `EmptyState` and `MarkButton` moved to `Core/UI/` when the Library Books window needed them. The window uses the core components of `Core/UI/` (see [UI](<UI.md>)).

## Dependencies

- Internal: `ns.UI` and `Core/UI/` components, `ns.Waypoints`, `Core/Skin.lua`, `ns.RoutePlanner.TravelTimes`, `ns.GetSettings`, `ns.CharData`, `ns.RegisterSlashCommand`, `Bindings.xml`.
- External: Questie (`QuestieDB`, `ZoneDB`, `DistanceUtils`), TomTom (optional), BtWQuests (optional, read in `pcall`, never loaded by KLH), WoW quest, reputation, item, currency, map and calendar APIs.

## Testing

- Logic: `repfinder_standing_test`, `repfinder_requirements_test`, `repfinder_chains_test`, `repfinder_fold_test`, `repfinder_leadin_chain_test`, `repfinder_grouping_test`, `repfinder_overview_logic_test`, `repfinder_professions_test`.
- Data: `repfinder_data_test`, `repfinder_rewards_test`.
- Questie, model and state: `repfinder_test`, `repfinder_questie_test`, `repfinder_model_test`, `repfinder_state_test`, `repfinder_chainnames_test`, `repfinder_reward_items_test`, `repfinder_reward_model_test`, `repfinder_reward_events_test`, `repfinder_rewardquest_test`, `repfinder_professions_window_test` (the full stack: profession groups, place sources, held start items, the reward link).
- Map and route: `repfinder_map_test`, `repfinder_mapmarks_test`, `repfinder_route_test`.
- UI components: `repfinder_factionrow_test`, `repfinder_filterbutton_test`, `repfinder_hidetoggle_test`, `repfinder_searchbox_test`, `repfinder_overview_test`, `repfinder_row_test`, `repfinder_steprow_test`, `repfinder_zoneheader_test`, `repfinder_itementry_test`, `questitemcounts_test`, `repfinder_detail_test`, `repfinder_page_test`, `repfinder_empty_state_test`, `repfinder_rewards_ui_test`, `repfinder_layout_test`.
- Design guards over the hub window with the Reputation page (`KLHHubWindow`): `repfinder_design_walk_test`, `repfinder_tooltip_shape_test`, `repfinder_layout_constants_test`, `repfinder_literals_test`, plus `typescale_test`, `textures_test` and `ui_button_contract_test` (see [Tooling and Tests](<Tooling and Tests.md>)).
- Updaters (Python): `repfinder_catalog_test.py`, `repfinder_price_merge_test.py`, `repfinder_rewards_sources_test.py`, `repfinder_quests_script_test.py`.

The tests use stub frames (`.tools/tests/frames.lua`) and do not prove what the game draws; check the hub window in game after UI changes.

## Potential Improvements

- Quest data depends on QuestieDB Forever; each wrong value needs a sourced fix in `Data/QuestFixes.lua`.
- Travel times come from the Turn-in Route graph and share its estimates.
