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

- **`Core/Core.lua`**: everything described here.
- **`Core/Schema.lua`**: the storage schema engine (see below).
- **`Core/Questie.lua`**: `ns.QuestieLoaded()`, `ns.QuestieReady()` (`Questie.started`) and `ns.OnQuestieReady(key, fn, keepWaiting)`, one shared one-second wait for Questie to start; a key is dropped when `keepWaiting()` returns false.
- **`Core/Plain.lua`**: `ns.Plain`, the one secret-value guard: `IsSecret`, `Value`, `Number`, `Text` and `Flag`. Each returns nil (or false) for a secret value and always exactly one value.
- **`Core/Bindings.lua`**, **`Bindings.xml`**: key binding names and bindings.
- **`Core/Waypoints.lua`**: `ns.Waypoints`, the waypoint provider registry and the facade every feature marks through (see below).
- **`Core/Hub/`**: the hub window: `Contract.lua`, `Hub.lua`, `Rail.lua`, `Window.lua`, `Today.lua` and `Helpers.lua` (see below).
- **`Core/Guidance/`**: the four waypoint providers, `TomTom.lua`, `Game.lua`, `EllesmereUI.lua` and `ShortestPath.lua` (see below).
- **`.tools/tests/core_test.lua`**, **`slash_test.lua`**: tests for the gate, `ShouldEnable`, `RequiresText` and the slash handler.
- **`.tools/tests/bindings_test.lua`**: `Bindings.xml` is ASCII and well formed, and each binding has its name string.

## Public Interface

| Function | Behavior |
|---|---|
| `ns.RegisterFeature(spec)` | Asserts `spec.key` (string) and `spec.enable` (function), rejects a duplicate key, returns when `ClientAllows` is false, stores the spec, appends the key to `featureOrder`, and maps each of `spec.commands` (lower case) to the key. |
| `ns.FEATURE_CLIENTS` | Table `key -> "all" / "forever" / "retail"`. Missing key means no client, and `RegisterFeature` prints a one-time developer error for it. Current: `TustUIXPBar`, `MinimapButton` and `FarmTracker` `"all"`; `QuestieRXPSync`, `TurnInRoute`, `WritCratePlanner`, `SoulstoneReminder`, `LayerPrompt`, `RepFinder`, `RepTracker` and `Books` `"forever"`. |
| `ns.EnableFailed(key)` | True when the feature's `enable` raised an error at login or in `ApplyFeature`. The hub skips such a feature on Today and offers only Settings on Helpers. |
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

## Implementation Notes

### Startup

The loader frame handles two events. On `ADDON_LOADED` for this addon it calls `ns.RegisterOptions()` once and unregisters. On `PLAYER_LOGIN` it calls `EnableFeatures()` and unregisters. Creating the frame is guarded by `if _G.CreateFrame`, so tests can load the file in plain Lua.

`EnableFeatures` iterates `featureOrder`, builds `ctx = { isForever, isLoaded, enabled }`, and for each feature that passes `ShouldEnable` records `enabledAtLoad[key] = true` and runs `enable(settings)` under `xpcall` with `geterrorhandler()`. The same table is the running state for live features: `ApplyFeature` sets it on `enable` and clears it on `disable`. A spec opts into live switching by declaring `disable = function(settings)`.

### Settings

`Profile()` creates the AceDB store lazily with `{ profile = { features = {} } }` as defaults. AceDB uses the shared `Default` profile for characters without an existing profile mapping; explicit mappings remain unchanged. The `profile` defaults hold only the empty `features` table. `RegisterFeature` builds a read-through metatable from `spec.defaults`, and `GetSettings` attaches it to the settings table, so a new default key reaches existing profiles on the next read.

### Slash command

`SLASH_KLH1 = "/klh"`, `SlashCmdList.KLH = OnSlash`. `OnSlash` splits the message into name and rest. No name opens the hub (`ns.Hub.Toggle()`; the options when the hub is missing) and, once per account (`global.hubIntroShown`), prints a line saying that `/klh` now opens the hub and `/klh settings` the settings. `settings` opens the options. A known name calls its function. An unknown name whose owner feature is missing addons prints "Title: Requires: ...". Otherwise it prints the list of known commands.

Features register their commands from `enable`: `writs` (Writ & Crate Planner), `rep` (Rep Finder), `farm` (Farm Tracker), `repfarm` (Rep Tracker), `books` (Library Books) and `soulstone` (Soulstone Reminder). Because `commandOwner` maps each name in a spec's `commands` to its feature at registration time, the "Requires" message works even when `enable` never ran.

