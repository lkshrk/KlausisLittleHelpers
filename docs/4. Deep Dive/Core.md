# Deep Dive: Core

## Overview

`Core/Core.lua` is the base of the addon. It creates the shared namespace `ns` (also exported as `_G.KLH`), holds the feature registry and the central client gate, owns settings access through AceDB, drives feature startup, and implements the `/klh` slash command. Every other file reads the namespace through `local _, ns = ...`.

## Responsibilities

- Detect the client: `ns.IS_FOREVER` is true when `GetBuildInfo()` returns a build number from 16000 up to 19999.
- Register features and decide which ones are active on this client with these addons.
- Provide settings (`ns.GetSettings`, `ns.IsEnabled`, `ns.ResetFeature`) on top of the AceDB database inside `KLH_Store`.
- Start features at `PLAYER_LOGIN` and build the options at `ADDON_LOADED`.
- Provide the slash command, its alias notice and the sub-command registry.
- Provide small helpers: `ns.Print`, `ns.AddonLoaded`, `ns.AddonTitle`, `ns.RequiresText`, `ns.StripColors`, `ns.CharData`.
- Switch features that declare `disable` on and off live (`ns.ApplyFeature`, `ns.IsRunning`).

## Architecture

```mermaid
classDiagram
    class ns {
        +ID
        +LABEL
        +IS_FOREVER
        +features
        +featureOrder
        +FEATURE_CLIENTS
        +RegisterFeature(spec)
        +ClientAllows(key, isForever)
        +MissingAddons(spec, isLoaded)
        +ShouldEnable(spec, ctx)
        +GetSettings(key)
        +IsEnabled(key)
        +ResetFeature(key)
        +RegisterSlashCommand(name, fn)
        +GetDB()
        +Print(msg)
    }
    class FeatureSpec {
        key
        title
        description
        help
        tab
        section
        requires
        optional
        optionalReason
        alwaysOn
        defaults
        commands
        launcher
        hub
        enable(settings)
        disable(settings)
        options(settings)
        onReset()
    }
    ns "1" o-- "many" FeatureSpec : features
```

## Key Files

