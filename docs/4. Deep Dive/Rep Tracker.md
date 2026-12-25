# Deep Dive: Rep Tracker

## Overview

The Rep Tracker follows a reputation farm on WoW Forever. It is a second mode of the watcher the Farm Tracker uses, so both share one frame, one position and one switch. It shows how fast reputation rises, which turn-in items you looted and hold (bags and bank), what they are worth when handed in, and how long it takes to reach the next standing and Exalted. It plans no routes and reads no auction prices.

## Files

- **`Features/RepTracker/RepTracker.lua`**: `ns.RepTracker` (`RT`), registration, `/klh repfarm`, the model, the faction menu and the options.
- **`Features/RepTracker/RepTrackerHub.lua`**: `RT.HandInText`, `RT.HubState`, `RT.HubRunning` (see Hub entry below).
- **`Features/RepTracker/RepTrackerEvents.lua`**: the event frame, `E.Tick` (the rep mode's per-second logic, run by the watcher's ticker), the coalesced `E.Redraw` (one watcher refresh per frame) and the faction snapshot.
- **`Features/RepTracker/RepTrackerState.lua`**: pure session state (start, stop, history, pause, idle, gain attribution, hand-in window, observed values, loot, bank).
- **`Features/RepTracker/RepTrackerLogic.lua`**: pure rates, ETAs, message parsing and bank state.
- **`Features/RepTracker/RepTrackerTurnIns.lua`**: pure turn-in entries and the hand-in value simulation.
- **`Features/RepTracker/RepTrackerItems.lua`**: turn-in building, bag and bank counts, loot, hand-in counts.
- **`Features/RepTracker/RepTrackerLines.lua`**: the pure watcher view.
- **`Features/RepTracker/RepTrackerRoute.lua`**: `ns.RepTrackerRoute`, the Turn-in Route source `repitems` (see below).
- **`Features/RepTracker/Data/TurnInCounts.lua`**: what Questie lacks, with every value sourced in `docs/rep-tracker-turnins.md`.
- **`Features/RepFinder/RepQuests.lua`**: `ns.RepQuests`, the Rep Finder's Questie index offered to other features.
- **`Core/Reputation.lua`**: `ns.Reputation`, standings, thresholds, standing colours and `FactionName(id)`, shared with the Rep Finder.
- **`Core/GlobalPatterns.lua`**: `ns.GlobalPatterns`, client global strings as Lua patterns.
- **`Core/UI/Watcher.lua`**, **`Core/UI/WatcherParts.lua`**: the shared watcher and its parts.
- **Tests** (the `reptracker*_test.lua` files and the shared ones): `reptracker_test.lua`, `reptrackerstate_test.lua`, `reptrackerlogic_test.lua`, `reptrackerlines_test.lua`, `reptracker_turnins_test.lua`, `reptracker_data_test.lua`, `reptracker_route_test.lua`, `hub_cheap_test.lua`, `reputation_test.lua`, `globalpatterns_test.lua`, `repquests_test.lua`, `ui_watcher_test.lua`.

## Registration

- Key `RepTracker`, `"forever"` in `ns.FEATURE_CLIENTS`, `alwaysOn`, `optional = { "Questie" }`, an options page of its own (`pageOrder = 3`), launcher "Toggle rep tracking".
- Settings: `recentMinutes` (default 10, the rate window) and `idleMinutes` (default 5, 0 = never).
- It registers the watcher mode `rep` (label "Reputation") with `UI.Watcher`, beside the Farm Tracker's farm mode.
- `RT.Model()` builds the watcher model, `RT.Toggle` starts or stops a session, `RT.Track(factionID)` starts a session for the faction or switches the running one (the faction menu, `/klh repfarm <faction>` and Track this faction use it). `RT.FactionOf`, `RT.StartOf` and `RT.NameOf` stay in `RepTracker.lua`.

## Saved data

- Per character in `ns.CharData("repTracker")`: `session`, `history` by faction, `observed` by quest id (`{ rep }`, or `{ rep = 0, standing }` for a hand-in that gave nothing, which is the observed cap), `bank` (`{ counts, seen }`) and `routed` (see Hand-ins on the route).
- Account-wide: hand-in counts learned from the dialog, in `global.RepTracker.counts`.