### Key bindings

`Bindings.xml` (loaded by the game by name, not listed in the TOC) declares the bindings in the game's Key Bindings settings, section `BINDING_HEADER_KLH`. Each binding runs `KLH.RunCommand("<subcommand>")`. `Core/Bindings.lua` sets the header and binding names; today there are three, `KLH_TOGGLE_REPFINDER` ("Toggle Rep Finder"), `KLH_TOGGLE_BOOKS` ("Toggle Library Books") and `KLH_TOGGLE_HUB` ("Toggle Klausi's Little Helpers", `KLH.RunCommand("")`, the same path as bare `/klh`). The first two features are Forever only, but the bindings show on retail too: a nil binding name would show the raw action name rather than hide the entry. A subcommand whose feature belongs to the other client prints "Not available on this client." instead of the unknown-command line. `bindings_test.lua` covers them on both clients.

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

### `ns.Waypoints` (`Core/Waypoints.lua`)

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
| `Wp.ManyMarksReason()` | Nil while the resolved provider has `marks`; else "<label> shows one waypoint at a time. Choose TomTom in the Waypoints options.", the TomTom update reason, or "Install TomTom to mark many places.". |
| `Wp.OnProviderChanged(owner, fn)`, `Wp.ProviderChanged()` | `fn(old, new)` runs once per change of the resolved provider (the first resolution is silent). The Waypoints feature calls `ProviderChanged` on its option, a profile change and every `ADDON_LOADED`. |
| `Wp.MapKnown(mapID)` | Whether `C_Map.GetMapInfo` has the map; memoised per map for the session. False for a secret or missing id or a missing info; a secret info counts as known for that call and is not memoised. |
| `Wp.Unmarked(targets)` | The targets (`{ mapID, x, y, title }`) the provider's `exists` does not know; all of them without a `marks` provider. |
| `Wp.AddAll(targets, deferKey, onDone)` | Marks the unmarked targets in one `ns.UI.Defer` batch under the required `deferKey` through a `marks` provider; nothing without one. `onDone` runs only when the batch ran deferred (in combat). |
| `Wp.Show(point, title, opts)` | The provider's `show`, with the arrow unless a route is active or the provider's arrow is busy; then opens the world map, also with no provider. Deferred under the required `opts.deferKey`. On a single-target provider this replaces the route's target (see the Route Planner). |
| `Wp.OnChanged(owner, fn)` | `fn` runs after a provider `added` or `removed` event, at most once per frame per owner (`C_Timer.After(0)`). |
| `Wp.Listen(owner, handlers)`, `Wp.Watch()` | Sink events fanned out to each owner under `pcall`. A provider keeps one sink, so owners listen here and never call `watch`; watching is retried on every use because a provider's addon may load later. |

The game provider waits one frame on a `USER_WAYPOINT_UPDATED` that leaves no user waypoint, so an arrival (`NAVIGATION_DESTINATION_REACHED`) in the same frame is still reported whether it fires before or after the clear; then it reports `removed` once. A waypoint set by someone else is reported `removed` at once. Each handle reports `arrived` and `removed` at most once.

### The hub (`Core/Hub/`)

`KLHHubWindow` (950x496, `UI.Window`, title "Klausi's Little Helpers", the settings gear opens the options) is the one window sections live in: a 150 px rail on the left and a 800x470 page host at x 150. Loaded after `Core/UI/` and before `Features/`.