- **`KlausisLittleHelpers.toc`**: the load manifest. The repository root is the addon folder (`package-as: KlausisLittleHelpers`). It loads `Libs\embeds.xml` first.
- **`Libs/`**: libraries fetched from `.pkgmeta` by `scripts/libs.sh`; never edit them by hand. luacheck and the TOC check skip the folder.
- **`Core/Core.lua`**: everything described here.
- **`Core/Schema.lua`**: the storage schema engine: standalone, ordered, copy-before-mutation migrations (see below).
- **`Core/Plain.lua`**, **`Core/Questie.lua`**, **`Core/ItemSources.lua`**, **`Core/Reputation.lua`**, **`Core/GlobalPatterns.lua`**, **`Core/QuestItemCounts.lua`**: shared helpers (see [Shared helpers](#shared-helpers)).
- **`Core/Tsm.lua`**: `ns.Tsm`, the one reader of TradeSkillMaster's public API, used by Craft Demand and the Writ & Crate Planner: `Available()` (`TSM_API`, else `TSMAPI_FOUR`, has `GetCustomPriceValue`), `Value(source, itemID)` (the price of `"i:<id>"` through `ns.Plain.Number`, nil on an error), `Valid(source)` (`IsCustomPriceValid`), `Texts()` (TSM's saved custom source texts, read only) and `Call(fn, ...)`, its `pcall` wrapper. Listed after `Core/Plain.lua`; the test runner preloads it too. `AuctionVisible()` tells whether TradeSkillMaster's auction window is in front (`IsUIVisible("AUCTION")`).
- **`Core/Prices.lua`**, **`Core/Prices/Auctionator.lua`**, **`Core/Prices/Tsm.lua`**: `ns.Prices`, the price provider registry and its two providers, chosen in the Prices feature; see [Prices](<Prices.md>). Listed after `Core/Tsm.lua`; the test runner preloads them.
- **`Core/Bindings.lua`**, **`Bindings.xml`**: key binding names and bindings.
- **`Core/Waypoints.lua`**: `ns.Waypoints`, the waypoint provider registry and the facade every feature marks through (see below).
- **`Core/Hub/`**: the hub window: `Contract.lua`, `Hub.lua`, `Rail.lua`, `Window.lua`, `Today.lua`, `TodayReady.lua`, `TodayRunning.lua` and `Helpers.lua` (see below).
- **`Core/Guidance/`**: the four waypoint providers, `TomTom.lua`, `Game.lua`, `EllesmereUI.lua` and `ShortestPath.lua` (see below).
- **`.tools/tests/core_test.lua`**, **`slash_test.lua`**: tests for the gate, `ShouldEnable`, `RequiresText` and the slash handler.
- **`.tools/tests/bindings_test.lua`**: `Bindings.xml` is ASCII and well formed, and each binding has its name string.

## Public Interface

| Function | Behavior |
|---|---|
| `ns.RegisterFeature(spec)` | Asserts `spec.key` (string) and `spec.enable` (function), rejects a duplicate key, returns when `ClientAllows` is false, stores the spec, appends the key to `featureOrder`, and maps each of `spec.commands` (lower case) to the key. |
| `ns.FEATURE_CLIENTS` | Table `key -> "all" / "forever" / "retail"`. Missing key means no client, and `RegisterFeature` prints a one-time developer error for it. Current: `TustUIXPBar`, `MinimapButton`, `FarmTracker`, `QuestieRXPSync`, `SoulstoneReminder` and `LayerPrompt` `"all"`; `TurnInRoute`, `WritCratePlanner`, `RepFinder`, `RepTracker`, `Books` `"forever"`; `MailKeep` `"all"`. |
| `ns.EnableFailed(key)` | True when the feature's `enable` raised an error at login or in `ApplyFeature`. The hub lists no section, ready line or running entry of such a feature; its Tracking tile reads "Unavailable". |
| `ns.ClientAllows(key, isForever)` | Pure check against `FEATURE_CLIENTS`. |
| `ns.MissingAddons(spec, isLoaded)` | Returns the names in `spec.requires` that `isLoaded` rejects. |
| `ns.ShouldEnable(spec, ctx)` | Client allowed, no missing addons, and `alwaysOn` or `ctx.enabled`. |
| `ns.GetSettings(key)` | Returns `profile.features[key]` (creating it) with a read-through metatable on the spec defaults: a nil key reads the default, and a table default is deep-copied into the settings on first read. Never cache the profile table: a profile switch replaces it. |
| `ns.CharData(key)` | Returns the per-character table `db.char[key]` (creating it). |
| `ns.IsEnabled(key)` | True for `alwaysOn`, else `settings.enabled == true`. |
| `ns.ResetFeature(key)` | Sets `profile.features[key] = nil`. Only `core_test.lua` calls it; the options have no per-feature Reset. |
| `ns.WasEnabledAtLoad(key)` | True if the feature runs: `enable` ran at login (or later through `ApplyFeature`) and `disable` has not run since. |
| `ns.IsRunning(key)` | Clearer alias of `WasEnabledAtLoad`; use it in new code. |
| `ns.ApplyFeature(key)` | Only for specs with `disable`: when `ShouldEnable` (client, addons, toggle) and the running state differ, runs `enable` or `disable` under `xpcall` and updates the running state, then asks `ns.Hub.Refresh()` so the Helpers rows follow. Other features are left alone. |
| `ns.RegisterSlashCommand(name, fn)` | Adds a sub-command. `/klh name rest` calls `fn(rest)`. Duplicates assert. |
| `ns.RunCommand(msg)` | The `/klh` handler itself; key bindings call `KLH.RunCommand("<subcommand>")`. |
| `ns.GetDB()` | Returns the AceDB object (created on first use). |
| `ns.RequiresText(missing, titleFn)` | "Requires: A, B" using addon titles with colour codes and textures stripped. |
| `ns.AddonTitle(name)` | `C_AddOns.GetAddOnMetadata(name, "Title")` under `pcall`. |
| `ns.AddonLoaded(name)` | `C_AddOns.IsAddOnLoaded` or the older `IsAddOnLoaded`. |
| `ns.StripColors(s)` | Removes colour codes, texture and atlas tags and extra spaces. |
| `ns.Print(msg)` | Chat line with a green "KLH:" prefix. |
| `ns.Trim(text)` | The text without surrounding whitespace; `""` for a non-string. |

## Implementation Notes

### Startup

The loader frame handles two events. On `ADDON_LOADED` for this addon it calls `ns.RegisterOptions()` once and unregisters. On `PLAYER_LOGIN` it calls `EnableFeatures()` and unregisters. Creating the frame is guarded by `if _G.CreateFrame`, so tests can load the file in plain Lua.

`EnableFeatures` iterates `featureOrder`, builds `ctx = { isForever, isLoaded, enabled }`, and for each feature that passes `ShouldEnable` records `enabledAtLoad[key] = true` and runs `enable(settings)` under `xpcall` with `geterrorhandler()`. The same table is the running state for live features: `ApplyFeature` sets it on `enable` and clears it on `disable`. A spec opts into live switching by declaring `disable = function(settings)`.

### Settings

`Profile()` creates the AceDB store lazily with `{ profile = { features = {} } }` as defaults. AceDB uses the shared `Default` profile for characters without an existing profile mapping; explicit mappings remain unchanged. The `profile` defaults hold only the empty `features` table. `RegisterFeature` builds a read-through metatable from `spec.defaults`, and `GetSettings` attaches it to the settings table, so a new default key reaches existing profiles on the next read.

### Load-on-demand folders

A feature that is off, missing its addon or meant for another class must cost nothing, and WoW only skips files that sit in another addon folder. So these ship as separate load-on-demand addons, each with its own TOC in its source folder: `BossNotes`, `Soulstone`, `QuestSync`, `TustUIXPBar`, `CraftDemand` (with its recipes), `ConjuredTrade` under `Features/`, `Data/Icons` and `Data/Maps`. `move-folders` in `.pkgmeta` names them; the packager and `scripts/sync.sh` turn each into `KlausisLittleHelpers_<Name>`.

- `Features/Modules.lua` (last in the main TOC) registers one entry per feature: title, texts, page, `requires`, commands, `intro`, and `module = "<Name>"`. The feature's own `ns.RegisterFeature` holds only behaviour (`enable`, `disable`, `options`, `defaults`, `hub`) and completes that entry.
- `ns.LoadModule(name)` (`Core/Modules.lua`) loads a folder once. Startup and `ns.ApplyFeature` call it when `ns.ShouldEnable` says the feature runs; `spec.available()` false (wrong class) keeps it unloaded and off the settings. No page loads a folder: without TradeSkillMaster the Crafting page is an info screen drawn by `Features/Modules.lua`. The settings of an unloaded feature are its text and its switch.
- `Module.lua`, first in each folder, points the folder's private table at `KLH`, so its files use `ns` as everywhere else.
- Icon data loads with the first search, icon hover or Icon Search page; map data with the first route or travel time while `terrainPaths` is on.
- WoW cannot unload code: a feature turned off stops all its work at once, and its memory is free after the next reload.
- Mail Keep installs its hooks with the first list entry, and `ns.HubFeatures.WatchHints` listens only to events of hints still to come.

Compiled size (Lua 5.1, KB), Forever / retail: main addon 3538 / 1099, Icons 3538 / 8360, Maps 1430 / -, CraftDemand 869 / -, BossNotes 147 / 141, Soulstone 81 / 81, ConjuredTrade 45 / -, TustUIXPBar 29 / 29, QuestSync 18 / 18.

Tests: `modules_test.lua`; `.tools/tests/toc.lua` gives every TOC-reading test the main TOC plus the folders'; the runner completes a feature file loaded alone with its entry.

### Slash command

`SLASH_KLH1 = "/klh"`, `SlashCmdList.KLH = OnSlash`. `OnSlash` splits the message into name and rest. No name opens the hub (`ns.Hub.Toggle()`; the options when the hub is missing); the first time per account (`global.hubIntroShown`) it opens the Features page. `settings` opens the options. The `KLH_TOGGLE_HUB` binding and the minimap button's left-click take the same path through `KLH.RunCommand("")`. A known name calls its function. An unknown name whose owner feature is missing addons prints "Title: Requires: ...". Otherwise it prints the list of known commands.

Features register their commands from `enable`: `writs` (Writ & Crate Planner), `rep` (Rep Finder), `farm` (Farm Tracker), `repfarm` (Rep Tracker), `books` (Library Books) and `soulstone` (Soulstone Reminder). Because `commandOwner` maps each name in a spec's `commands` to its feature at registration time, the "Requires" message works even when `enable` never ran.

`spec.launcher` (`{ text, onClick }`) is still checked by `RegisterFeature`; it was the default Open of a feature's Helpers row, which the Tracking page no longer has.

### Key bindings

`Bindings.xml` (loaded by the game by name, not listed in the TOC) declares the bindings in the game's Key Bindings settings (never in KLH's options), section `BINDING_HEADER_KLH`. Each binding but the click binding runs `KLH.RunCommand("<subcommand>")`. `Core/Bindings.lua` sets the `BINDING_HEADER_*` and `BINDING_NAME_*` strings; today there are four, `KLH_TOGGLE_REPFINDER` ("Toggle Rep Finder"), `KLH_TOGGLE_BOOKS` ("Toggle Library Books"), `KLH_TOGGLE_HUB` ("Toggle KLH Window", `KLH.RunCommand("")`, the same path as bare `/klh`) and `CLICK KLHConjuredTradeButton:LeftButton` ("Trade Conjured Items"), which has no run line: the game clicks Conjured Trade's secure button `KLHConjuredTradeButton` (`docs/4. Deep Dive/Conjured Trade.md`). It reopens the page that was open when the hub closed less than `Hub.REMEMBER` (300) seconds ago in this session (`Hub.Toggle` with no id; the close time is a Lua local, so a login or reload starts at Dashboard), else Dashboard; a page that is no longer listed also falls back to Dashboard. The first two features are Forever only, but the bindings show on retail too: a nil binding name would show the raw action name rather than hide the entry. A subcommand whose feature belongs to the other client prints "Not available on this client." instead of the unknown-command line. `bindings_test.lua` covers them on both clients.