## Sessions

`/klh repfarm`, Start and Stop on the Tracking page starts a session (`RT.Track(factionID)` switches a running one). `/klh repfarm <faction>` starts or switches with a faction picked by name prefix or id. `/klh rep` is the Rep Finder, so the command has its own name. The feature is Forever only (`RepTracker` is `"forever"` in `ns.FEATURE_CLIENTS`).

- A session keeps running across zone changes, `/reload` and relog. Time merges on logout, and offline time is not counted.
- It pauses itself after the idle minutes (default 5, 0 = never) without a reputation gain or a looted turn-in item. The pause button resumes it.
- A rep session and a farm session run at the same time. The switch button in the header shows the other one, and the other session keeps running.
- Stopping merges the session into the history of this character, per faction.

## Module APIs

- **`RepTrackerLogic.lua`** (`ns.RepTrackerLogic`, pure): `ParseFactionMessage` (through `ns.GlobalPatterns`), `Remaining`, `Rate`, `RecentRate`, `ItemRate`, `Eta`, `FormatEta` ("1h 22m", "45m", "> 999h"), `Plausible`, `BankState`, `BankAge`.
- **`RepTrackerTurnIns.lua`** (`ns.RepTrackerTurnIns`, pure):
  - `Build` merges Questie's repeatables with `ns.Data.RepTurnInCounts` and learned counts.
  - `Value` is the greedy hand-in simulation after bundle sizes, `minRep`, `maxRep` and observed caps; `LootValue` the same for looted items.
  - `Options` lists the allowed, counted turn-ins at a standing, best rep per item first, each with `cap` (the lower of `maxRep` and the observed cap) and `room` (rep left to it).
  - `Gives` is the rep an option can still give toward a shortfall, and whether its cap cuts it.
  - `Need` is how many of one item a turn-in still needs for that rep, less the held items left over, and whether it is capped.
  - `DropValue(turnIns, looted, s, observed)` is the rep the looted items give through the turn-ins allowed at standing `s`, part hand-ins counted by share.
  - `DropTime(turnIns, looted, seconds, s, target, observed)` is the seconds to `target` at the looted rate, each turn-in up to its cap; or nil and the standing where the looted items' turn-ins stop.
  - `ItemIDs`.
- **`RepTrackerState.lua`** (`ns.RepTrackerState`, pure session state): start, stop and history merge, pause, idle, gain attribution, the two-second hand-in window (it flags that gain's sample, `sample[3] = true`, so `RecentGain` leaves it out), `Settle` (writes `observed`), loot, bank and the manual faction.
- **`RepTrackerEvents.lua`** (`ns.RepTrackerEvents`): `E.Tick` is the rep mode's `tick` (idle pause, settling hand-ins, the turn-ins poll); it returns true when it paused the session or settled a hand-in. `E.Redraw` coalesces into one `C_Timer.After(0)` watcher refresh per frame. Without a session, `UPDATE_FACTION`, `FACTION_STANDING_CHANGED` and the faction chat message read no standing and diff nothing.
- **`RepTrackerItems.lua`** (`ns.RepTrackerItems`): builds the turn-ins of every faction of the player's side (a faction without `side` or with the player's `UnitFactionGroup`) from `RepQuests.Repeatables`, always with `quiet`, as the `ns.Async` job `KLH_RepTurnIns` (yield per faction). `BuildNow` only starts that job and returns true once it has ended; requests queued while it runs finish once each, and its end calls `ns.Hub.Refresh()`. A failed build is reported once and not retried (`I.Failed()`) until the Rep Finder index changes or a session starts. It caches the item id set, each faction's item set, the item -> faction map and the quest -> turn-in index, and drops them whenever a faction's turn-ins are built. A learned hand-in count rebuilds the turn-ins from the cached repeatables. Without a session a bag update counts nothing and redraws nothing; a session start counts the bags. Hand-ins come from `QUEST_TURNED_IN`.
- **`RepTrackerLines.lua`** (`ns.RepTrackerLines`): `View(model)` is the pure watcher view (below); `HeldValue(model)` is the held turn-in value, nil without turn-ins; `MainItem` picks the main hand-in item.

