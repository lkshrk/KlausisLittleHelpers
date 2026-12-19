# Deep Dive: Farm Tracker

## Overview

Farm Tracker shows a movable text watcher for fishing and farming on retail and Forever. Only one session runs at a time. Its area history is stored in AceDB global settings and shared by all characters.

## Files

- **`Features/FarmTracker/FarmTrackerLogic.lua`**: `ns.FarmLogic`, the pure session, history, sorting and display calculations.
- **`Features/FarmTracker/FarmTracker.lua`**: `ns.FarmTracker`, events, area persistence, watcher, commands and options.
- **`Features/FarmTracker/FarmTrackerLoot.lua`**: `ns.FarmLoot.Read`, reads the open loot window into sources and item slots.
- **`Features/FarmTracker/FarmTrackerHub.lua`**: the hub entry (`FT.HubState`, `FT.HubRunning`, `FT.HubToggle`); see Hub entry below.
- **`Core/UI/Watcher.lua`**, **`Core/UI/WatcherParts.lua`**: the shared watcher the farm mode draws in (see Watcher below).
- **`Core/GlobalPatterns.lua`**: `ns.GlobalPatterns`, the client string matcher the coin lines use.
- **`Core/UI.lua`**: shared number and money formatting.
- **`.tools/tests/farmlogic_test.lua`**, **`.tools/tests/farmtracker_test.lua`**: logic and event integration tests.

## Shared helpers and loot reading

- `FarmLogic.SessionLine(label, session, all)` is the shared "session (all time)" summary line: brackets only when the two values differ, both values in the tooltip. `FarmLogic.ElapsedLine` adds the `HH:MM:SS` clock and its `reserve` template (`00:00:00`). The Rep Tracker uses both.
- `ns.FarmLoot.Read(seen)` reads the open loot window into `{ sources, slots, guids, fromItem }`; each slot is `{ itemID, name, quality, quantity, sources }`. `seen` holds the source GUIDs a farming session already counted, so a source is not counted twice. An `Item-` source (a bag item) is skipped.
- `FarmLogic.FishFailed(session, message, now, strings, secret)` (pure, in `FarmTrackerLogic.lua`) tells whether a `UI_INFO_MESSAGE` or `UI_ERROR_MESSAGE` text is one of the client's own fishing failure strings (`strings` = `_G`). It counts only for a running, unpaused fishing session with a cast pending, and no more than 2 seconds after the channel stop.

## Hub entry

`FarmTracker.lua` registers the hub entry from `FarmTrackerHub.lua` through its `hub` field, with `helper.hint` "Starts when you fish or gather.". `FT.HubRunning` returns:

- `text` "Fishing" or "Farming", `icon` `hubFishing` or `hubFarming`;
- `detail` "N catches" or "N items" from `FarmLogic.ItemTotal` (singular at 1), "Paused" while paused;
- `section` `today`;
- `value` the session clock, `FarmLogic.Clock` of the seconds the watcher shows;
- `paused`, `pause` = `FT.TogglePause`, `stop` = `FT.Stop`.

A counted loot window calls `ns.Hub.Refresh()`; the watcher tick never does.

## Sessions and history

A Fishing channel cast (spell IDs 7620, 131474, 131476 or 131490, or the spellbook Fishing ID) starts fishing, as does fishing loot if a session is not already active in that fishing area. Further casts and fishing loot refresh the idle timer. Fishing ends on a zone or subzone change, or after the configured idle period without a cast (default 10 minutes). Fishing tracks only fishing loot. Its area key combines the zone and subzone.

`/klh farm` or Start on the Tracking page starts or stops manual farming. Farming records non-fishing loot windows and the coin you loot. A zone change ends the old session and starts another for the new zone; subzone changes do not. The first session wins: while farming, Fishing casts and fished loot are ignored; while fishing, `/klh farm` refuses to start farming and says to stop the fishing session first. Start and Stop on the Helpers page (`FT.HubToggle`) stops whichever session runs, fishing included, and starts manual farming when none runs. The stop button on the watcher ends either session. Fishing casts are recognised by spell ID (7620, 131474 and the Fishing spell found in the spellbook under the Fishing profession), the way Fishing Buddy's LibFishing and EasyFishing do.

Loot is read only during a session or for fished loot. Loot opened from bag items is skipped (an `Item-` source GUID or `LOOT_OPENED` isFromItem). A farming source counts once per session; fishing does not deduplicate sources because a pool keeps its GUID. Secret GUIDs share one anonymous source. Loot windows count distinct source GUIDs as attempts; each item records its quantity and number of distinct sources. If source information is unavailable, each window and item falls back to one source. Session counts and area history are updated together. Time is merged into area history on stopping, changing sessions or logging out; the running view includes unmerged time.