### Guards for testing

Several pieces check for a global before use (`_G.CreateFrame`, `_G.SlashCmdList`, `_G.C_AddOns`), so `core_test.lua` and `slash_test.lua` can run the file with only the stubs they need.

## Dependencies

- Internal: `Core/Options.lua` (`ns.RegisterOptions`, `ns.OpenOptions`), all features (consumers).
- External: AceDB-3.0 (through `LibStub`), WoW globals (`GetBuildInfo`, `CreateFrame`, `SlashCmdList`, `geterrorhandler`, `C_AddOns`).

## Testing

- `core_test.lua`: `MissingAddons`, `ShouldEnable` with each client rule (all, retail, forever), the `FEATURE_CLIENTS` table.
- `livefeature_test.lua`: `ApplyFeature` and `IsRunning` for a spec with `disable`: it starts and stops once, a spec without `disable` is never switched live, and losing a required addon stops it.
- `hub_contract_test.lua`, `hub_rail_test.lua`, `hub_window_test.lua`: the hub contract, rail and window (see below).
- `slash_test.lua`: loads `Core/Core.lua`, registers a feature with a command, and checks the handler output for gated and unknown commands.
- `settingsentry_test.lua` and `options_test.lua` also load `Core/Core.lua`.

## Potential Improvements

- `ns.ResetFeature` has no caller outside the tests since the per-feature Reset button was removed; drop it or give it a use.

## Storage envelope and migrations

`KLH_Store` is the only declared SavedVariable. It holds `schemaVersion` outside `database`, the table passed to AceDB. `ns.CharData(key)` accesses `ns.GetDB().char[key]`; character data is separate from profiles and is not reset by profile resets. Version 0 is a hard cut: neither `KLH_DB` nor `KLH_CharDB` is imported.

On first database access, `ns.StorageSchema()` creates the schema and migrates a copy of the entire raw envelope before AceDB initialization. Missing versions mean version 0. Invalid or future versions, missing steps, clone errors and failed steps abort initialization; the original global is replaced only after AceDB initializes successfully. AceDB profile operations are not wrapped or migrated at runtime. The schema engine is independent of addon and AceDB internals.

Future versions require consecutive registered steps and synthetic fixtures with meaningful verifiers in `.tools/tests/storage_contract_test.lua`. The contract checks step and fixture coverage, not migration semantics, fixture completeness or in-game persistence.

## Shared helpers

These are not part of the registry, but several features use them. `ns.UI` and the components in `Core/UI/` are described in [UI](<UI.md>).

### `ns.Bags` (`Core/Bags.lua`)

The one place items are counted and bags are walked. `Bags.Count(itemID, where)` is `C_Item.GetItemCount` through `ns.Plain`, counting the bags (`where` nil or `"bags"`), bags and bank (`"bank"`) or bags and reagent bank (`"reagents"`); an unknown place is an error; it returns the count, 0 when it is missing, secret or the API absent, and a second value telling whether it was readable (the Rep Finder rewards pane shows an unreadable count as unknown, not 0); the route (hearthstone, teleport reagents, stop items), Rep Finder, Rep Tracker, Library Books, Soulstone Reminder and the Writ & Crate Planner count through it, the rewards pane too. `Bags.Carried()` returns the carried bag ids (backpack to the last equipped bag, `NUM_TOTAL_EQUIPPED_BAG_SLOTS`, which counts a reagent bag slot where the client has one) and `Bags.Bank()` the bank containers (`Enum.BagIndex.Bank` and the character bank tabs); both are built once from the globals and handed out as copies. `Bags.Each(ids, fn)` walks the given containers (nil = carried) and calls `fn(bag, slot, itemID, count, locked, info)` for each occupied slot: a secret info table or item id skips the slot, a secret or missing count is nil, a secret lock is nil (unknown; Conjured Trade treats it as locked), and `info` is the raw table for any other field, which the caller cleans through `ns.Plain` (Icon Search reads the link and icon). It returns the number of slots read, so 0 means the containers are not readable (the bank when closed). `Bags.List(ids, keep)` collects `{ bag, slot, itemID, count, locked }` records, only for slots where `keep(itemID, count, locked, info)` is true when given: the Writ & Crate Planner lists its crates and receipts with it and Conjured Trade its conjured stacks; the Writ planner's counts and Icon Search's links and icons use `Each`. Listed after `Core/Numbers.lua`; the test runner preloads it. Tests: `bags_test.lua`, `bags_scan_test.lua` (no `GetItemCount` or container read outside `Core/Bags.lua`, seeded).

### `ns.Numbers` (`Core/Numbers.lua`)

The one number formatter. `Numbers.Format(n)` rounds half up and groups thousands with the client's `LARGE_NUMBER_SEPERATOR` (Blizzard's spelling; "," in English, "." in German, a comma when missing); `Numbers.Decimal(n, places)` adds the client's `DECIMAL_SEPERATOR`; `Numbers.Plural(n, one, many)` fills `many`'s `%d` with `Format(n)`. Non-numbers and infinities come back through `tostring`. `UI.FormatNumber`, `UI.FormatDecimal` and `UI.Plural` alias these, so pure modules call `ns.Numbers` without `ns.UI`. Listed after `Core/Plain.lua`; the test runner preloads it. Ids users copy (Icon Search ids, item, quest and spell ids), TSM expressions, saved keys and edit box values stay raw. Tests: `numbers_test.lua` (both separators, rounding, negatives), `numbers_scan_test.lua` (no `"%d of %d"` and no `tostring` of a count field in `Core/` and `Features/`, named exceptions, seeded).

### `ns.Plain` (`Core/Plain.lua`)

The one secret-value guard. Every value from a game API that may be secret goes through it before any comparison, index or arithmetic.

| Function | Behavior |
|---|---|
| `IsSecret(v)` | Whether `v` is a secret value. |
| `Value(v)` | `v`, or nil for a secret. |
| `Number(v)`, `Text(v)` | `v` when it is a plain number or string; nil for a secret or another type. |
| `Flag(v)` | True only for a plain `true`. |

