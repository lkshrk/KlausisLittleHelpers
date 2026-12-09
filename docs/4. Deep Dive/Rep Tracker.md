# Deep Dive: Rep Tracker

## Overview

The Rep Tracker follows a reputation farm on WoW Forever. It is a second mode of the watcher the Farm Tracker uses, so both share one frame, one position and one switch. It shows how fast reputation rises, which turn-in items you looted and hold (bags and bank), what they are worth when handed in, and how long it takes to reach the next standing and Exalted. It plans no routes and reads no auction prices.

## Files

- **`Features/RepTracker/RepTracker.lua`**: `ns.RepTracker`, registration, `/klh repfarm`, the model, the faction menu and the options.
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
- **Tests**: `reptracker_test.lua`, `reptrackerstate_test.lua`, `reptrackerlogic_test.lua`, `reptrackerlines_test.lua`, `reptracker_turnins_test.lua`, `reptracker_data_test.lua`, `reptracker_route_test.lua`, `reputation_test.lua`, `globalpatterns_test.lua`, `repquests_test.lua`, `ui_watcher_test.lua`.

## Sessions

`/klh repfarm`, Start and Stop on the Helpers page or "Track this faction" on a Rep Finder faction page starts a session (`RT.Track(factionID)` switches a running one; the button keeps its label; `R.TrackState` is `switch` when the session tracks another faction or none yet, and its tooltip then reads "The running session switches to <faction>."; it is hidden while Rep Tracker is off or failed). `/klh repfarm <faction>` starts or switches with a faction picked by name prefix or id. `/klh rep` is the Rep Finder, so the command has its own name. The feature is Forever only (`RepTracker` is `"forever"` in `ns.FEATURE_CLIENTS`).

- A session keeps running across zone changes, `/reload` and relog. Time merges on logout, and offline time is not counted.
- It pauses itself after the idle minutes (default 5, 0 = never) without a reputation gain or a looted turn-in item. The pause button resumes it.
- A rep session and a farm session run at the same time. The switch button in the header shows the other one, and the other session keeps running.
- Stopping merges the session into the history of this character, per faction.

## Which faction is tracked

The title reads "Reputation - waiting for a kill" until a faction is set. The first readable gain that is not a quest turn-in sets it. A gain whose signal is secret or unreadable never sets it. Later gains for other factions do not switch it.

