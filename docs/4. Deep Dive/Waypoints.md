# Deep Dive: Waypoints

The Waypoints feature (`Features/Guidance/Guidance.lua`, key `Guidance`, titled "Waypoints", `"forever"` in `ns.FEATURE_CLIENTS`, `alwaysOn`, `page = "general"`, `pageOrder = 1`: the "Waypoints" group of the General settings page; `current()` is the label of the provider in use; `optional = { "TomTom", "ShortestPathForever", "EllesmereUIQoL" }`) chooses what shows KLH's waypoints and arrow for the Turn-in Route, the Rep Finder and Library Books. Below are the option, `ns.Waypoints` (`Core/Waypoints.lua`) and the four providers in `Core/Guidance/`; [Core](<Core.md>) has a shorter summary.

## Option

| Setting | Default | Values |
|---|---|---|
| `provider` ("Show waypoints with") | `auto` | Automatic, TomTom, Shortest Path, EllesmereUI arrow, Game waypoint |

- **Automatic** takes the first available provider in this order: TomTom, Shortest Path, EllesmereUI arrow, Game waypoint. TomTom comes first because it is the only one that holds many marks.
- A provider that is not available reads "(not installed)" or "(not available)" and cannot be picked; the description lists its reason ("Install TomTom.", "Update TomTom to 4.4.0 or newer.", "Install Shortest Path Forever.", "Install EllesmereUI (QoL) and turn on its Waypoint Arrow.", ...).
- A saved choice that is no longer available falls back through Automatic, and the description says "<choice> is not available; using <provider>.". The player is never left without guidance while any provider is available.
- `enable` seeds the resolution and calls `Wp.ProviderChanged()` on every `ADDON_LOADED`, so an addon that loads late takes over. The option's `set` and `onReset` (profile switch, copy or reset) call it too.

## What each provider can do

| Provider | Many marks | Arrow | Arrival |
|---|---|---|---|
| TomTom | yes | TomTom's arrow | distance callbacks |
| Shortest Path | no, one journey | Shortest Path's | its stop observer |
| EllesmereUI arrow | no, one game waypoint | EllesmereUI's Waypoint Arrow | `NAVIGATION_DESTINATION_REACHED` |
| Game waypoint | no, one game waypoint | none (the super-tracked waypoint) | `NAVIGATION_DESTINATION_REACHED` |

Without a provider that holds many marks, "Mark all" in the Rep Finder and Library Books and the "Route Waypoints" option (General, under Waypoints; it stores `features.TurnInRoute.waypoints`) are off, with `Wp.ManyMarksReason()` as the reason. The single map pins still work: they show the one waypoint, and with no provider at all they only print that nothing can mark the place. KLH never opens the world map itself, because doing so from addon code taints it.

## `ns.Waypoints`

`Core/Waypoints.lua` (`Wp`) is the provider registry and the facade every feature marks through; no feature touches TomTom or another waypoint addon itself. It loads after `Core/UI/` and before `Features/`; the providers in `Core/Guidance/` are listed in the TOC right after it.

A provider registers with `Wp.Register(spec)`: `key`, `label`, `order`, `caps = { marks, arrow, arrival }`, `available()` (returns `ok, reason, missing`; `missing` = the addon is not installed), `show(point, title, opts)`, `arrowName`, `watch(sink)` and, as the caps require, `mark`, `exists`, `setArrow`, `clearAll` (`marks`) and `arrowEmpty`, `clearArrow` (`arrow`).

| Function | Behavior |
|---|---|
| `Wp.Providers()` | Rows `{ key, label, available, reason, missing }` in order. |
| `Wp.Provider()` | The chosen provider if available, else the first available, else nil. The provider order is sorted once per `Wp.Register`; availability is asked on every call (TomTom keeps its version check per version string). |
| `Wp.Chosen()` | The setting and whether it fell back. |
| `Wp.Can(cap)`, `Wp.Reason(key)` | A capability of the resolved provider; why a provider is unavailable. |
| `Wp.ManyMarksReason()` | Why a many-marks action is off: "<provider> shows one waypoint at a time. Choose TomTom in the General settings.", the TomTom update reason, or "Install TomTom to mark many places.". |
| `Wp.OnProviderChanged(owner, fn(old, new))` | The one change notice: the Rep Finder, Library Books and the Turn-in Route redraw or re-guide. The first resolution is silent. |
| `Wp.ProviderChanged()` | Re-resolves and notifies; called by the Waypoints feature. |
| `Wp.MapKnown(mapID)` | Whether `C_Map.GetMapInfo` has the map, memoised per map for the session. False for a secret or missing id or a missing info; a secret info counts as known for that call and is not memoised. |
| `Wp.Unmarked(targets)` | The targets (`{ mapID, x, y, title }`) the provider's `exists` does not know; all of them when it has no `marks`. |
| `Wp.AddAll(targets, deferKey, onDone)` | One `ns.UI.Defer` batch under the required `deferKey` that marks the unmarked targets through a `marks` provider; nothing without one. The marks go through `Wp.Spread` (job `KLH_WaypointsAdd_<deferKey>`): what fits in the frame at once, the rest over the next frames, stopping when the provider changes. `onDone` runs only when it ran deferred or spread past its first frame. Test: `waypoints_spread_test.lua`. |
| `Wp.Spread(key, items, each, onDone)` | Calls `each(item)` for every item as the `ns.Async` job `key`, as many a frame as fit (`Yield(true)` per item); a new call on the key replaces a running one. Returns the sum of the numbers `each` returned in this frame; `onDone(inline)` at the end. While a spread runs, `Wp.OnChanged` owners are held and hear its marks once, when every spread has ended. `Wp.AddAll` and the route's `W.MarkLegs` use it. Tests: `waypoints_spread_test.lua`, per caller `repfinder_markall_spread_test.lua` and `books_marks_spread_test.lua`. |
| `Wp.Show(point, title, opts)` | The provider's `show`, with the arrow unless a route is active or the provider's arrow is busy; then prints "<title>: marked with <provider>." (or that nothing can mark it). Deferred under `opts.deferKey`, which is required. It never opens the world map: `OpenWorldMap` from addon code taints it (`ADDON_ACTION_BLOCKED` on `SetPassThroughButtons` at the next map opening in combat). |
| `Wp.OnChanged(owner, fn)` | Provider `added` and `removed` events; each owner's `fn` is coalesced to one `C_Timer.After(0)` call per frame. |
| `Wp.Listen(owner, handlers)`, `Wp.Watch()` | Sink events `added`, `removed`, `arrived`, `arrow` and `reloaded`, fanned out to each owner under `pcall` after the core's own change notice. A provider keeps one sink, so owners listen here and never call `watch`. |