Each returns exactly one value. Listed in the TOC after `Core/Schema.lua`; the test runner preloads it into every `ns`. Pure logic that takes `secret` as a parameter keeps that seam instead of calling `ns.Plain`.

### `ns.Async` (`Core/Async.lua`)

Runs long work as a coroutine in slices of about `Async.BUDGET` (4) ms a frame, so it never freezes the game. Listed after `Core/Plain.lua`; the test runner preloads it.

| Function | Behavior |
|---|---|
| `Run(key, fn, onDone)` | Starts `fn` as a job and runs its first slice at once (in combat after combat); each next slice follows through `C_Timer.After(0)`. When the job ends, `onDone(true, result)` or `onDone(false, err)`; an error also goes to `geterrorhandler()`. Starting a running key runs nothing at once: the key runs once more after the current job, with the latest `fn` and `onDone`. |
| `Yield()` | Called from long loops. Yields only inside a job the runner is resuming, once the slice's budget is spent; the clock (`debugprofilestop`) is read at most every `Async.CHECK_EVERY` (32) calls. Everywhere else, and without `debugprofilestop` (most offline tests), it does nothing, so synchronous callers are unchanged. |
| `Running(key)`, `Waiting(key)`, `Cancel(key)` | Whether a job runs; whether its next slice waits for the end of combat; drop it (its next slice and `onDone` never run). |
| `Left(me)`, `Spend(ms, me)`, `Release(me)` | The frame's shared budget for work outside a job, by consumer name: what `me` may spend now, charging what it spent, and leaving the share when it is done. A frame is one `GetTime()` value; without `GetTime` (most offline tests) every slice gets the full budget. |

Lua 5.1 cannot yield across `pcall`, a metamethod or a C function (`table.sort` comparators, `gsub` callbacks): nothing on the path from a job's function to a `Yield` may be inside one. `Async.Yield(true)` reads the clock on every call, for loops whose every step may be slow (one Questie record). Jobs and named consumers share one budget per frame, fairly: each gets what is left of `BUDGET` this frame less a share (`BUDGET` over the consumers active this frame) for every consumer that has not run yet, but never less than its own share less what it already spent, so a heavy job cannot crowd another down to its minimum. Active are the running jobs not waiting out combat, the consumers that ran in the last `Async.STALE` (0.5) seconds and every one that spent time this frame, an ended job too. A job started inside another gets only what its parent's slice has left, and only the outermost slice is charged to the frame, so nested time counts once; a slice with nothing left still runs up to its first clock check, so no job starves. In combat every slice, the first one from `Run` too, waits for the end of combat (`ns.UI.Defer`); `Wp.Spread` runs its first item outside the job so a route's first leg is still marked at once. A job's `onDone` runs outside the job (`Yield` there does nothing), and `Try` forwards a `Yield` only when it runs in the job's own coroutine; elsewhere it behaves like `pcall`. When a rerun is queued, the finished job's result is dropped (at most once in a row, so steady reruns still deliver). `Async.Try(fn, ...)` is the job-safe `pcall`: it returns `true, results` or `false, err`, and a `Yield` inside it still pauses the job. The checkpoints today: the Rep Finder's model build (`R.BuildModel`, `R.FactionQuests`) and the Turn-in Route's travel search (`TV.TravelTimes`, `G.GroundEdges`, `G.FlightTimes`, `G.Dijkstra`, `RT.Bind`, the terrain near search) and Icon Search (`S.Unique`, `S.Filter`, `S.Results` and the packed-string scans in `IconData`; the page's job `KLH_IconList`, each picker's `KLH_IconPicker<n>`). Outside jobs, the Craft Demand scan and relearn pass size each slice by `Left(me)` and charge `Spend(ms, me)` as `KLH_CraftDemandScan` and `KLH_CraftDemandRelearn`, and `Release` their share when they end. Test: `async_test.lua`.

### Questie readiness (`Core/Questie.lua`)

- `ns.QuestieLoaded()`: the `Questie` global is a table.
- `ns.QuestieReady()`: loaded, and `Questie.started` is true.
- `ns.OnQuestieReady(key, fn, keepWaiting)`: the one shared one-second wait. Each key keeps its latest `fn`, which runs once Questie is ready; a key is dropped when `keepWaiting()` returns false, and the wait stops when no key is left. The Rep Finder's index ("Questie is still loading" while loaded but not started) and the Library Books hand-in line use it.

Listed after `Core/Plain.lua`; the test runner preloads it too.

### `ns.ItemSources` (`Core/ItemSources.lua`)

`IS` says where an item comes from, from data KLH already has. TOC after `Core/Questie.lua`; the test runner preloads it. It runs on hover and click only, never in a scan. Test: `itemsources_test.lua`.

- `IS.PickDrop` and `IS.ItemDrop(itemId, db)`: the Rep Finder's drop pick: the source with the most QuestieDB spawns, then the lowest id. `R.PickDrop` and `R.ItemDrop` are aliases.
- `IS.Catalog(itemId)`: reads only the tables `ns.Data.RepRewards`, `RepRewardVendors` and `RepRewardSources`, never the Rep Finder model or index. One entry per listing: `{ faction, standing, where = "<faction>, <standing>", vendors, source }`, where `vendors` are the names without a side or of the player's side.
- `IS.Questie(itemId)`: nil unless `ns.QuestieReady()` and QuestieDB has `QueryItemSingle` and `GetNPC`. Else `{ vendors, drop = { text, others, object }, quests }` from the item's `vendors`, `npcDrops`, `objectDrops` and `questRewards`. `vendors` are `{ name, text = "Name (Zone)" }`, one per name, sorted: the friendly ones, the others only when there is no friendly one. `quests` are names. Every Questie call is type-checked and under `pcall`.
- `IS.Lines(itemId)` -> `{ { text, colorName } }`, the extra lines of `UI.ShowItemTooltip` (the Crafting page shows them under a teaching item):
  1. catalog lines: "Sold by <vendor> and N more (<faction>, <standing>)", "Quest reward: <name> (...)", "World drop (...)";
  2. up to `IS.VENDOR_LINES` (3) "Sold by <NPC> (<zone>)" lines for vendors the catalog did not name, and a grey "and N more";
  3. "Dropped by <NPC> (<zone>) and N others" or "Contained in <object>";
  4. "Quest reward: <quest> and N more".

  With nothing, one grey line: "Source unknown.", "Questie is still loading." or "Install Questie to see where it comes from.".
- `IS.Points(itemId)`: nil unless Questie is ready; else the located sources `{ mapID, x, y, name, text, via? }`, one per name:
  - catalog vendors of no side or the player's side, through the `RepRewardVendors` npc ids, unless the listing is a quest or drop;
  - Questie vendors by name, with the friendly rule of `IS.Questie`;
  - the picked drop NPC or object.

  The point is the first spawn in the NPC's own zone, else in the lowest area id, with coordinates >= 0 on a map `ns.Waypoints.MapKnown` accepts; else the `ns.Data.RepHints` entrance of that NPC, named "<name> via <entrance>". `text` is "Sold by <NPC> (<zone>)", "Dropped by ..." or "Contained in ...".