## Hub entry

`RepTracker.lua` registers the functions of `RepTrackerHub.lua` (loaded after it) through closures. Every function reads the cached session, never `RT.Model()`. `ns.Hub.Refresh()` is called only from `Notify`, the tick and the coalesced redraw while a session runs.

- **`RT.HandInText()`**: "+N to hand in" from the held counts, the turn-ins and the live standing (`T.Value`), whichever watcher mode shows; nil without a session, turn-ins or held value. The Tracking page adds it to the running Rep Tracker's description; planning the hand-ins is the Route page's "Rep hand-ins" source.
- **`helper`**: state "Tracking" or "Paused", `running`, `toggle` = `RT.Toggle`, `open` = the Reputation page on the tracked faction, `hint` "Track a faction from its page.".
- **`running`**: the faction name with `icon` `hubReputation` and `detail` "<standing> - <recent rate>/h" (the standing alone without a rate, "Paused" while paused), linking to the Reputation page on that faction; or "Rep tracking" with "Waiting for a kill", linking to `helpers`, while no faction is set.

## Which faction is tracked

The title reads "Reputation - waiting for a kill" until a faction is set. The first readable gain that is not a quest turn-in sets it. A gain whose signal is secret or unreadable never sets it. Later gains for other factions do not switch it.

A left-click on the title opens the tracked faction on the Reputation page of the hub (the page as is without a faction); a right-click opens a menu (`titleClick(button, mouseButton)`; the tooltip's `titleDetail` is a list of two grey lines): the factions gained this session first, then the factions of `ns.Data.RepFactions` for your side, then "Automatic". A hand-set faction adds " (set)" to the title and holds until you stop or pick Automatic. Every faction that changes during the session is recorded, so switching later shows full numbers. Any faction can be tracked. Turn-in values exist only for factions with turn-ins.

## Gains

Only a readable gain that is not a turn-in sets the automatic faction. Amounts come from standing diffs against a snapshot taken at session start. Three signals only say which faction moved: `FACTION_STANDING_CHANGED`, `CHAT_MSG_COMBAT_FACTION_CHANGE` (matched with the client's own strings through `ns.GlobalPatterns`) and `UPDATE_FACTION`. The first one that finds a change counts it, so a change is never counted twice. A loss records as a negative gain. A faction missing from the snapshot that first shows up through `FACTION_STANDING_CHANGED` (no amount) waits for its chat gain, which seeds it with that amount; when no chat gain comes within the two-second hand-in window, the next tick or standing event seeds it from the standing at that first sighting, so later gains count.

A hand-in has a two-second window around the quest dialog. Rep inside it goes to `turnInGain` instead of looking like a kill. The sum is recorded as the observed value of that quest when it is plausible. A hand-in that gives 0 rep records the standing as an observed cap.

## What the watcher shows

The watcher shows, top down: the title, a standing bar, then summary lines, an optional hint and the item rows.

- **Standing**: the standing name in its standing colour and `cur/max` in white, or "Exalted".
- **Elapsed**: the session clock (`HH:MM:SS`), then the all-time clock in brackets once it differs. Its width is reserved from a `00:00:00` template, so ticking digits never move anything. The tooltip shows both.
- **Gained**: the session gain, then the all-time gain in brackets once it differs. The tooltip shows both.
- **Rep/hour**: the rate over the last N minutes (default 10), hand-ins left out: a gain inside the two-second hand-in window is flagged in the session samples and not counted. Its tooltip adds the session, all-time and with-looted-items rates, and in grey "Session and all time count hand-ins too.".
- **Held items**: "+N rep", the rep the held items give when turned in now. Hidden when the faction has no turn-ins.
- **To <next standing>** (for example "To Revered:") and **To Exalted**: time to that point as "1h 22m" ("45m" under an hour, "> 999h" past the cap), or "now with turn-ins". Below each, a **with turn-ins** sub-row (grey label indented 10 px, value in green on the same right edge) gives the time counting the rep the held items give when turned in (tooltip: gold "With turn-ins", the time in white, grey "Counts the rep your held items give when turned in."); it shows only when its formatted time differs from the line above. "To Exalted" is left out when the next standing is Exalted. The tooltip names the basis: gold "To <standing>", the time in white and, in grey, "From reputation gained in the last N minutes, hand-ins left out.". When kills give no reputation (none in the last N minutes outside hand-ins, or you are past the faction's kill cap, `killCap`), the time comes from the turn-in items instead (`T.DropTime`, its tooltip naming the `T.DropValue` rate), shown as "<time> items only": the turn-ins of the items looted this session, from your standing after the held items. Part hand-ins count their share, observed values and caps apply, and the time is worked out in steps: each turn-in counts at its own rate up to its cap (its `maxRep` or an observed cap), the rest only from the turn-ins that still apply, and one that opens at a higher standing joins there. Its tooltip adds in grey "From turn-in items looted this session: N rep/hour." (the rate at your standing) and "No reputation from kills in the last N minutes." (or "Kills stop giving reputation at <standing>."). When the looted items' turn-ins stop below that standing, it reads "-" with the white tooltip line "Turn-ins stop at <standing>."; a turn-in whose items you never looted does not carry on. It reads "-" with no tooltip when there is no kill rate and no counted drop (nothing looted, an unknown hand-in count, or under a minute of session time); the kill rate never stands in past the kill cap.
- **items** sub-row, under each To line below its with turn-ins row (grey label indented the same way): how far the held items get you toward that standing, counted in one item, as "held / needed". The item is the one you hold the most of (then the most looted) among the turn-ins that are not capped below that standing; needed is how many of it the standing takes from zero (for example Minion's Scourgestone to Revered from Honored 10,046: "25 / 1,580", 79 turn-ins of 20), and held is needed less what is still missing after every held item counts (the Need column of that row). The tooltip title is "Items to <standing>" in gold, then "N more <item>" in white, each turn-in as "N x <items> (+rep each)" in white, a turn-in capped below that standing (its `maxRep`, or a standing where a turn-in gave 0 rep) in grey with ", capped at <standing>", and in grey "Held counts all items in your bags and bank, as <item>.". When every turn-in is capped, the sub-row is **rep** as "held rep / rep needed". Hidden at Exalted, when no turn-in is allowed or counted, and once the held items reach that standing.
- **Also**: other factions that gained this session, largest first, cut to two with "and N more". The tooltip lists all.
- **Hint**: "Bank not seen: open your bank once" or "Bank count from <age>" while the bank count is unknown or from an earlier login.
- **Item rows**, under a small grey header "Looted Held Need Rep": the name, looted this session, held now (bags and bank, a `*` while the bank count is unknown or stale), Need (how many of that item alone are still needed to reach the next standing after all held items count, any partial turn-in left over subtracted; "-" when no allowed turn-in counts it or the held items already reach the next standing; when only a capped turn-in counts the item, the count up to its cap, with the grey tooltip line "Need counts up to the cap at <standing>.") and Rep (the rep the row's held items give now). The Rep cell reads "-" when the row is short of a turn-in (the tooltip says "N more for a turn-in."), "?" when the turn-in count is unknown, or "capped" or "locked". The tooltip is the game's item tooltip plus the counts, the all-time looted count among them.

The watcher grows during a session but never shrinks: its width is kept per mode and resets when a session starts, the shown mode switches or the session stops. Values, the bar, the divider, the column header and the item cells all end one pad (6 px) from the right edge.

The bar shows the standing in its colour with the part the held items add drawn lighter.

## Turn-ins and values

Turn-ins come from the Rep Finder's Questie index (`ns.RepQuests.Repeatables`, with the Rep Finder's `QuestFixes` applied), so the tracker waits for that index. It asks quietly: no notice, polling every 30 seconds and retrying after 5, 10 and 15 seconds. Item counts per hand-in come from `QUEST_PROGRESS` once you open the dialog, then from `Data/TurnInCounts.lua`. The shared `ns.QuestItemCounts` (`Core/QuestItemCounts.lua`) reads every quest's dialog and keeps the counts account-wide in `global.RepTracker.counts` (`QIC.Learn`, `QIC.Store`); the Rep Tracker listens through `QIC.OnProgress` and rebuilds its turn-ins only for its own quests, and `RepTrackerTurnIns` picks learned before the table through `QIC.Pick`. These counts are now learned from any quest's progress dialog, not only the tracker's turn-ins, and shared with the Rep Finder, which shows them under Required items. A quest with no count from either shows "?" in the Rep column and adds no value. The chat shows a note when the dialog and the table disagree.

The value is a greedy simulation: best rep per item first, each set raises the standing and may cross a `minRep`, `maxRep` or observed cap. Turn-ins with no known cap count up to Exalted. `Data/TurnInCounts.lua` holds `ns.Data.RepTurnInCounts` (an entry's `extra = { [itemID] = count }` adds hand-in items Questie's objectives lack: they join the turn-in set, the held and needed math, the bag and bank counts and the route hand-ins; 8385 and 8388 hand in 3 Darkspear Islands Mark of Honor 274895 with their three battleground marks), `RepKillCaps` and `RepTurnInSkip` (skipped: the Cenarion Circle Silithus field quests and the Argent Dawn cauldrons 5218-5227). The data table, its sources and the kill caps are in `docs/rep-tracker-turnins.md`.

The Diplomat legacy talent counts: `ns.RepQuests.Repeatables` and the table's `rep` are base values, and `T.Build` raises them once through `ns.Reputation.WithBonus`. A measured hand-in (`observed`) already holds the bonus, so it is saved with the `bonus` percent of that moment and `T.RepOf` rescales it when the talent changed since; one saved without that field (before it existed, or while the talents could not be read) is used as it is. A talent change rebuilds the turn-ins (`I.OnBonus`).

## Items and bank

Bag counts update on `BAG_UPDATE_DELAYED`. The bank count is read while the bank is open and kept until the next visit. Loot counts from `LOOT_READY` once per fresh source and never from bag items. On a fresh login the bank count is "stale" until the bank opens again.

## Hand-ins on the route

`RepTrackerRoute.lua` registers the Turn-in Route source `repitems` (title "Rep hand-ins", order 40, verb "Hand in", icon `questActive`, `refresh`, `questLog = false`; `Register()` is called by `enable`, `Reset()` clears its cache). It works with or without a session and never starts the Rep Finder index (`hub_cheap_test.lua` checks this).

- `collect` (a click) builds the turn-ins with `RepTrackerItems.BuildNow()` when the index exists, then makes one stop per turn-in the bags can cover, at the hand-in NPC. Without the index it returns `nil, reason` and the planner keeps any stops it has. `RepQuests.HandIn(questId)` gives the NPC (the Questie finisher through `R.Finisher`, else the giver; point and hint through `R.MapPoint` and `R.HintFor`); each NPC is resolved once into an in-memory cache when the turn-ins are built, and an NPC with no map location is returned as unknown.
- Held counts are bag counts only (`GetItemCount(item, false)`, never the bank). One set of items covers one turn-in, allocated in `T.Options` order, so shared items are counted once.
- `count` reads only that cache and counts stops (hand-in places, merged like `collect`), not quests: nil until prepared (when the index exists it schedules one prepare, never while the turn-ins or places job runs or after either failed; the `ns.Async` job `KLH_RepHandInPlaces` yields per turn-in and calls `ns.Hub.Refresh()` when it ends; a failed places job is not retried until the index changes; `RR.Reset` cancels it). `done(questId)` is pure: false without a `routed` entry; true when a needed item is no longer covered in the bags, or when `T.Allowed` is false at the current standing once the turn-ins are built. Because of `questLog = false`, a hand-in is not removed on `QUEST_TURNED_IN` while more can be handed in.
- Each routed quest is recorded in `ns.CharData("repTracker").routed[questId] = { items = { { itemID, need } }, faction }`; `collect` prunes entries whose quest is neither offered nor on a leg.

## Options

Its settings page has the rate window (5-60 minutes), the idle minutes (0-60), "Reset this faction's history" and "Reset all rep history". Both resets confirm and clear this character only.

## Verified in game

Not yet verified in game.