A left-click on the title opens the tracked faction on the Reputation page of the hub (the page as is without a faction); a right-click opens a menu (`titleClick(button, mouseButton)`; the tooltip's `titleDetail` is a list of two grey lines): the factions gained this session first, then the factions of `ns.Data.RepFactions` for your side, then "Automatic". A hand-set faction adds " (set)" to the title and holds until you stop or pick Automatic. Every faction that changes during the session is recorded, so switching later shows full numbers. Any faction can be tracked. Turn-in values exist only for factions with turn-ins.

## Gains

Amounts come from standing diffs against a snapshot taken at session start. Three signals only say which faction moved: `FACTION_STANDING_CHANGED`, `CHAT_MSG_COMBAT_FACTION_CHANGE` (matched with the client's own strings through `ns.GlobalPatterns`) and `UPDATE_FACTION`. The first one that finds a change counts it, so a change is never counted twice. A loss records as a negative gain. A faction missing from the snapshot that first shows up through `FACTION_STANDING_CHANGED` (no amount) waits for its chat gain, which seeds it with that amount; when no chat gain comes within the two-second hand-in window, the next tick or standing event seeds it from the standing at that first sighting, so later gains count.

A hand-in has a two-second window around the quest dialog. Rep inside it goes to `turnInGain` instead of looking like a kill. The sum is recorded as the observed value of that quest when it is plausible. A hand-in that gives 0 rep records the standing as an observed cap.

## What the watcher shows

The watcher shows, top down: the title, a standing bar, then summary lines, an optional hint and the item rows.

- **Standing**: the standing name in its standing colour and `cur/max` in white, or "Exalted".
- **Elapsed**: the session clock (`HH:MM:SS`), then the all-time clock in brackets once it differs. Its width is reserved from a `00:00:00` template, so ticking digits never move anything. The tooltip shows both.
- **Gained**: the session gain, then the all-time gain in brackets once it differs. The tooltip shows both.
- **Rep/hour**: the rate over the last N minutes (default 10), hand-ins left out: a gain inside the two-second hand-in window is flagged in the session samples and not counted. Its tooltip adds the session, all-time and with-looted-items rates, and in grey "Session and all time count hand-ins too.".
- **Held items**: "+N rep", the rep the held items give when turned in now. Hidden when the faction has no turn-ins.
- **To <next standing>** (for example "To Revered:") and **To Exalted**: time to that point as "1h 22m" ("45m" under an hour, "> 999h" past the cap), or "now with turn-ins". Below each, a **with turn-ins** sub-row (grey label indented 10 px, value in green on the same right edge) gives the time counting the rep the held items give when turned in (tooltip: gold "With turn-ins", the time in white, grey "Counts the rep your held items give when turned in."); it shows only when its formatted time differs from the line above. "To Exalted" is left out when the next standing is Exalted. The tooltip names the basis: gold "To <standing>", the time in white and, in grey, "From reputation gained in the last N minutes, hand-ins left out.". When kills give no reputation (none in the last N minutes outside hand-ins, or you are past the faction's kill cap), the time comes from the turn-in items instead, shown as "<time> items only": the turn-ins of the items looted this session, from your standing after the held items. Part hand-ins count their share, observed values and caps apply, and the time is worked out in steps: each turn-in counts at its own rate up to its cap (its `maxRep` or an observed cap), the rest only from the turn-ins that still apply, and one that opens at a higher standing joins there. Its tooltip adds in grey "From turn-in items looted this session: N rep/hour." (the rate at your standing) and "No reputation from kills in the last N minutes." (or "Kills stop giving reputation at <standing>."). When the looted items' turn-ins stop below that standing, it reads "-" with the white tooltip line "Turn-ins stop at <standing>."; a turn-in whose items you never looted does not carry on. It reads "-" with no tooltip when there is no kill rate and no counted drop (nothing looted, an unknown hand-in count, or under a minute of session time); the kill rate never stands in past the kill cap.
- **items** sub-row, under each To line below its with turn-ins row (grey label indented the same way): how far the held items get you toward that standing, counted in one item, as "held / needed". The item is the one you hold the most of (then the most looted) among the turn-ins that are not capped below that standing; needed is how many of it the standing takes from zero (for example Minion's Scourgestone to Revered from Honored 10,046: "25 / 1,580", 79 turn-ins of 20), and held is needed less what is still missing after every held item counts (the Need column of that row). The tooltip title is "Items to <standing>" in gold, then "N more <item>" in white, each turn-in as "N x <items> (+rep each)" in white, a turn-in capped below that standing (its `maxRep`, or a standing where a turn-in gave 0 rep) in grey with ", capped at <standing>", and in grey "Held counts all items in your bags and bank, as <item>.". When every turn-in is capped, the sub-row is **rep** as "held rep / rep needed". Hidden at Exalted, when no turn-in is allowed or counted, and once the held items reach that standing.
- **Also**: other factions that gained this session, largest first, cut to two with "and N more". The tooltip lists all.
- **Hint**: "Bank not seen: open your bank once" or "Bank count from <age>" while the bank count is unknown or from an earlier login.
- **Item rows**, under a small grey header "Looted Held Need Rep": the name, looted this session, held now (bags and bank, a `*` while the bank count is unknown or stale), Need (how many of that item alone are still needed to reach the next standing after all held items count, any partial turn-in left over subtracted; "-" when no allowed turn-in counts it or the held items already reach the next standing; when only a capped turn-in counts the item, the count up to its cap, with the grey tooltip line "Need counts up to the cap at <standing>.") and Rep (the rep the row's held items give now). The Rep cell reads "-" when the row is short of a turn-in (the tooltip says "N more for a turn-in."), "?" when the turn-in count is unknown, or "capped" or "locked". The tooltip is the game's item tooltip plus the counts, the all-time looted count among them.

The watcher grows during a session but never shrinks: its width is kept per mode and resets when a session starts, the shown mode switches or the session stops. Values, the bar, the divider, the column header and the item cells all end one pad (6 px) from the right edge.

The bar shows the standing in its colour with the part the held items add drawn lighter.

## Turn-ins and values

Turn-ins come from the Rep Finder's Questie index (`ns.RepQuests.Repeatables`, with the Rep Finder's `QuestFixes` applied), so the tracker waits for that index. It asks quietly: no notice, polling every 30 seconds and retrying after 5, 10 and 15 seconds. Item counts per hand-in come from `QUEST_PROGRESS` once you open the dialog, then from `Data/TurnInCounts.lua`. The shared `ns.QuestItemCounts` (`Core/QuestItemCounts.lua`) reads every quest's dialog and keeps the counts account-wide in `global.RepTracker.counts` (`QIC.Learn`, `QIC.Store`); the Rep Tracker listens through `QIC.OnProgress` and rebuilds its turn-ins only for its own quests, and `RepTrackerTurnIns` picks learned before the table through `QIC.Pick`. These counts are now learned from any quest's progress dialog, not only the tracker's turn-ins, and shared with the Rep Finder, which shows them under Required items. A quest with no count from either shows "?" in the Rep column and adds no value. The chat shows a note when the dialog and the table disagree.

The value is a greedy simulation: best rep per item first, each set raises the standing and may cross a `minRep`, `maxRep` or observed cap. Turn-ins with no known cap count up to Exalted. The data table, its sources and the kill caps are in `docs/rep-tracker-turnins.md`.

## Items and bank

Bag counts update on `BAG_UPDATE_DELAYED`. The bank count is read while the bank is open and kept until the next visit. Loot counts from `LOOT_READY` once per fresh source and never from bag items. On a fresh login the bank count is "stale" until the bank opens again.

## Hand-ins on the route

`RepTrackerRoute.lua` registers the Turn-in Route source `repitems` (title "Rep hand-ins", order 40, verb "Hand in", icon `questActive`, `refresh`, `questLog = false`; `Register()` is called by `enable`, `Reset()` clears its cache). It works with or without a session and never starts the Rep Finder index.

- `collect` (a click) builds the turn-ins with `RepTrackerItems.BuildNow()` when the index exists, then makes one stop per turn-in the bags can cover, at the hand-in NPC. Without the index it returns `nil, reason` and the planner keeps any stops it has. `RepQuests.HandIn(questId)` gives the NPC (the Questie finisher, else the giver); the points are resolved once when the turn-ins are built, and an NPC with no map location is returned as unknown.
- Held counts are bag counts only (`GetItemCount(item, false)`, never the bank). One set of items covers one turn-in, allocated in `T.Options` order, so shared items are counted once.
- `count` reads only that cache: nil until prepared (it then schedules one deferred build and a hub refresh when the index exists). `done(questId)` is pure: true when a needed item is no longer covered in the bags, or when `T.Allowed` is false at the current standing once the turn-ins are built. Because of `questLog = false`, a hand-in is not removed on `QUEST_TURNED_IN` while more can be handed in.
- Each routed quest is recorded in `ns.CharData("repTracker").routed[questId] = { items = { { itemID, need } }, faction }`; `collect` prunes entries whose quest is neither offered nor on a leg.

## Options

The Helpers tab has the rate window (5-60 minutes), the idle minutes (0-60), "Reset this faction's history" and "Reset all rep history". Both resets confirm and clear this character only.

## Verified in game

Not yet verified in game.