### `ns.Reputation` (`Core/Reputation.lua`)

The one home of reputation standing data, read by the Rep Finder, the Rep Tracker and the watcher bar.

| Name | Behavior |
|---|---|
| `EXALTED`, `CAP` | 42000 and 42999. |
| `STANDINGS` | Per standing: floor, reaction (1 to 8), English name. |
| `TierIndex(value)`, `TierLabel(index)`, `StandingLabel(value)` | The labels are the client's `FACTION_STANDING_LABELn`, else the English name. |
| `Standing(data, start)` | `{ label, reaction, value, cur, max, capped }` from a `C_Reputation` faction table, or from the `start` standing without data. A capped standing reads 1/1. |
| `PlayerRace()`, `RaceFree(races, race)` | The player's race file token and name from `UnitRace`, through `ns.Plain` (nil when secret or missing); the set of items in a `RepRewardRaces` faction table that race buys at any standing (nil when none). Read by the Rep Finder model and `ns.ItemSources`. |
| `Reaction(st)` | The standing's reaction; 4 without one. |
| `Color(reaction)` | `FACTION_BAR_COLORS`, else a fallback table. |
| `FactionName(id)` | The client's name through `ns.Plain.Text`, else the `ns.Data.RepFactions` name, else nil. `R.UI.Style.FactionName` in the Rep Finder is an alias. |

### `ns.GlobalPatterns` (`Core/GlobalPatterns.lua`)

`GP` turns a client global string template into Lua patterns. It knows `%s`, `%d`, `%f`, `%1$s`, the grammar codes `|4a:b;` and `|1a;b;`, and `%%`.

- `GP.Patterns(template, captures)`: every alternative. `captures` is one capture pattern or a table by letter; the default is `(.-)`, and `[%d%.]+` for `f`.
- `GP.Match(text, template, captures)`: the captures of the first pattern that matches the whole text, else nil (also for a non-string text or a blank template).

The Farm Tracker's coin lines and the Rep Tracker's faction messages use it.

### `ns.QuestItemCounts` (`Core/QuestItemCounts.lua`)

`QIC` says how many of an item a quest needs. Every game value goes through `ns.Plain`.

- `QIC.Need(questID, itemID, itemName, requested, objectives)` returns the first of:
  1. the quest log objective's `numRequired` (`C_QuestLog.GetQuestObjectives`), matched by the item name in the objective text, or the only item objective when `requested` is 1;
  2. the count learned from a hand-in dialog;
  3. `ns.Data.RepTurnInCounts`, read at call time, number keys only;
  4. nil.
- `QIC.Objectives(questID)`: the quest's item objectives, only while `C_QuestLog.GetLogIndexForQuestID` finds it in the log; else `{}`. `Need` reads them when `objectives` is not passed.
- `QIC.Store()`: the learned store, still `global.RepTracker.counts`. `QIC.Learn(questID, itemID, count)` writes a valid count and returns whether it changed.
- `QIC.Pick(learnedFor, entry, itemID)`: learned, then the table, then the entry's `extra` count (the Rep Tracker's order).
- `QIC.Extra(questID)` and `QIC.ExtraOf(entry)`: the entry's `extra` hand-in items Questie's objectives lack, `{ id, count }` sorted by id, valid counts only; read by the Rep Tracker turn-ins, the Rep Finder's required items and the Route page's quest-log items.
- `QIC.OnProgress(fn)`: registers one shared `QUEST_PROGRESS` frame that learns every quest's required counts (`QIC.ReadProgress`) and calls each `fn(questID, items, changed)`. The Rep Finder refreshes on a change; the Rep Tracker reports table disagreements and rebuilds only for its own turn-ins.

## `ns.Waypoints` (`Core/Waypoints.lua`)

Loaded after `Core/UI/` and before `Features/`; the providers in `Core/Guidance/` load right after it, in the TOC order TomTom, Game, EllesmereUI, Shortest Path (EllesmereUI reuses the game provider, so Game loads first). The Rep Finder, Library Books and the Turn-in Route mark through it and never touch a waypoint addon themselves. Every mark KLH adds is `from = "KlausisLittleHelpers"`, `persistent = false`; KLH never removes a waypoint it did not add.

A provider registers with `Wp.Register(spec)`: `key`, `label`, `order`, `caps = { marks, arrow, arrival }`, `available()` (returns `ok, reason, missing`; `missing` = the addon is not installed), `show(point, title, opts)`, `valid(handle)`, `remove(handle)`, `watch(sink)`, an optional `arrowName`, and as the caps require `mark`, `exists`, `setArrow`, `clearAll` (`marks`) and `arrowEmpty`, `clearArrow` (`arrow`). The sink reports `added`, `removed`, `arrived`, `arrow` and `reloaded`.

| Provider | Key, order | Caps | Notes |
|---|---|---|---|
| TomTom | `tomtom`, 1 | marks, arrow, arrival | TomTom 4.4.0 or newer (beta or release), through its documented methods and callbacks only. KLH keeps the uids it added in a weak table of its own; `remove` and `clearAll` act only on those, so another addon's or the player's waypoint is never removed. `show` on a point that already exists moves the arrow to it and adds no duplicate. |
| Shortest Path | `shortestpath`, 2 | arrow, arrival | Shortest Path Forever's `API` version 2, Forever only. One journey at a time; a refused `Navigate` sets `h.refused`. `CancelStale()` cancels, at restore, a journey owned by KLH that this session did not start (also once a loading one is known). |
| EllesmereUI arrow | `ellesmereui`, 3 | arrow, arrival | The game waypoint, drawn by EllesmereUI's Waypoint Arrow; available while the `EllesmereUIQoL` folder is loaded. Shares the game provider's functions. |
| Game waypoint | `game`, 4 | arrival | The game's user waypoint, super-tracked; no arrow of its own. |