- **`Contract.lua`** (`ns.HubContract`): `GROUPS` (`go`, `track`, `tools`, in rail order) and `Validate(hub)`, which rejects unknown fields. A feature spec may carry `hub = { section?, today?, helper?, running? }`; a section is `{ id, group, order, title, build, show, count?, onEscape?, refresh? }`. `ns.RegisterFeature` calls `Hub.AddFeature(spec)`, which asserts on an invalid contract and a duplicate section id.
- **`Hub.lua`** (`ns.Hub`): `AddFeature`, `RegisterSection`, `HasSection(id)` (a cheap listed-and-running check, the predicate `Sections()` uses), `Sections()` (those of running features, by group, then `order`, then id), `Entries()`, `Call(fn, ...)` (runs under `xpcall` and `geterrorhandler`), `Open(sectionId?, target?)` (nil opens the last section, `CharData("hub").section`, else the first; a registered section that is not visible prints "<title> is not available." and returns false, an unknown id stays silent), `Toggle(sectionId?)`, `Current()`, `IsShown()`, `Refresh()` (one `C_Timer.After(0)` redraw of the rail and the section's `refresh`), `RestorePosition()` and `Frame()`. A section's page is built once, on first open, through `build(host, width, height)`, and kept. The page sets its `OnHide` with `SetScript` inside `build` and never sets or hooks it afterwards, because the hub wraps that handler once after `build`. `show(page, target)` runs on every open and may run again while its page is current, so it must keep the view. A failed build leaves the previous page shown. A page hidden by an ancestor hide is shown again with the hub. Escape asks the current section's `onEscape(page)`, else closes the hub.
- **`Rail.lua`** (`ns.Hub.UI.Rail`): group labels over 26 px section lines (the current one selected, its `count` text on the right), and a running block at the bottom from the features' `hub.running` entries, with "+N more" when it does not fit.
- **`Window.lua`** (`ns.Hub.UI.CreateWindow(hooks)`): builds the window, the rail and the page host. The position is saved as `features.Hub.windowPoint`; the open section per character in `ns.CharData("hub")`.

The Rep Finder owns the `reputation` section and Library Books the `books` section (group `track`, order 20); the Turn-in Route owns the `route` section (group `go`, order 20, `Features/TurnInRoute/RoutePage.lua`; its rail count is "N stops", and its Today line and running entry link to it); `Today` and `Helpers` are core sections.

- **`Today.lua`** (`ns.HubToday`, section `today`, group `go`, order 10, title "Today"): `Today.Collect()` asks each running feature that did not fail to start (`ns.IsRunning` and not `ns.EnableFailed`) for its `hub.today()` (a list of `{ text, color?, section?, target? }`) and `hub.running()` (one such entry, or nil), each through `ns.Hub.Call`, and drops malformed entries. The page has two locked `ZoneHeader` groups, "Ready now" and "Running", and the empty state "Nothing ready right now." when both are empty. A line with a `section` is a washed row that opens that section (with `target`) and shows its title on the right; a running entry without a `section` links to Helpers; a line without one is plain text.
- **`Helpers.lua`** (`ns.HubHelpers`, section `helpers`, group `tools`, order 90, title "Helpers"): `Helpers.Groups()` builds one row per feature entry (those with `hub.helper ~= false`) under the headers Helpers, QoL and 3rd Party, by the feature's `tab`. A row shows the title, the description and a state: "Requires: ..." when addons are missing (nothing else), "Off" when it does not run (Settings only), nothing but Settings when it failed to start, else the `helper.state()` text and colour. A feature with `helper.toggle` and `helper.running` gets Start or Stop; Open calls `helper.open`, else opens the feature's own hub section, else the `spec.launcher.onClick` (unless the helper toggles); the gear opens the feature's options page when it has `options`.
- **What features report** (`hub = { section?, today?, helper?, running? }`, `helper = { state?, running?, toggle?, open? }`, `helper = false` hides the row): Rep Finder `today` (the total to pick up, plus up to three starred factions with quests, read only from the cached model, so empty until the Reputation page has rendered once in the session) and `helper.state`; Rep Tracker `today` (the rep in held hand-in items), `helper` (Tracking or Paused, Start and Stop, Open on the tracked faction) and `running` ("Rep: <faction>"); Farm Tracker `helper` and `running` ("Farming" or "Fishing", " (paused)") from `FarmTrackerHub.lua`; Turn-in Route `today` (quests ready to turn in by `C_QuestLog.IsComplete`, which can differ from the planner's Questie check), `helper` (stops, Plan or Abort; Open is the Route section) and `running` ("Route: N stops"); the source counts the Route page shows (`RouteMix.Count`) read caches only, and the Turn-in Route's quest watcher also watches `BAG_UPDATE_DELAYED` so the writ count follows; Library Books `today` (books ready to hand in, a ready reward) and `helper.state` (handed in/total). No hub callback touches Questie or the Rep Finder index (`hub_cheap_test.lua`); a feature calls `ns.Hub.Refresh()` when what it reports changes.

### Shared UI values

`UI.Layout` (`PAD` 14, `GROUP_GAP` 10, `ROW_GAP` 4, `BOTTOM` 10, `LABEL_X` 10, `HEADER_H` 26, `STATUS_ICON` 14, `SMALL_ICON` 12) is the spacing feature windows share. `UI.PaintRule(tex)` paints every rule in `UI.RuleColor()`. `UI.Plural(n, one, many)` and `UI.Style.SEP` are text helpers. `ZoneHeader`, `HideToggle`, `EmptyState` and `MarkButton` moved from the Rep Finder into `Core/UI/`.