## Watcher

Farming gold comes from `CHAT_MSG_MONEY`, which fires for your own coin loot ("You loot ...") and for a group share of a corpse someone else looted ("Your share of the loot is ..."), which opens no loot window of your own. `FarmLogic.LootMoney` matches the text against the client's own global strings (`YOU_LOOT_MONEY`, `LOOT_MONEY_SPLIT` and their `_GUILD` variants, whose guild bank part is left out) and reads the amount with `GOLD_AMOUNT`, `SILVER_AMOUNT` and `COPPER_AMOUNT`, expanding the `|1` and `|4` grammar codes some locales use and ignoring thousands separators. Another player's `LOOT_MONEY` line is rejected. Vendor sales, quest rewards, mail and repairs change money without this event, so they never count. Coin goes to the running farming session's current area; coin from a bag item or fished loot, secret message text and anything during a fishing session is skipped.

The watcher shows the summary as two columns: the yellow labels (Skill when fishing and known, Elapsed, Gold when farming, Failed when fishing, Totals) on the left and the values right-justified to one pad (6 px) from the right edge, the same edge as the item columns. Elapsed, Gold, Failed and Totals read "session (all time)": the session value, then the area's all-time value in brackets once it differs (`FarmLogic.SessionLine`); the tooltip shows both. Elapsed keeps `HH:MM:SS`, and its width is reserved from a `00:00:00` template measured on a hidden string, so ticking digits never move anything. The watcher grows during a session but never shrinks: its width is kept per mode and resets when a session starts, the shown mode switches or the session stops. Below a thin divider (1 px, in the watcher's soft line colour at `UI.EDGE_ALPHA`, only when there are item rows) come the item rows: the name in its quality colour on the left, then right-justified columns `(`, session count, ` : `, session %, `, `, area count, ` : `, area %, `)`. Each column is as wide as its widest cell, so digits and % signs line up across rows; the frame is the widest name plus a gap plus the columns, padded on both sides. `FarmLogic.Lines` returns each row as a name and a list of cells; with `showPercent = false` in the view the percent columns and their ` : ` separators are left out. Fishing totals count items; fishing percentages are each item's share of all items. Farming totals count loot sources; farming percentages are sources dropping the item divided by all sources. Each item row shows session count and percentage followed by area count and percentage. Rows sort by descending quality, session count and area count, then name and item ID. Labels are yellow, skill green, item names use quality colours and other values use the normal text colour. The watcher can be dragged; its position is stored in the current profile under `Watcher`, shared with the Rep Tracker. A position saved by an older version under `FarmTracker` is copied there once (`legacyPointKey`) and then cleared.

Clicking the farm title opens Today (tooltip "Open Today"; `FarmTrackerHub.lua`: `FT.HubState`, `FT.HubRunning`, `FT.HubToggle` feed its Helpers row and the Today running entry, which carries the session clock, pause and stop; the idle hint is "Starts when you fish or gather."). The watcher is shared. The Farm Tracker registers its farm mode with `UI.Watcher.RegisterMode`, and the Rep Tracker registers a reputation mode. The watcher owns the one one-second ticker while any mode runs: each second it runs every running mode's `tick` (the farm mode ends an idle fishing session there, the rep mode pauses an idle session and settles hand-ins) and then redraws once, redrawing a paused shown mode only every five seconds (so its subzone title and the bank hint's age stay current) or when a tick changed something; the ticker is cancelled once the last mode stops. When both sessions run, a switch button in the header shows the other one; the pause button draws a pause icon while running and a play icon while paused; the hidden session keeps running. The header buttons (stop, pause, the mode switch) show a tooltip: a gold verb and grey detail. The farm mode's summary lines with a session and an all-time value show both in a tooltip; its item rows have no tooltips and no column header; the reputation mode's lines and item rows do (see the Rep Tracker deep dive).

## Options and testing

Its settings page offers **Fishing idle minutes** (1-60) and **Reset this area**, which confirms before clearing the active area's history and restarting its session. This reset is unavailable without an active session. **Reset all areas** confirms before clearing all area history shared across characters; it restarts an active session in the same area, or simply clears history if no session is running. Other global data is unchanged. Automated tests cover the pure calculations and the event-driven tracker. In game, check fishing casts and loot, zone transitions, manual farming, the stop button, area resets and shared history across characters.

The watcher can pause and resume the current session without counting time, loot or fishing failures while paused. Changing areas while paused ends the session. Fishing failures show session and area counts for the localized escaped and not-hooked messages; repeated messages for one recognized cast count once. Message and channel event ordering has not been verified in game.