| Function | Behavior |
|---|---|
| `Wp.Providers()` | Rows `{ key, label, available, reason, missing }` in order. |
| `Wp.Provider()` | The chosen provider (Waypoints option `provider`) when available, else the first available in order (Automatic), else nil. |
| `Wp.Chosen()` | The setting and whether `Provider()` had to fall back. |
| `Wp.Can(cap)`, `Wp.Reason(key)` | A capability of the resolved provider; why a provider is unavailable. |
| `Wp.ManyMarksReason()` | Nil while the resolved provider has `marks`; else "<label> shows one waypoint at a time. Choose TomTom in the General settings.", the TomTom update reason, or "Install TomTom to mark many places.". |
| `Wp.OnProviderChanged(owner, fn)`, `Wp.ProviderChanged()` | `fn(old, new)` runs once per change of the resolved provider (the first resolution is silent). The Waypoints feature calls `ProviderChanged` on its option, a profile change and every `ADDON_LOADED`. |
| `Wp.MapKnown(mapID)` | Whether `C_Map.GetMapInfo` has the map; memoised per map for the session. False for a secret or missing id or a missing info; a secret info counts as known for that call and is not memoised. |
| `Wp.Unmarked(targets)` | The targets (`{ mapID, x, y, title }`) the provider's `exists` does not know; all of them without a `marks` provider. |
| `Wp.AddAll(targets, deferKey, onDone)` | Marks the unmarked targets in one `ns.UI.Defer` batch under the required `deferKey` through a `marks` provider; nothing without one. `onDone` runs only when the batch ran deferred (in combat). |
| `Wp.Show(point, title, opts)` | The provider's `show`, with the arrow unless a route is active or the provider's arrow is busy; then prints what it marked and with which provider (or that none is available). It never opens the world map: `OpenWorldMap` from addon code taints the map, and the next map opening in combat fails with `ADDON_ACTION_BLOCKED` on `SetPassThroughButtons`. Deferred under the required `opts.deferKey`. On a single-target provider this replaces the route's target (see the Route Planner). |
| `Wp.OnChanged(owner, fn)` | `fn` runs after a provider `added` or `removed` event, at most once per frame per owner (`C_Timer.After(0)`). |
| `Wp.Listen(owner, handlers)`, `Wp.Watch()` | Sink events fanned out to each owner under `pcall`. A provider keeps one sink, so owners listen here and never call `watch`; watching is retried on every use because a provider's addon may load later. |

The game provider waits one frame on a `USER_WAYPOINT_UPDATED` that leaves no user waypoint, so an arrival (`NAVIGATION_DESTINATION_REACHED`) in the same frame is still reported whether it fires before or after the clear; then it reports `removed` once. A waypoint set by someone else is reported `removed` at once. Each handle reports `arrived` and `removed` at most once.

## The hub (`Core/Hub/`)

`KLHHubWindow` is a 950x496 window titled `ns.LABEL`, with no gear of its own. A 150 px rail sits on the left and an 800x470 page host at x 150 (`Window.lua`, `ns.Hub.UI.CreateWindow(hooks)`). Its position is `features.Hub.windowPoint`; the last section is kept in `ns.CharData("hub").section`. The folder loads after `Core/UI/` and before `Features/`, so `ns.RegisterFeature` sees `ns.Hub` and records each feature's `hub` entry.

Dashboard (`today`) is the default page. Settings is a section of the same window: `Settings.lua` registers `settings` in the hidden `settings` group, with `build` and `show` = `ns.OptionsWindow.Build` and `Show`; `ns.OpenOptions(pageId, featureKey)` is `ns.Hub.Open("settings", { page, feature })`. Reputation, Books, Route and Crafting own their sections; the Writ & Crate Planner opens a separate window.

The hard rule: provider functions called by the hub (counts, ready lines, running entries, helper state, progress cells) read cached values only. They never start a Questie scan or build the Rep Finder index. `hub_cheap_test.lua` walks every hub function with both poisoned (seeded violation).

### Contract (`Contract.lua`, `ns.HubContract`)

- `GROUPS`: `go`, `track`, `tools` and the hidden `settings` group (no label). The rail pins its line to the bottom; `Hub.AddFeature` asserts on a feature section in it, since only the core registers there.
- `Validate(hub)` checks a spec's `hub = { section?, today?, helper?, running?, progress? }` and rejects unknown fields.
  - A section is `{ id, group, order, title, build, show, count?, onEscape?, refresh?, icon?, listMissing? }`; `icon` is a `UI.Textures` name. `listMissing = true` keeps the section listed while its owner is off only because an addon in its `requires` is missing (`ns.MissingAddons`, and `ns.ShouldEnable` would pass with every addon loaded): not on the other client, not when the user switched it off, not after a failed `enable`. Such a section's `build` and `show` must work without `enable` having run; it gets no rail count, and the Dashboard, Tracking and running readers still skip its owner.
  - `helper = { state?, running?, toggle?, open?, hint? }`, or `false` for none; `running` and `toggle` only together.
- `Count(text, style)` keeps a plain non-empty string text and a plain non-empty string style, else nil. A section's `count()` returns `text, style`; the hub reads it through `Count` and hands the rail `{ text, style }`.
- `CountColor(style)`: the colour name for a count: the style itself, green for `"done"`, grey for none. The rail colours its count text with it.
- The pure cleaners `Line(t)`, `Entry(t)` and `Cell(t)` return a copy with only the known fields, or nil without the required ones. A malformed optional field is dropped, not an error. Every string and number is read through `ns.Plain.Text` / `ns.Plain.Number` before any comparison, so a secret counts as missing; `paused` goes through `ns.Plain.Value`.

| Kind | Fields |
|---|---|
| Ready line | `{ text, color?, section?, target?, icon?, iconFile?, detail?, value?, valueColor?, action? = { icon, verb, detail?, run } }` |
| Running entry | `{ text, section?, target?, icon?, iconFile?, detail?, value?, bar? = { cur, max, reaction? }, paused?, pause?, stop? }` |
| Progress cell | `{ title, value, valueColor?, cur?, max?, ticks?, detail?, detail2?, tip?, section?, target? }`; `tip` is a grey tooltip line the cell does not draw, `ticks` keeps values from 0 to 1 |

`Today.Collect` and the rail's running list pass providers' output through `Line` and `Entry`.

### Hub (`Hub.lua`, `ns.Hub`)

| Function | Behavior |
|---|---|
| `AddFeature(spec)` | Called by `ns.RegisterFeature`. Asserts on an invalid contract or a duplicate section id. |
| `RegisterSection(section, featureKey)` | Registers a page; core sections pass nil. |
| `HasSection(id)` | A cheap listed check (running owner, or `listMissing` with only a required addon missing), the predicate `Sections()` uses. |
| `OwnerOf(id)` | The feature key a section was registered with; nil for core sections, unknown ids and nil. Never calls a feature. |
| `Sections()` | Sections of running, not failed features (and core ones), by group, order, id. |
| `Entries()` | The registered feature entries. |
| `Call(fn, ...)` | `xpcall` into `geterrorhandler`; isolates provider failures. |
| `Open(sectionId?, target?)` | Opens a section (nil: `today`, else the first). A registered section that is not listed prints "<title> is not available.". |
| `Toggle(sectionId?)` | Hides the hub when it shows that section (or any, with no id); else opens it. With no id it reopens the page open when the hub closed less than `Hub.REMEMBER` (300) seconds ago in this session, else Dashboard. |
| `Current()`, `IsShown()`, `Frame()`, `RestorePosition()` | State and window access. |
| `Refresh()` | One `C_Timer.After(0)` rail redraw plus the current section's `refresh`. The `refresh` is skipped once when the section called `Hub.Drawn(id)` after the last `Refresh` request. A section that is no longer listed falls back to `Open()`. |
| `CountOf(id)` | `text, style` of a listed section's `count` while its owner runs, through `Contract.Count`; memoised as `count.<id>`. |
| `Running()` | The cleaned `hub.running` entries of running, not failed features; memoised as `hub.running`. The rail and Dashboard share the list and must not mutate it. |
| `RailRunning(list)` | `Running()` without the entries whose `text` is the title of their own listed `section`, which the section line already shows. The rail draws only these; Dashboard draws all. |
| `Pass(fn)`, `Memo(key, compute)` | `Open`, `Refresh`, a reshow and the Dashboard tick run their work inside one pass, in which a `Memo` key is computed once. Outside a pass nothing is cached. Keys: `today.ready`, `hub.running`, `count.<id>`. |