Every KLH mark is `from = "KlausisLittleHelpers"`, `persistent = false`.

## Providers

Each file in `Core/Guidance/` registers with `Wp.Register`. Tests: `guidance_tomtom_test.lua`, `guidance_shortestpath_test.lua`, `guidance_eui_test.lua`, `guidance_game_test.lua`, `waypoints_registry_test.lua`.

- **`TomTom.lua`** (`tomtom`, order 1; marks, arrow, arrival). Needs TomTom 4.4.0 or newer in the beta or release channel with every method the provider calls (`AddWaypoint`, `RemoveWaypoint`, `IsValidWaypoint`, `DefaultCallbacks`, `SetCrazyArrow`, `ClearCrazyArrowPoint`, `IsCrazyArrowEmpty`, `RegisterCallback`), because older versions lack the callbacks and arrow calls KLH needs. Otherwise it is unavailable with "Update TomTom to 4.4.0 or newer." ("Install TomTom." when absent). It reads only TomTom's documented methods and callbacks, never `TomTom.waypoints` or `GetKeyArgs`. The uids KLH added sit in a weak provider-owned table with their point and title, and `remove` and `clearAll` act only on those. `show` on a point `WaypointExists` already knows reuses KLH's own uid, else takes the existing uid through `AddWaypoint` (which returns it without adding) and moves the arrow. `guidance_tomtom_test.lua` reads TomTom through a proxy and fails on any other field.
- **`ShortestPath.lua`** (`shortestpath`, order 2; arrow, arrival; one target at a time). Shortest Path Forever's `API` version 2 (`Navigate`, `Cancel`, `CurrentStop`, `ObserveStops`, `Subscribe`, `Ended`), Forever only. A refused `Navigate` sets `h.refused`. `CancelStale()` drops a journey a pre-provider build left running.
- **`EllesmereUI.lua`** (`ellesmereui`, order 3; arrow, arrival). The game waypoint shown by EllesmereUI's Waypoint Arrow, available only while the `EllesmereUIQoL` folder is loaded. This file and `Features/Guidance/Guidance.lua` name EllesmereUI only as the `EllesmereUIQoL` folder, never a global; `standalone_test.lua` lists both as exceptions.
- **`Game.lua`** (`game`, order 4; arrival only, no arrow). The game's own user waypoint, super-tracked. An empty `USER_WAYPOINT_UPDATED` waits one frame (`C_Timer.After(0)`), so a `NAVIGATION_DESTINATION_REACHED` before or after the clear in the same frame still reports `arrived`, then `removed`, each once per handle. A foreign waypoint is reported `removed` at once. EllesmereUI and the game provider share one show, so a target carries over between them.

## Own marks only

KLH never removes a waypoint it did not add. With TomTom it keeps the uids of its own marks and never reads TomTom's internal tables; "Replace KLH's waypoints" in the Turn-in Route removes those and nothing else. A mark the player or another addon set at the same place is reused for the arrow but never removed.

## Changing the provider during a route

The route's marks and arrow are removed through the provider that made them, marks are added through the new one when it has them and the route wants them, and the current target is shown on the new provider. The game and EllesmereUI providers share one waypoint, so the target carries over between them. See the [Route Planner](<Route Planner.md>) for arrival and replacement rules.

## Tests

`guidance_options_test.lua` (values, disabled rows, fallback text, profile switch and reset), `waypoints_registry_test.lua`, `guidance_tomtom_test.lua`, `guidance_game_test.lua`, `guidance_eui_test.lua`, `guidance_shortestpath_test.lua`, `guidance_reguide_test.lua`, `routeguide_single_test.lua`.