Page lifecycle:
- A page is built once through `build(host, w, h)` and kept. A failed build keeps the old page.
- A page sets its `OnHide` with `SetScript` inside `build` and never sets or hooks it afterwards, because the hub wraps it once after `build`.
- `show(page, target)` runs on every open and again while the page is current, so it must keep the view.
- An ancestor-hidden page is shown again with the hub. Escape calls the section's `onEscape(page)`; returning true keeps the hub open.

### Rail (`Rail.lua`, `ns.Hub.UI.Rail`)

- Section lines (`HEADER_H` high) are stacked from `PAD` with no group labels. Each has the section's `icon` (`line.icon`, `iconName`; 16 px through `UI.Textures.DrawDims`, centred at x 18, hidden when the name does not resolve), the title at x 32 and the count at the right. A `"done"` count style draws the 12 px done check (`line.doneIcon`, `ApplyDone`) instead of the text; the title gives up that width plus `ROW_GAP`.
- The current line has the accent wash at `UI.SELECTED_ALPHA` and `line.bar`, a 2 px accent bar at x 0; hover is the white wash. Both repaint on looks changes.
- The Settings line is pinned at the bottom, at `BOTTOM`.
- The running block sits above Settings: the "Active" heading `ROW_GAP` above up to two 36 px entries stacked with no gap. `line:SetEntry(entry)` draws `line.icon` at x 18 (`entry.icon` through `UI.Textures`, else `entry.iconFile` cropped, else none), `line.text` (body white) and `line.detail` (small grey) at x 32; the text is centred `LEFT` when there is no detail. Hover is the shared white wash and a data tooltip (gold text, white detail). A click calls `onRunning(entry)` with the entry the line shows now, which opens `entry.section`, else `today`, with `entry.target`.
- When entries are left out or the room is short, `rail.moreSlot` (a 26 px Button, `isMore`) holds `rail.more` ("+N more", small grey at `LABEL_X`). It has the hover wash, a data tooltip of the gold "Active" and one white line per left-out entry (it follows refreshes), and a click calls `handlers.onMore`, which opens Dashboard; the click is guarded when the handler is missing.
- The block never covers a section line, so a short rail shows fewer entries and a larger N. Under 26 px of room the whole block (heading, entries, "+N more") hides.
- A hovered entry or section line with a cut title keeps its tooltip across updates; a looks change repaints the entries' named icons. The rail ignores `value`, `bar`, `pause` and `stop`.
- Walk kinds: `railRunning` (149x36) and `railMore` (149x26, a row for the tooltip shape guard), listed in `hub_walk_lists.lua`; `hub_walk_seeds.lua` seeds an oversize violation. `rail_layout_guards.lua` checks the layout.

### Dashboard (`Today.lua`, `TodayReady.lua`, `TodayRunning.lua`)

`ns.HubToday`: section `today`, group `go`, order 10, title "Dashboard", icon `hubToday`.

- `Today.Ready()`: the cleaned ready lines of running, not failed features (`hub.today()`), memoised as `today.ready`; it never calls `running()`. `Today.Collect()` returns those lines and `Hub.Running()`. `Today.Count()` is their number in white, nil at 0.
- The page is a Board page. `page.band` is a `UI.TitleBand` titled "Dashboard" with the summary "<n> ready now" or "Nothing ready" and the rest "<m> active" or "nothing active". Its one action, `page.reset`, shows the grey `upcoming` clock and the small grey `Today.ResetText()`: "Daily reset in " .. `UI.Minutes(m)`, `m` the minutes left rounded up, at least 1, from `C_DateAndTime.GetSecondsUntilDailyReset` through `ns.Plain.Number`. It hides without the API or a value, updates on every draw and once a minute; `ResetText` is not memoised.
- Two full-width scroll panels, `running` ("Active") then `ready` ("Ready now"), each with `gridName`. Their grid slots follow the counts (the running panel takes up to five tracks, the ready panel the rest); `Panel:Place` moves a built panel and keeps its row pool. `page.panels` and `page.byName` hold them.
- `show` and `refresh` are one `Draw`. `Today.FillReady(panel, lines)` and `Today.FillRunning(panel, entries)` fill the panels with pooled 36 px `TwoLineRow`s (`panel.pool`) through `panel:Stack`; the count is always shown, "0" included. Empty states: "Nothing ready." and "Nothing active.".
  - A ready line's `action` becomes `row.actionTool` (16 px; gold verb, grey detail). A linked line without an action gets `row.openTool`, the `pageNext` icon, with gold "Open <section>" and the line in grey.
  - A running row has `stopTool` (icon `stopSquare`) and `pauseTool` (`pause`, or `play` with "Resume" while paused). Tool clicks read the row's current entry, so a reused row never acts on an old one; after a click the hub refreshes. `Today.Retip(row)` re-shows a hovered tool's tooltip after a redraw.
  - A row links only to a listed section other than `today`, and then has a tooltip: gold title, white detail and value, grey "Click: open <section>.". With neither detail nor value it takes the action shape: gold "Open <section>", grey the row text.
- The page's `OnUpdate` redraws only the Active panel once a second, inside `ns.Hub.Pass` and through `ns.Hub.Call`, while entries show. An error stops the tick until the next draw; a changed entry count queues one `ns.Hub.Refresh()`.

### Tracking (`Helpers.lua`)

`ns.HubHelpers`: section `helpers`, title "Tracking", group `go`, order 15. `Helpers.Groups()` makes one "Sessions" group of tiles for the Farm Tracker and the Rep Tracker (features whose `helper` has `toggle`), two per row. A tile shows the title, a description (the running entry's text and detail while one runs) and a state: "Requires: ..." when addons are missing, "Off" when not running, "Unavailable" when `ns.EnableFailed`, else `helper.state()`. Its Start or Stop button calls `helper.toggle`; the Rep Tracker's Start opens a faction menu. Live elapsed clocks belong to Dashboard and the watcher, not the tiles. Empty: "No trackers available.".

### Features page (`Features.lua`, `FeatureHints.lua`, `ns.HubFeatures`)

Section `features` (group `tools`, last before Settings, `/klh features`) lists every feature with an `intro` in its spec, one row and one action each. "Needs you" holds features that are off ("Turn on" switches a live feature on in place; one that needs a reload opens its settings) or not set up (`intro.setup()` returns a label and an optional function), then, greyed, those missing an addon. "Ready" holds the rest: `intro.open` (a section id or function), else the feature's own page, else its settings. A feature whose `spec.available()` is false is left out, e.g. Conjured Trade for classes that cannot conjure. The shared choices on General have no `intro`.

- **First time**: the first bare `/klh` of an account (`global.hubIntroShown` unset) opens this page instead of the Dashboard.
- **New**: `global.features.seen` holds the known features. A fresh install knows them all; an account from 0.8.0 knows all but Boss Notes and, on retail, Soulstone Reminder, RestedXP Quest Sync and Layer Change Prompt; any feature added later is new. New ones carry "New" on the page and the rail until the page is hidden.
- **Hints**: `intro.hint = { event, text, when }` prints one chat line, once per account (`global.features.hinted`), when the event fires (`PLAYER_ENTERING_WORLD`, `TRADE_SHOW`, `MAIL_SHOW`), `when()` passes and the feature still sits under "Needs you". A feature found ready at login or after a hint event gets none later. At most one line per event.

Tests: `features_page_test.lua` on `features_page_fixture.lua`, guards in `features_page_guards.lua`, `hub_entry_test.lua` (first open).

### Progress providers

A feature's `hub.progress()` returns one cell (cleaned by `Contract.Cell`) from cached values only. The registered providers are `RP.HubCell`, `R.HubCell` and `B.HubCell`; no hub page draws them at present.

- `RP.Progress()` (`Features/TurnInRoute/RouteProgress.lua`, after `RoutePlanner.lua`): nil without legs, else `{ done, total, left, seconds, flights, boats, current }`. `seconds` sums `leg.time` over legs not done (nil when one lacks it); `flights` and `boats` count steps of that kind not `passed` in legs not done; `current` is `W.ArrowLeg()` when it is a leg not done, else the first leg not done.
- `RP.HubCell()`, the "Route stop" cell: "<index> of <total>" (`p.index` = the current leg's number; restored legs keep their old numbers), bar done/total, "<m> min left", "<h>h <mm>m left" or "<left> stops left", "Next: <NPC>". Without a route: "No route" in grey, line 2 "Plan one on Route", and `RouteMix.LastMessage()` as the `tip`.
- `R.HubCell()`, "To pick up": "<n> quests", "in <k> factions", "<s> starred". It reads "-" with "Open Reputation" unless `R.RealModel(R.CurrentModel())`, the shared predicate in `RouteGivers.lua` (loaded, no `questsUnavailable`, no `R.notice`). Starred counts only ids in the model.
- `B.HubCell()`, "Books": "<handed> / <total>", a bar with milestone ticks, "<n> to next reward", "Reward: level <n>", "Reward ready" or "Rewards complete", "<n> found", `tip` "Next reward: <name>". Every line fits a 118 px cell at real widths.
- `R.HubFactions(limit)` (`Features/RepFinder/UI/HubFactions.lua`): nil without a real model, else `{ starred, others, closest }`. `others` are unstarred factions with quests to pick up, most first then by name, at most `limit`. `closest`, only when `others` is empty, holds six discovered, not Exalted, not capped, non-currency factions with the highest `standing.cur / standing.max`. `R.UI.FillHubFactions(panel)` fills a panel from `R.HubFactions(12)`: starred rows, the star hint, "Most to pick up" and its rows, then "Closest to the next standing:" and as many candidates (not starred, not shown) as fit the visible body (`R.UI.FACTION_ROW_H`, `ROW_GAP`); without a model, `SetEmpty`. `FactionRow:SetRowWidth(w)` (at least 344; wider lays out as 384; `Update` re-shows the tooltip while hovered) narrows the name column and moves the standing, bar, status slot, count and dash left. The Reputation overview keeps 384.
- `repfinder_window_fixture` takes `extraFactions = n` (n discovered `classic` factions, ids 9001 and up) and `realWidths`.

Tests: `hub_progress_test.lua` (the three cells through a real 118 px `UI.StatCell`), `hub_factions_test.lua`.

### Hub tests

- Contract, rail and window: `hub_contract_test.lua`, `hub_contract_clean_test.lua`, `hub_count_test.lua`, `hub_rail_test.lua`, `hub_rail_running_test.lua`, `hub_window_test.lua`.
- Pages and providers: `hub_today_test.lua`, `hub_today_panels_test.lua`, `hub_today_lines_test.lua` (Route, Rep Finder and Books providers), `hub_today_page_test.lua`, `hub_helpers_test.lua`, `hub_empty_test.lua`, `hub_entries_test.lua` (what each feature reports), `hub_entry_test.lua`, `repfinder_hub_test.lua`, `hub_cheap_test.lua`.
- Fixtures: `hub_fixture.lua` (`Install` opts `noToday`, `noHelpers`), `hub_pages_fixture.lua` (the Dashboard and Tracking pages), `today_page_fixture.lua` (on `repfinder_window_fixture.lua` with `repHub`; stub features Route, Tracker, Farm and Shelf; states sparse, typical and full; opts `reputation = false`, `progress = false`, `cut`; `fx.calls` = the most any one provider of a kind was asked, `fx.ResetCalls()`). `repfinder_setup.lua` is the setup `repfinder_test.lua` and `repfinder_hub_test.lua` share.
- Guards: `hub_pages_guards.lua` runs the design, tooltip and layout guards over the Tracking page and, through `today_page_guards.lua`, over Dashboard: the design walk with hidden pages pruned, tooltip shapes, `G.Judge` plus `PanelProblems` and one bottom line in every state, variant (base, no factions, no progress) and look, real widths included. In typical and full no panel leaves more than 80 px blank under its last row; `BLANK_EXEMPT` (a `W.Allow` keyed "<state>: <panel>" or "<variant>: <panel>") is empty today, and an unused entry fails as stale. The walk allowlists live in `hub_walk_lists.lua`.

### Shared UI values

`UI.Layout` (`PAD` 14, `GROUP_GAP` 10, `ROW_GAP` 4, `BOTTOM` 10, `LABEL_X` 10, `HEADER_H` 26, `STATUS_ICON` 14, `SMALL_ICON` 12) is the spacing feature windows share. `UI.PaintRule(tex)` paints every rule in `UI.RuleColor()`. `UI.Plural(n, one, many)` and `UI.Style.SEP` are text helpers. `ZoneHeader`, `HideToggle`, `EmptyState` and `MarkButton` moved from the Rep Finder into `Core/UI/`.
