# Deep Dive: Route Planner

## Overview

The Route Planner (feature key `TurnInRoute`, title "Turn-in Route", Forever only) plans the fastest order and way through a mixed list of stops: quests ready to turn in, writs, library books, Rep Finder quest givers and Rep Tracker hand-ins. One route can hold all of them. It is split across feature files and data tables:

- `Features/TurnInRoute/TurnInRouteGraph.lua`: pure graph and ordering math, `ns.RouteGraph`.
- `Features/TurnInRoute/RoutePlanner.lua`: route lifecycle and public API, `ns.RoutePlanner`.
- `Features/TurnInRoute/RouteTravel.lua`, `RouteState.lua`, `RouteSources.lua`, `RouteMix.lua`: travel planning, saved legs and metadata, stop sources, and what several sources share (switches, the stop cap, additive planning, per-quest done checks).
- `Features/TurnInRoute/RouteRows.lua`, `RouteLeg.lua`, `RouteWindow.lua`: pure view model, leg blocks and the Quest Route strip.
- `Features/TurnInRoute/RoutePage.lua`, `RouteCurrentStop.lua`, `RouteSourcesPanel.lua`, `RouteStopsPanel.lua` and `RouteStopRow.lua`: the Route board and its panels.
- `Features/TurnInRoute/RouteDraw.lua`: map lines and numbered markers, `ns.RouteView`.
- `Features/TurnInRoute/RoutePause.lua`: the instance pause and entrance passing, `ns.RoutePause`.
- `Features/TurnInRoute/RouteAutoFly.lua`: flying to the route's next flight destination at a flight master, `ns.RouteAutoFly`.
- `Features/TurnInRoute/RouteWaypoints.lua`, `RouteGuide.lua`: guiding the route through the chosen waypoint provider (`ns.Waypoints`), `ns.RouteWaypoints` and `ns.RouteGuide`.
- `Features/TurnInRoute/TurnInRoute.lua`: the feature itself, the `quests` and `writs` stop sources, the world map button, options, `ns.TurnInRoute`.
- Other stop sources live with their data: `Features/RepFinder/RouteGivers.lua` (`repgivers`), `Features/RepTracker/RepTrackerRoute.lua` (`repitems`) and `Features/Books/Route.lua` (`books-here`, `books-all`).
- Data: `ns.TaxiPaths` and `ns.Transports` (`Data/TaxiPaths.lua`), `ns.Teleports` (`Data/Teleports.lua`), `ns.Data.Writs`.

## Responsibilities

- Collect stops from registered sources, tag every quest with its source and merge stops at the same place.
- Add to the active route instead of replacing it, keep it to 25 stops and judge each quest by its own source.
- Turn the player position, the stops, flight nodes, docks, hearthstone and teleports into a weighted graph.
- Order the stops (travelling salesman) and produce steps per leg (ground, flight, boat, hearth, teleport).
- Show the route: the Quest Route strip, the hub's Route page, numbered markers and coloured lines on the map canvas.
- Guide the route through the chosen waypoint provider: marks and an arrow with TomTom, one waypoint at a time with Shortest Path Forever, the game waypoint or EllesmereUI's arrow.
- Learn the player's real speeds and hearthstone bind. Save and restore the route across a reload.

## Architecture

```mermaid
graph TB
    TR["TurnInRoute: feature, sources, map button"]
    RP["RoutePlanner: Collect, Plan, Start, Restore, Abort"]
    RG["RouteGraph: Dijkstra, ShortestPath, TwoOpt, Steps"]
    RV["RouteView: map lines and markers"]
    RW["RouteWaypoints and RouteGuide: marks, arrow, single target"]
    LW["RouteWindow"]
    TD["TaxiPaths, Transports, Teleports"]
    Q["Questie modules and HBD"]
    WP["ns.Waypoints: provider registry"]
    CD["db.char.turnInRoute"]

    TR -->|"RegisterSource, Init, PlanSources"| RP
    TR --> Q
    RP --> RG
    RP --> RV
    RP --> RW
    RW --> WP
    RP --> LW
    RP --> TD
    RP --> CD
    RG --> TD
```

## Key Files

- **`Features/TurnInRoute/TurnInRouteGraph.lua`**: `ns.RouteGraph` (`G`). No game calls.
- **`Features/TurnInRoute/RouteSearch.lua`**: the search half of `ns.RouteGraph`: the heap, `G.Dijkstra`, `G.KeyCosts` and `G.Steps`. No game calls.
- **`Features/TurnInRoute/RoutePlanner.lua`**: `ns.RoutePlanner` (`RP`), lifecycle and public API. `RP.Render` calls `ns.Hub.Refresh()`.
- **`Features/TurnInRoute/RouteTravel.lua`**, **`RouteState.lua`**, **`RouteSources.lua`**: `ns.RouteTravel` (travel graph assembly and planning; also exports `ContinentOf` and `PlayerContinent`), `ns.RouteState` (legs, source keys and saving; see Route state and saving) and `ns.RouteSources` (`Src`: the registered sources and `PlanSources`).
- **`Features/TurnInRoute/RouteMix.lua`**: `ns.RouteMix` (`Mix`), loaded after `RouteSources.lua`; see Mixed routes below.
- **`Features/TurnInRoute/RouteProgress.lua`**: loaded after `RoutePlanner.lua`; `RP.Progress()` and `RP.HubCell()`; see Leg times and progress.
- **`Features/TurnInRoute/TurnInRouteSources.lua`**: `ns.TurnInRouteSources` (`TS`), listed after `RouteProgress.lua`: the `quests` and `writs` sources (see Sources).
- **`Features/TurnInRoute/RouteStop.lua`**: `RP.ConfirmStop()`; see Stopping a route.
- **`Features/TurnInRoute/RouteRows.lua`**, **`RouteLeg.lua`**, **`RouteWindow.lua`**: `ns.RouteRows` builds the pure view model, `RouteLeg.lua` draws leg blocks, and `ns.RouteWindow` owns the strip window; see Quest Route window.
- **`Features/TurnInRoute/RoutePage.lua`**, **`RouteStopsPanel.lua`**, **`RouteStopRow.lua`**: `ns.RoutePage` (the hub section, `Lines`, `Count`, `Update`, `ReadyKeys`), `ns.RouteStopsPanel.Fill` and `ns.RouteStopRow(parent, handlers)`, the 36 px stop row; see Route page.
- **`Features/TurnInRoute/RouteSourcesPanel.lua`**: `ns.RouteSourcesPanel.Fill(panel, ctx)`, the Add to route panel; see Route page.
- **`Features/TurnInRoute/RouteStopItems.lua`**, **`RouteCurrentStop.lua`**, **`RouteStopColumns.lua`**, **`RouteStart.lua`**: TOC after `RouteSourcesPanel.lua`, in that order with `RouteStopItems.lua` first: `ns.RouteStopItems`, `ns.RouteCurrentStop`, `ns.RouteStopColumns` (`Cols`) and `ns.RouteStart`, the Next stop and Start card; see Route page.
- **`Features/TurnInRoute/RouteDraw.lua`**: `ns.RouteView` (`Attach`, `Init`, `Draw`, `QueueDraw`, `QueueSettled`, `PreparePaths`). Ground legs are solid yellow bows (a quadratic curve bulging 10% of the leg's length to the left of the travel direction, drawn as 16 pieces; purely visual, since the game gives addons no walking path); flights (blue) and boats (teal) are dotted (4 px dot, 5 px gap, kept in screen pixels at any map zoom): flights along the real flight path from `Data/TaxiPaths.lua`, with the dot pattern carried across the path's bends so the spacing stays even, and boats straight from dock to dock. Each dotted segment is clipped to the canvas plus a 50 screen px margin (`V.Clip`), and the dot phase advances over the skipped length, so a zoomed-in map makes only the visible dots and the spacing stays even across the clip edge. Every point converts with its own instance (`GetZoneCoordinatesFromWorldInstance`; both ends of a boat or ground bow use their own), so the Azeroth world map shows both continents in place. Without that HereBeDragons function a point whose instance differs from the map's (`GetWorldCoordinatesFromZone(0.5, 0.5, mapID)`) is off the map. Lines and markers sit on two layers of the map canvas that `RaiseLayers` puts above the highest other map frame (other addons stack their pins up to level ~3000; capped at 9900) when the map ID changes or the map is shown, not on zoom redraws: lines first, the numbered markers just above. The markers are our own frames, scaled to a constant screen size, not shared map pins. A ground step whose `path` `ns.RoutePath` can turn into points is drawn as that joined line instead of the bow, in the same colour and width: `RoutePath.Points(step, build)` is asked with `build` false once a draw has spent 8 ms (`debugprofilestop`), such a step is drawn through its nodes and the draw is queued again; `false` keeps the bow.
- **`Features/TurnInRoute/RoutePath.lua`** and **`RoutePathCity.lua`**: `ns.RoutePath` (`Points`, `Nodes`, `Ground`, `Begin`, `Run`, `Pull`; `City`, `CityBegin`, `CityRun` in the second file), pure: the world points of a ground step along the way the plan priced, searched on the terrain region grid and the two-layer city grids at draw time, refined on the 8.33-yard mask over the following frames and kept per step table (docs/terrain-routing.md, Drawn paths). Where the game paints a road near the two points, road cells of the terrain's `road` list cost 0.6 times their length (`P.ROAD`), so the line follows the road; walk prices, leg times and the stop order never read that list (docs/terrain-routing.md, Roads). `G.Steps` gives each ground step its `path` and `RouteState.lua` saves it. See Map drawing below.
- **`Features/TurnInRoute/RoutePause.lua`**: `ns.RoutePause`, loaded before the planner. A stop may carry `entrance = { mapID, x, y, name, instanceID }`, visited first and passed on entering the instance whose id is `instanceID`, a `zone` the route list shows when the client lacks its map, and a `hint` text. Inside an instance the arrow and Shortest Path pause and the window shows the stop hint; they resume on leaving. Leaving before a stop is done re-arms its passed entrance.
- **`Features/TurnInRoute/RouteWaypoints.lua`**: `ns.RouteWaypoints` (`W`) guides through the resolved `ns.Waypoints` provider and never touches TomTom: `Guided`, `Marks`, `Guidance`, `NewRoute`, `AddLeg`, `MarkLegs`, `RebuildLeg`, `RemoveLeg`, `RemoveRoute`, `ClearAll`, `ArrowTo`, `PointAt`, `FollowArrow`, `ArrowLeg`, `SetPaused`, `OnTaxiTaken`, `Reguide`. With a `marks` provider it adds one mark per unpassed transit and per stop and points the arrow at the first live one; each leg remembers its provider (`leg.provider`). **`RouteGuide.lua`**: `ns.RouteGuide` follows one target for a provider without `marks` (the leg's first unpassed transit, else the stop), shows it deferred under `KLH_RouteGuide`, advances on a transit arrival, keeps a reached stop's leg without showing it again, and treats a removed target as external until a stop is clicked. A target the provider refused is not retried on refresh, only after the leg or step changes, a stop click (`G.PointAt`), a new route or a provider change. On the game and EllesmereUI providers an arrival is reported whether `NAVIGATION_DESTINATION_REACHED` fires before or after the game clears the waypoint in the same frame. See Guidance below.
- **`Features/TurnInRoute/TurnInRoute.lua`**: feature registration, `T.ReadyWrits`, `T.WritQuestIds`, `T.MissingQuestieApi` (these three stay on `T`), `T.MenuItems`, `T.Plan` (adds), `T.Replan` (replaces; the Refresh handler of a route without source keys), and its hub entry. The hub entry counts complete quest log entries through `ns.Plain`, never through Questie: `section` (`ns.RoutePage.HubSection`), `today` (one "Quest turn-ins" line, icon `questActive`, detail "Q1, Q2 and N more", value N: quests ready to turn in by `C_QuestLog.IsComplete`, which can differ from the planner's Questie check, with an `add` action for `quests` while `RP.Ready()`; links to `route`), `progress` (the "Route stop" cell, `RouteProgress.lua`), `helper` (state `RoutePage.Count`, Plan or Abort; `helper.open` is gone, Open is the section; hint "Plan one on the Route page.") and `running` ("Route" with "N stops left", plus `value` "N min" while `RP.Progress().seconds` is known; links to `route`; no pause or stop). One quest log watcher frame recounts only while the hub is shown; it also watches `BAG_UPDATE_DELAYED`, so the writ count refreshes the hub.
- **`Data/TaxiPaths.lua`**: `ns.TaxiPaths[from][to] = { yards, stopSeconds, { x1, y1, x2, y2, ... } }` in HereBeDragons world coordinates, plus `ns.Transports`: 13 entries of `{ docks = { { instance, wx, wy, side? }, ... }, legs = { yards... }, stops = seconds }`.
- **`Features/TurnInRoute/RouteZones.lua`**: `ns.RouteZones` (`ZoneOf`, `Gated`, `GateVertices(toWorld)`, `AddGates`, `Release`, `Order`, `Walk`), TOC after `RouteTerrain.lua`; see Zone gates below.
- **`Features/TurnInRoute/RouteTerrainGrid.lua`**: `ns.RouteTerrainGrid` (`Cell`, `At`, `Wet`, `Line`, `SWIM_EXTRA`, `MAX_LINES`), pure: the coarse grid and swim mask decoded row by row, and the swum part of a straight line.
- **`Features/TurnInRoute/RouteTerrainField.lua`**: `ns.RouteTerrainField` (`Reach`, `Index`, `Size`, `Apart`, `SPREAD`, `REACH`), pure: the per-node distance fields of `Data/Maps/Terrain.lua`.
- **`Features/TurnInRoute/RouteTerrainNear.lua`**: `ns.RouteTerrainNear` (`Yards`, `Begin`, `RANGE` 500, `LIMIT` 2000, `BUDGET` 6000, `REACH` 4), pure: a bounded search on the 8.33-yard mask `fine` of `Data/Maps/Terrain.lua` for two stops of one region under 500 yards apart; false for a clear line, nil when unknown or the plan's budget is spent.
- **`Features/TurnInRoute/RouteCities.lua`**: `ns.RouteCities` (`Walk`, `Yards`, `Bind`, `Spot`, `Upper`, `Cell`, `Hub`, `Between`, `City`), pure: walks inside Stormwind, Ironforge and the Undercity from the measured hub walks of `Data/Maps/Cities.lua`.
- **`Features/TurnInRoute/RouteTerrain.lua`**: `ns.RouteTerrain` (`Region`, `Info`, `Joins`, `Bind`, `BindGate`, `Walk`, `SNAP`, `GATE_RANGE`, `DETOUR`, `FIELD_DETOUR`, `LONG_SWIM`, `REBIND`), pure; see Walkable terrain below.
- **`Data/ZoneGates.lua`**: `ns.Data.ZoneGates = { continents, zones = { [mapID] = { name, continent } }, list = { { a, b, mapID, x, y, name } } }`, the walkable crossings between the Classic zones of Kalimdor and the Eastern Kingdoms, sourced in `docs/zone-gates.md`.
- **`Data/Teleports.lua`**: six mage city teleports `{ spellID, name, side, reagent = 17031, instance, wx, wy }`.

## Public Interface

### `ns.RouteGraph`

| Function | Purpose |
|---|---|
| `G.FlightTimes(nodes, paths, speed)` | Floyd-Warshall over taxi nodes. Returns `time[i][j]` and `hop[i][j]` (next node). Edge time = `yards / speed + stopSeconds`. |
| `G.FlightHops(nodes, hop, i, j)` | Node IDs along the best flight path. |
| `G.DockRides(transports, side, boatSpeed)` | Docks usable by `side`, each with `rides` to the other docks: half a loop wait plus ride time (60 s added per intermediate dock). |
| `G.GroundEdges(vertices, speed, detour, gated, walk)` | Edges between vertices in the same instance, time = straight distance x detour / speed. With `gated`, two vertices are linked only when either is free (no zones, or a zone not in `gated`) or they share a zone. `walk(va, vb, detour)` (the terrain model) decides a pair first: yards for an edge, `false` for none, `nil` to leave it to the zone rule; a vertex with `regions` is never free, and with `walk` every edge into a vertex that is neither a terrain node nor a gate is `hold`. |
| `G.KeyCosts(vertices, edges, keys)` | Runs `G.Dijkstra` from each of the first `keys` vertices; returns the cost matrix and each search's `prev` and `via`. |
| `G.Dijkstra(vertices, edges, source)` | Returns `dist` (per vertex), `prev`, `via`. Binary heap (`HeapPush`/`HeapPop`), ties popped by lowest state index. A ground edge with `hold` (into a free vertex, see Zone gates) arrives in a second state `v + #vertices` that may leave only by a non-ground edge; `prev` and `via` are keyed by state, and `prev.last[v]` names the cheaper state of each vertex. |
| `G.Steps(vertices, prev, via, source, target)` | Rebuilds the chain from `prev.last[target]` (else `target`), merging consecutive ground steps. |
| `G.ShortestPath(cost, keys)` | Visit order and total: exact bitmask DP for up to 12 keys, else greedy, `G.TwoOpt`, then Or-opt. |
| `G.TwoOpt(cost, path, total)` | 2-opt improvement of `path` in place. Each reversal's cost change is computed incrementally; near the acceptance threshold it re-sums the path so rounding never changes a decision. Returns the new total. |
| `G.PathCost`, `G.Reverse` | Helpers. |
| `G.Shortcuts(facts, opts)` | Hearth (30 s) and known, reagent-backed teleports (15 s) as jump entries. |

### `ns.RoutePlanner`

| Function | Purpose |
|---|---|
| `RP.RegisterSource(key, spec)`, `RP.Sources()` | Source registry, sorted by `order` then key; `RP.Sources()` leaves out `hidden` sources. `spec` has `title`, `order`, `collect` and the options below. |
| `RP.Collect(keys, carry)` | Runs the enabled sources under `pcall`. Returns merged stops, unknown count, quest count, failed titles, the titles of sources that are off, the keys that failed or are not loaded and the reasons they gave (with `carry`, a source's third return value, "their stops stay", replaces its add reason). |
| `RP.MergeStops(lists)` | Merges by `mapID:x:y` (rounded to 0.001) and keeps each quest's source key in `stop.sourceKeys` (parallel to `questIds`); a quest id already in a merged stop is listed once, the first source winning. Does not mutate the inputs. |
| `RP.Plan(stops, { hearth, teleports })` | Returns `{ count, unknown, routed, unreachable, route, total, start }`. |
| `RP.AddSources(keys, done)` | The way every plan action plans: adds the keys' stops to the active route (see Mixed routes). Combat-safe. `done(message, started, quiet)`. |
| `RP.PlanSources(keys, settings, done, getSettings, opts)` | Collect, plan, start, and report `message, started` through `done`. `opts.add` and `opts.carry` are used by adds and by Refresh. Replaces the route when called without `add`. |
| `RP.StopDone(questId, key)`, `RP.StopDoneMany(ids, key)` | Remove a quest (of that source only, when `key` is given) from its leg, drop a leg that has no quests left and refresh once. A quest on no leg is ignored. |
| `RP.SweepDone()` | Removes every keyed quest whose source says it is done; queued on quest and bag events while a route is active. |
| `RP.Ready()` | True once the Quest Route window exists, so a route can be planned. |
| `RP.View(strip)`, `RP.PointAt(leg)`, `RP.SkipLeg(leg)` | The one view builder for the window and the Route page, and their click and skip handlers. |
| `RP.Start(plan, { waypoints })`, `RP.WaypointSteps(mode, hasOldRoute)` | Install a route and add its marks when the provider has them. |
| `RP.Restore()`, `RP.RestoreKeep(questIds, isCompleted)` | Restore a saved route. |
| `RP.Abort()`, `RP.Active()`, `RP.Init(opts)` | Control and setup (`opts.hbd`, `opts.onRefresh`). |
| `RP.LegCount()`, `RP.ShowWindow()` | The number of legs not done (the hub's "N stops left" and the Route page's rail count, counting down as stops are visited), and show the Quest Route strip while a route has legs. |
| `RP.Progress()` | Memoised route progress: `total`, `left`, `done`, `index`, `current`, `seconds`, `allSeconds`, `flights` and `boats`. Missing leg times make the corresponding seconds sum nil. |
| `RP.ConfirmStop()`, `RP.RouteSerial()` | Ask before stopping; the serial prevents a stale confirmation from stopping a replacement route. |
| `RP.TravelTimes(points, opts)` | Travel time from the player to each point, for the Rep Finder. |

`ns.RouteTravel.ContinentOf(uiMapID)` returns the continent map id and name of a map, or nil. `ns.RouteTravel.PlayerContinent()` returns the player's continent map id (nil inside an instance) and whether the player is inside an instance; the Library Books window uses it.

### `ns.TurnInRoute`

`T.ReadyWrits(writs, bagCount, onQuest)`, `T.WritQuestIds(writs)`, `T.MissingQuestieApi(modules)` (names the first missing Questie module or function, nil when complete), `T.MenuItems(sources, active)`, `T.Plan(keys)`.

## Implementation Notes

### Sources

`TurnInRoute.enable` needs `QuestieLoader`, `WorldMapFrame`, and the modules `QuestieDB`, `ZoneDB`, `DistanceUtils` and `HBD`; if `T.MissingQuestieApi` finds something missing it prints that route planning is off and stops. It registers two sources, `quests` (order 1) and `writs` (order 2), through `TS.Register(modules)` in `TurnInRouteSources.lua` (`ns.TurnInRouteSources`, with `TS.EachCompleteQuest(isComplete, visit(info, id, zone))`, `TS.LogComplete`, `TS.WritCount` and `TS.LastWrits`), calls `RP.Init` (its `onRefresh` is `T.Replan`), and hooks `WorldMapFrame` `OnShow` to create the button (once, through `Krowi_WorldMapButtons-1.4`, skipped when that library is missing).

- `quests`: for each quest log entry that is not a header, not a writ quest and complete according to Questie, take the finisher's nearest spawn and convert the area ID with `ZoneDB:GetUiMapIdByAreaId`. Stops get `quests = { title }` and `questIds = { id }`. `done` is true once the quest is not in the quest log.
- `writs`: a writ is ready when its writ item is in the bags (or its quest is in the log) and the requested item count is in the bags. Writs without `mapID` count as unknown. `done` is true once the player is not on the quest and its writ is not in the bags. Both `count`s never build the Rep Finder index.
- `repgivers` (order 30, "Rep givers", verb "Pick up", icon `questAvailable`; `Features/RepFinder/RouteGivers.lua`): the quest givers of the factions the player chose in the menu of the Rep givers add tool on the Route page (the same menu removes one). The stops are the same located givers the Rep Finder's Mark all uses (`R.GiverStops`; an NPC with only an entrance is placed at the entrance as "<NPC> via <Entrance>"). It reads only a real, current model: while the Rep Finder's quests are not loaded, `count` is nil and `collect` returns `nil, reason`. Each routed quest is remembered in `ns.CharData("repFinder").routedGivers`. `done` is true when the quest is completed or in the log. With no faction chosen `collect` returns `{}, 0` at once (never "not loaded", never a model build) and `count` is 0 with the hint "Choose a faction with the Rep givers add button."; `ended` forgets the chosen factions and `routedGivers` when the route ends (Stop, finish or the last stop skipped). The button is inactive with the planner's reason, "No map location known.", "No quests to pick up now." or "Rep givers are switched off on the Route page." (while a faction is already chosen the button stays active as Remove and the tooltip adds that line in grey); while the source is off a click chooses no faction and `R.AddFactionToRoute` returns false.
- `repitems` (order 40, "Rep hand-ins", verb "Hand in", icon `questActive`, `questLog = false`; `Features/RepTracker/RepTrackerRoute.lua`): the Rep Tracker's repeatable turn-ins that the items in the bags can cover. Bags only (the bank is not counted), and one set of items is allocated to one turn-in, in the Rep Tracker's option order, so shared items are counted once. It works with or without a rep session, once the Rep Finder's index exists (it never starts the index; without it `collect` returns `nil, reason`). The hand-in NPC is the Questie finisher, else the giver, resolved once into memory when the turn-ins are built; one with no map location is reported as unknown. Routed quests are kept in `ns.CharData("repTracker").routed`, and `done` is true when the items are no longer there or the turn-in is no longer allowed at the current standing.
- `books-here`, `books-all`: see Library Books sources.

Who plans what: the map button, the launcher and the Helpers row's Start plan `quests`, `writs` and the keys already in the route (`T.Plan(nil)`, `AllKeys`), never `repgivers` or `repitems`. The Rep givers button and the Books Route button and menu are inactive with "Rep givers are switched off on the Route page." / "Books are switched off on the Route page." while their source is off.

### Travel graph (`TravelGraph` in `RouteTravel.lua`)

Vertices are: start, stops, taxi nodes per continent, docks, shortcut landings, terrain portals and links, zone gates. Speed constants: walking 7 yd/s as the floor, ground detour 1.3, taxi default 32, boat 20, flight overhead 20 s. Ground speed is `max(7, run speed, saved mount speed)`.

- Continents come from the start, the stops and the shortcut landings (`ContinentOf`, `ContinentAt`, cached per instance).
- Flight nodes: `C_TaxiMap.GetTaxiNodesForMap(continent)`, undiscovered nodes and the other faction's nodes dropped. Each node gets a zone map position through `ZonePosition`.
- Edges exist between pairs of vertices in one instance that the zone rules allow (ground; see Zone gates), between taxi nodes with a known path (flight), between docks (boat), and from the start vertex to each shortcut landing (hearth or teleport).

### Zone gates

A walk may only cross from one zone into another at a real gate: a road, pass, ramp, tunnel or lift listed in `Data/ZoneGates.lua`. Without this, a flight to Marshal's Refuge in Un'Goro followed by a straight "walk" up the cliffs into Thousand Needles looked shortest.

- `RZ.ZoneOf(mapID)` walks `parentMapID` up to the first map of type Zone (memoised, secrets guarded). Capital cities are zone maps in Forever and have their own gates.
- `RZ.AddGates` (called by `TravelGraph`) gives every vertex `zones = { zone }` (the start from `C_Map.GetBestMapForUnit("player")`, a stop placed through its entrance from `entrance.mapID`, the others from their `mapID`; none when unknown) and appends one gate vertex (`kind = "gate"`, `zones = { a, b }`) per gate on a continent of the graph.
- `G.GroundEdges` receives `RZ.Gated()`, the set of zones that have gates. A vertex in an ungated zone, or without a zone, stays free and links to everything in its instance, as before.
- Data gaps never cut a stop off: `TV.Plan` orders the stops through `RZ.Order`, which runs `G.KeyCosts` and `G.ShortestPath` over the stops reachable from the start. `G.ShortestPath` leaves out a stop it can only reach at an infinite cost (the exact DP finds no finite order and the greedy path stops early), so `RZ.Order` first places each left-out stop at its cheapest finite slot in the path (`Place`: between two stops or at the end), and `RZ.Release` drops the zones only of the stops that are unreachable from the start or fit nowhere, the edges are built again (`TravelGraph`'s fourth result) and the order is computed again; a released stop is free and is reached by a straight walk. `TV.TravelTimes` releases the stops unreachable from the start the same way.
- A free vertex is no walk hub: with a gated set, `G.GroundEdges` marks each ground edge into a free vertex with `hold`, and `G.Dijkstra` never leaves a vertex reached that way by another ground edge. A free stop may end one walk and, as the next leg's source, start another; a free taxi node, dock or landing reached by flight, boat or jump may still be left on foot.
- Gates are only pass-through vertices: they are never keys, `G.Steps` merges the ground links through them into one ground step, and so no route window row, marker or waypoint names a gate.

### Walkable terrain

With the option "Follow walkable terrain" (`terrainPaths`, default on, read through `ns.GetSettings` on every plan) and `Data/Maps/Terrain.lua` for a continent of the graph, `RZ.AddGates` calls `RT.Bind` and returns `RT.Walk`, which `TravelGraph` hands to `G.GroundEdges`; otherwise it returns nil and the zone gates alone decide, as above.

- A vertex on a region that has an open portal or link is bound to it (`regions`, and `zones` = the region's zone). A vertex on no such region takes the nearest connected region of its own zone within 8 coarse cells (`RT.REBIND`). Two bound vertices are linked only inside one region (straight line x `RT.DETOUR`, 1.15, plus half the part of the line that is swum, read from the swim mask through `ns.RouteTerrainGrid`; the ground detour 1.3 stays for the zone gates and the zone rules); regions are crossed through portal and link vertices, whose pairs cost the precomputed walking distance or the link's cost.
- A portal between two zones is open only when `Data/ZoneGates.lua` lists the pair and the portal lies within 1000 yards of one of the pair's gates (the nearest stays when none does), so crossings nobody confirmed (Feralas to Mulgore over the crest) are not walked. Water deeper than 60 yards is no ground, the stored distances count a swum yard as one and a half, and a walk from a stop to a portal standing in water pays the larger of the swum line and that portal's swim surcharge (`ns.Terrain[...].swim`), so a crossing pays its water once. A portal with more than 150 yards of surcharge (`RT.LONG_SWIM`) is closed where a link or a shorter swim joins the same zones and no region loses its only way out.
- A taxi node (by its id), a dock or a teleport landing that is a `fixed` point of `Data/Maps/Terrain.lua` walks to the portals, link ends and other fixed points of its region by the stored fine-grid distance (`v.fixed`). A stop or the start walks to a node by that node's distance field read where the stop stands (`ns.RouteTerrainField`, `RF.Reach`), and to another stop of its region by the larger of the line times 1.08 and the largest difference of their walks to one node; the line estimate remains where no field applies.
- Walks pass only through portal, link and gate vertices; a stop, taxi node, dock or landing ends a walk (`hold`), so it can neither undercut a stored distance nor join two regions.
- A vertex with no such region (unknown ground, an isolated plateau, Stormwind, Ironforge, Undercity) keeps the zone rules and links to the bound vertices of its zone. Only the gates no terrain crossing replaces (those three cities') remain vertices; each is bound to the nearest connected region of its outer zone within 100 yards (Elwynn Forest, Dun Morogh, Tirisfal Glades), so a walk reaches the city from that region.
- `RZ.Release` also drops `regions`, so a stop the terrain cuts off is planned as a free walk.

- Two stops of one region under 500 yards apart with something between them take a bounded search on the fine mask instead of the field estimate (`RouteTerrainNear.lua`); a plan spends at most 6000 settled cells on it and keeps the field estimate for the rest.
- Two vertices inside Stormwind, Ironforge or the Undercity take the city rule (`RouteCities.lua`): each is bound through the 10-yard grid of `Data/Maps/Cities.lua` (two layers where floors lie over one another: upper Ironforge over Old Ironforge, the ruins over the Undercity) to the hub nearest by walking, with the walk to it; the hub-to-hub walks are measured on the city model's floor; the estimate is the line x 1.3 held between that hub walk less and plus the two bound walks, never under the line. The Undercity is entered at the ruins' gate, through the ruins and down a lift (82 yards a ride: expected wait plus travel), or through its sewer. The lift links of the terrain (Great Lift, Thunder Bluff) and Freewind Post's lift run between the ground at the lift cars and cost their line plus 123 yards; the ground at the foot of Thunder Bluff's lifts counts as Mulgore.

Code and load order (all pure, Forever only):

- `RouteTerrainGrid.lua` (`ns.RouteTerrainGrid`, `RG`, TOC before `RouteTerrainField.lua`): decodes a grid or swim row into a string on first use, kept per terrain table. `RG.Cell(c, x, y)` -> row, col; `RG.At(c, row, col)` (region, 0 off the grid); `RG.Wet(c, row, col)`; `RG.Road(c, row, col)` (a road cell of the `road` list; false without one) and `RG.Roads(c, r0, c0, r1, c1)` (any road cell in that box); `RG.Line(c, region, ax, ay, bx, by)` -> swum yards, yards (the share of the line's coarse cells that are wet and of that region or of none, kept per cell pair up to `RG.MAX_LINES` 20000); `RG.SWIM_EXTRA` 0.48. Only the drawn line reads the road cells.
- `RouteTerrainField.lua` (`ns.RouteTerrainField`, `RF`, between the grid and `RouteTerrain.lua`): `RF.Reach(c, region, x, y)`, `RF.Index`, `RF.Size(c)` (133 yards), `RF.Apart(a, b)`, `RF.SPREAD` 2, `RF.REACH` 2 (docs/terrain-routing.md, Distance fields).
- `RouteTerrain.lua` (`ns.RouteTerrain`, `RT`, TOC before `RouteZones.lua`): `RT.Region(c, x, y, accept, reach)` (snap within `reach`, default `RT.SNAP` 3 cells), `RT.Info(c, gates, points)` (cached per continent, gate table, gate points, `RT.GATE_RANGE` 1000 and `RT.LONG_SWIM` 150; returns `{ portals, links` (open ones by index)`, live` (regions with an open node)`, zones` (zones of live regions)`, joined` (zone pairs an open node joins)` }`), `RT.Joins(info, a, b)`, `RT.Bind(vertices, terrains, gates, points)` (returns the infos by instance; appends `kind = "portal"` and `kind = "link"` vertices, a link end with `other` and `cost`), `RT.BindGate`, `RT.Walk(va, vb)` (the fifth argument of `G.GroundEdges`; yards, `false` for different regions, nil when an end has no `regions`), `RT.DETOUR` 1.15, `RT.FIELD_DETOUR` 1.08, `RT.REBIND` 8. `RT.Walk` keeps each vertex's field lists in a weak table.
- `RouteTerrainNear.lua` (`ns.RouteTerrainNear`, `RN`, TOC after `RouteTerrainField.lua`): `RN.Yards`, `RN.Begin()` (called in `RT.Bind`; the spent budget is kept per coroutine, so a plan run between the slices of a paused Rep Finder build does not spend the build's budget), `RN.Open(c, row, col)` (whether a fine cell is walkable, used by the drawn paths).
- `RouteCities.lua` (`ns.RouteCities`, `RC`, TOC after `RouteTerrain.lua`): asked by `RZ.Walk` when `RT.Walk` returns nil, only with `terrainPaths` on.

Rules worth knowing before an edit:

- No file but `RouteZones.lua` reads the `terrainPaths` setting. `RZ.AddGates` clears `regions` first, keeps only gates whose pair `RT.Joins` denies (the three cities'), and binds each to the nearest live region of one of its zones within `RT.SNAP` (`RT.BindGate`: all four gates, on Elwynn Forest, Dun Morogh and, for the Undercity's lifts and sewer, Tirisfal Glades).
- A cross-zone portal or link is open only for a zone pair `Data/ZoneGates.lua` lists. A portal to a zone-0 region is open unless that region touches an unlisted pair; zone 0 to zone 0 never joins. A long swim stays open when it is the shortest way to join two regions nothing else joins (taken shortest first).
- A vertex on no live region is not rebound when its own zone is gated but has no live region (Stormwind, Ironforge, Undercity). `scripts/terrain/links.py` snaps a link end to its zone's largest region within `MAIN_SNAP` 120 cells when that region is `MAIN_RATIO` 4 times the nearest one, so Dun Morogh's main region is live.
- `RT.Walk` between a vertex and a portal takes the larger of the line price and `swim[portal]` of that region's side, never both, because node-to-node `dist` already holds the water. A bound taxi node, dock or landing counts as a node through its `fixed` point without becoming a walk-through `node`.
- With `walk` set, `G.GroundEdges` marks every edge into a vertex that is neither a node nor a gate `hold`, so no walk passes through a stop, taxi node, dock or landing. `RZ.Release` drops `regions` with `zones`.

Terrain tests (see also Testing): `routeterrain_test.lua` and `routeterrain_grid_test.lua` (synthetic), `routeterrain_field_test.lua`, `routeterrain_plan_test.lua`, `routeterrain_limits_test.lua`, `routeterrain_gaps_test.lua`, `terrain_fixed_test.lua`, `routecities_test.lua`, `routeterrain_near_test.lua`, and the terrain run in `routezones_plan_test.lua`. The real-data ones run on `routeterrain_kit.lua` (the planner on real data: `K.Start`, `K.Stop`, `K.Through`, `K.Tally`, `K.seen`, `K.settings`, `K.Done`).

Details, counts and limits: [docs/terrain-routing.md](../terrain-routing.md), Runtime, Close pairs and Cities.

### Ordering

`TV.Plan` (`RP.Plan`) builds the graph with `TravelGraph` and calls `RZ.Order`. `RZ.Order` runs `G.KeyCosts` (`G.Dijkstra` from the start and every stop vertex) to get a cost matrix, keeps the stops reachable from the start and calls `G.ShortestPath`; a stop the path left out is placed at its cheapest finite slot. When a stop is unreachable from the start or fits nowhere, `RZ.Release` drops its zones and a second pass rebuilds the edges (`TravelGraph`'s fourth result), the costs and the order (see Zone gates). Dijkstra uses a binary heap. With 12 or fewer vertices (start included) `ShortestPath` uses an exact bitmask DP (`Exact`). Otherwise it builds a greedy path and improves it with `G.TwoOpt` (incremental cost change) and Or-opt (segments of 1 to 3). Stops still unreachable after the second pass are counted, not routed.

### Learning

- `OnTakeTaxiNode` (hooked on `TakeTaxiNode`) sums yards and stop delays over the route legs from `ns.TaxiPaths`, waits up to 20 half-second ticks for `UnitOnTaxi`, and `OnLanded` computes the speed. Flights under 20 s or speeds outside 15 to 80 yd/s are ignored. The saved `taxiSpeed` is a running average of up to 10 samples.
- `RecordMountSpeed` keeps the last 5 run speeds seen while mounted (`mountSamples`) and saves their maximum as `mountSpeed`.
- `OnHearthBound` (event `HEARTHSTONE_BOUND`) saves the bind position and name. `HearthReady` checks the bind still matches `GetBindLocation()`, a hearthstone (item 6948) is in the bags and its cooldown is over.
- `Plain()` drops secret values before they are compared.

### Flying to the next stop

On `TAXIMAP_OPENED` with a route active, `ns.RouteAutoFly.OnOpened(legs, keys, W.ArrowLeg())` picks the flight itself when the `autoFly` setting is on, Shift is not held and the player is not in combat. It follows the leg the arrow points at (`AF.Leg`: the stop picked in the route window while its arrow is live, else the first leg not done) and takes that leg's first flight step not yet `taken` whose first hop is the node `C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID())` reports as `Enum.FlightPathState.Current`; boat, entrance, teleport and hearth steps before it never block it, since the player standing at that flight point has already made them. Its last hop must be listed there as `Reachable`. Then it calls `TakeTaxiNode(slotIndex)`, which the `OnTakeTaxiNode` hook times like a manual pick, and prints "<window title>: flying to <destination>. Hold Shift at a flight master to choose yourself.", the title from `ns.RouteSources.Words(keys)`. Otherwise the map opens as usual. `ns.RouteAutoFly.OnOpened(legs, keys, arrowLeg)` is called by the planner; test `routeautofly_test.lua`, and the taken and passed marking in `routetaxi_test.lua` and `routemarks_test.lua` on `routeevents_fixture.lua`. Every taxi value is read through `ns.Plain`; a secret Shift or combat state counts as held, and a secret node id, state or slot means no flight. A flight step has two flags: `passed` (the window's done tick, also set when the provider reports a transit mark or target arrived) and `taken` (set only when the player took that flight), which is what auto-fly gates on; both are saved. The `TakeTaxiNode` hook also keeps the destination node (`TV.TakeTaxiTarget()` returns and clears it, and gives nil once it is more than 10 s old; a takeoff wait that gives up clears it too). On every `PLAYER_CONTROL_LOST`, route or not, `W.OnTaxiTaken` runs a second later and consumes that target; when the player is on a taxi it marks the first flight step of the same leg as auto-fly that is not yet taken and ends at that node as taken and passed (removing its transit waypoint, if any), whatever the provider, so a second flight in the same leg is taken in turn. A known destination that matches no such step marks nothing; only without a known destination does it fall back to the first live flight transit waypoint.

### Route state and saving

`ns.RouteState` (`RouteState.lua`) owns the legs, the route's source keys and saving, in `ns.CharData("turnInRoute").route`. Each leg has `number`, `stop`, `steps`, `transit` (waypoint handles for flight and boat steps), an optional `uid` (stop waypoint), `provider` (the provider that made its handles) and an optional `time` (see Leg times and progress). Each ground step keeps its `path` (the vertices walked through, from `G.Steps`), and a flight step its `passed` and `taken` flags; all are saved.

- A saved route of the removed pickup kind is dropped on restore.
- There is no Shortest Path route any more: a legacy saved `shortestPath` flag is ignored on restore, which calls the Shortest Path provider's `CancelStale()` once when that provider is available.
- The saved `waypoints` flag says whether the route wants marks (the Turn-in Route `waypoints` setting, add or replace), not whether the provider had them; marks are added only while the provider has `marks`. Legacy caveat: a route saved on a provider without marks before this rule carries `waypoints = false`, so after a later switch to TomTom it gets the arrow but no marks until it is planned again.
- Restore runs 3 seconds after `RP.Init`; sources that must judge restored stops (the books sources) register before that.
- Every `Refresh` saves, but `St.Save` copies a leg only when it changed: a step's copy is kept until its `passed`, `passedBy` or `taken` flag changes, and a stop's until it gets new lists or loses a quest (`RemoveAt`); the leg's `time` and `number` count too. Test: `routestate_save_test.lua`.
- `RP.Start` and `RP.Restore` mark their legs through `W.MarkLegs(legs)`, a `Wp.Spread` job `KLH_RouteMarks`: the legs that fit in the frame (always the first) are marked at once, the rest one leg per step over the next frames; a leg marked meanwhile (`W.RebuildLeg`) or done is skipped, and a new `MarkLegs` cancels the old job. When it ends after its first frame it calls `Refresh`, so the arrow follows. Test: `routejobs_test.lua`.

### Stopping a route

`RouteStop.lua` holds `RP.ConfirmStop() -> shown`, the popup `KLH_STOP_ROUTE`: "Stop the route? Its N stops are removed.", buttons "Stop" and `CANCEL`. It returns false with no legs. With legs left but all done it ends the route without asking and returns false. Accept calls `RP.Abort()` only while `RP.RouteSerial()` is still the serial it was shown for and legs remain; the serial is bumped by `RP.Start`, `ClearRoute` and the finish in `DropLegs`, so a stale popup never stops a newer route.

These ask first: the strip window's Stop (`onStop`), the map button menu's "Stop route", the Helpers row's Stop (`helper.toggle`) and the Route page's Stop tool. The watchers' stop icons stay one click. Test: `route_stop_confirm_test.lua`.

### Guidance

`ns.RouteWaypoints` (`W`) reads the resolved `ns.Waypoints` provider and never `_G.TomTom`. `W.Guided()` is true when a provider resolves, `W.Marks()` when it has `marks`, and `W.Guidance()` returns `{ label, arrow }` (`arrow` = the provider's `arrowName`, or nil). Sink events reach the route through `Wp.Listen(W, handlers)`; the route never calls a provider's `watch` itself.

With a `marks` provider:

- one mark per unpassed transit (titled `<n>. Fly to`, `<n>. Sail to` or `<n>. Enter via`) and one per stop (kept on arrival);
- the arrow points at the leg's first live mark;
- a removed or arrived transit mark counts as passed, a removed stop mark as gone;
- a foreign arrow change makes the target external until a stop is clicked;
- `reloaded` rebuilds stale legs;
- "Replace" clears only KLH's own marks (`clearAll`).

Without `marks`, `AddLeg` adds nothing and `ns.RouteGuide` follows one target: the leg's first unpassed transit `from` with a map, else the stop when `G.Navigable` (shown with `keepOnArrival`).

- `arrived` on a transit marks the step `passed` (a flight's `taken` stays the taxi hook's) and shows the next point; `arrived` on the stop keeps the leg.
- `removed` of the current target (another addon or a "Mark on the map" click took the one waypoint) makes it external, so refreshes show nothing until a stop is clicked. `W.NewRoute()` (a new or restored route), the route's end and `W.PointAt` reset that.
- The single-target `show` runs deferred under `KLH_RouteGuide`. A newer target replaces the queued one; a transit arrival in combat passes the step at once and shows the next point after combat; a pending show keeps the handle it replaces, so a switch still clears it.
- A refused Shortest Path handle (`h.refused`) is not retried on refresh: `G.Show` skips the same leg, step and provider until the leg or step changes, a stop is clicked (`G.PointAt`), a new route starts (`G.End`) or the provider changes (`G.Reguide`).

Each leg remembers the provider that made its handles (`leg.provider`); a leg without one is rebuilt. `W.SetPaused(true)` clears the arrow or target through the provider, and leaving an instance shows the point again. `RouteAutoFly` keeps using `W.ArrowLeg()`.

Provider changes: when the resolved provider changes while a route runs (the Waypoints option, a profile switch or reset, an addon loading late), `W.Reguide(old, new)`, registered by `RP.Init` through `Wp.OnProviderChanged`, removes each leg's marks and the arrow through the provider that made them (`leg.provider`, under `pcall`, errors to `geterrorhandler()`), adds marks through the new one when it has them and the route wants them, and shows the current target on the new provider (deferred; nothing while paused in an instance). The game and EllesmereUI providers share one show, so the target carries over between them; any other switch clears an external target (a foreign TomTom arrow survives a switch to TomTom).

`RouteRows.View(legs, ctx)` takes `ctx.guidance = { label, arrow }`. A leg's tooltip reads "Click: point the <label> arrow here." with `arrow`, "Click: set the map waypoint here." without, and has no click line without a provider or while paused. No TurnInRoute text names TomTom as the only way to be guided.

Tests: `routeguide_single_test.lua`, `guidance_reguide_test.lua`, `routeevents_test.lua`, `routewiring_test.lua`; `routefiles.lua` also loads `Core\Waypoints.lua` and `Core\Guidance\*.lua`.

### View model

`ns.RouteRows` (`RR`) builds the pure view model from `ctx.words` and `ctx.sourceOf`. `RP.View(strip)` is the one builder for the window and the Route page; with `strip` false it still lists every leg. `RouteRows.View` uses `W.ArrowLeg()` to find the current leg and shows active, paused, finished and empty states; a paused route shows an instance banner (`view.banner`).

- `RR.Strip(view)` is the block set the strip draws (see Quest Route window).
- Without `ctx.strip`, `RR.View` adds `view.doneBlocks` (`{ leg, stop = { number, name, zone, icon }, done = true }` in leg order).
- Every `block.quests[k]` carries `verb` and `icon` from its source, else the route's words.
- With `ctx.strip` and `ctx.leftOut` it sets `view.strip`, the count "N stops left - M left out" and its cut fallbacks `shortCount` ("N left - M left out") and `leftOutText` ("M left out").
- `RR.StepText`, `RR.Tooltip` and `RR.Count` give the step line, a leg's tooltip and the count text the page reuses.

### Quest Route window

`ns.RouteWindow` (`RouteWindow.lua`) owns the Quest Route window, a strip of a few stops. `RouteLeg.lua` draws its leg blocks; the stop icon is drawn at `UI.Textures.DrawDims(name, 16)`.

- Size: the setting `stripStops` (default `RR.STRIP_STOPS` 4, from 1 to `RR.STRIP_MAX` 8), handed to the planner as `RP.Init`'s `stripStops` getter and to the view as `ctx.stripStops`. The current block is drawn in full, the following blocks as one-line `compact` copies and, from 3 up, `view.lastDone` first (the last done leg before the current one, at `UI.IDLE_ALPHA`, no click, tooltip name, zone, "Done."); with none done another following stop takes its place. `RP.Redraw()` redraws it after the slider or a profile reset.
- Footer: the count, or `shortCount`, then `leftOutText`, when the longer text would run under Refresh.
- Title: a washed button (gold "Open the route", grey "Shows every stop and what you can add.") that calls `ns.Hub.Open("route")` and keeps the window draggable.
- An empty plan prints its message and leaves the strip hidden; nothing is drawn (`RP.ShowEmpty` is gone). A message state resets the scroll.
- X hides the strip without ending the route; Stop asks first (`KLH_STOP_ROUTE`); Escape does not close it.
- Refresh replans from the sources: a route whose keys all have `refresh` replans those keys (`RP.PlanSources` with `carry`), any other route uses `T.Replan`. Clicking a leg aims the arrow at it (`RP.PointAt`); its remove action drops the leg (`DropLeg`, also `RP.SkipLeg`).

### Map drawing

`ns.RouteView` (`RouteDraw.lua`) draws the lines and markers (see Key Files for the bows, dots, layers and instance conversion). Markers are KLH's own frames, not shared map pins.

- A ground step is drawn along `ns.RoutePath.Points(step, false)`: the draw only reads the path cache. `V.PreparePaths()` builds the paths as the `ns.Async` job `KLH_RoutePaths` (every ground step of every open leg, `Points(step, true)` until no longer `coarse`, with `ns.Async.Yield` inside `P.Run`); `RP.Start` starts it, and so does any draw that finds a step not built. Meanwhile a step is drawn through `RoutePath.Nodes(step)`; the job queues a draw every fourth step while the map is shown and one when it ends. The bow is drawn only when `Points` returns false. `P.Run` writes its heap size back before each yield, so a search left by a cancelled job carries on correctly.
- `RP.Refresh` queues the draw (`V.QueueDraw`, once per frame). A draw hides only the lines and markers past the ones it used, and with the map closed it hides the shown ones once and touches nothing after. A zoom calls `OnCanvasScaleChanged` on every frame of its animation: that hook goes to `V.QueueSettled`, which draws once 0.15 s after the last scale change. Tests: `routedraw_test.lua`, `routejobs_test.lua`.
- `ns.RoutePath` (`P`, pure, TOC after `RouteCities.lua`) finds the line from the step's `path` (`{ wx, wy, zones, ground, link }` per vertex, built by `G.Steps` in `RouteSearch.lua`, saved by `RouteState.lua`):
  - a `link` piece is straight;
  - two points of one city are searched over both layers of the city grid, staged in `RoutePathCity.lua` (TOC after `RoutePath.lua`): `P.CityBegin(city, a, b)` -> true for one cell, false, or a job; `P.CityRun(job, slice)` -> the points, false, or nil while not done; `P.City` runs one to the end. `Build` leaves the job in `points.jobs[index]` and `Refine` runs it within the call's `P.FINE` cells, so no call searches a whole city line. A search row holds the layer as a multiple of `P.LAYER` 4096; a linked step costs its length, a closed one `P.WALL` 30 times that unless `sheer`; a lift of `grid.lifts` is one straight piece at its yards; a line over `P.OVER` 1.3 times the priced walk plus 30 yards is dropped;
  - two `ground` points are searched by `P.Ground` over the terrain region grid: water `P.SWIM` 1.48, off the region `P.OFF` 8. With a road cell within `P.ROADS` 8 cells of the two points' box, a road cell costs `P.ROAD` 0.6 with the estimate scaled alike, road steps form a grade of their own that is pulled straight only on or beside road cells, and the plain search runs when that one finds nothing. A* uses `P.WEIGHT` 1.25 and `P.BUDGET` 3000 settled cells a piece (over it the piece stays straight, `rough`), then pulls the line straight within runs of one grade.
- `P.Begin`, `P.Run(search, slice)` and `P.Pull` are the shared resumable A* and the straightening.
- The first build is the coarse line (`points.coarse`, `points.ground[index]` = the terrain). Each later `P.Points(step, true)` searches the pieces that leave walkable ground again on the 8.33-yard mask (`RN.Open`) for about `P.FINE` 600 settled cells a call, inside the piece's box plus `P.MARGIN` 6 cells.
- Results are kept per step table in a weak table, so a replan needs no clearing.
- Roads are for the drawn line only: no pricing file reads the road list, which `routepath_test.lua` scans for.

Tests: `routepath_test.lua` (real data) and `routedraw_test.lua`; more in docs/terrain-routing.md, Drawn paths.

### Route page

`ns.RoutePage.HubSection` = `{ id = "route", group = "go", order = 20, title = "Route", icon = "hubRoute", build, show, count, refresh }`. The page is a Board page with a title band and three panels that keep their slots in every state.

Drawing:

- `count` (= `RoutePage.Count`, also the Turn-in Route's helper state) is "N stops" ("1 stop") while `RP.LegCount() > 0`, else nil.
- `show` and `refresh` are one `Draw`; each panel's fill runs under its own `Hub.Call`, so one panel's error leaves the others drawn. `show` redraws from current state and keeps the scroll.
- `RoutePage.Update()` draws a visible page at once inside `Hub.Pass` and marks it `Hub.Drawn("route")`, so a hub refresh queued before it does not draw it again. Page clicks (rows, the Next stop tools, Refresh, a plan's `done`, the Add panel's switch) call it, while `RP.Render` only calls `ns.Hub.Refresh()`, so a route change draws the page once.
- Counts are read once per draw: `RouteMix.Count(key)` memoised as `route.count.<key>`, and without a route `Src.Preview(key)` (memoised as `route.preview.<key>`) only for the plan keys, at most `Mix.STOP_CAP` rows.
- `books-here` and `books-all` register `count` (the stops `collect` would return, from cached states only). Books here and All books are not double-counted.

Band (`page.band`, `UI.TitleBand`, title always "Route"):

- Summary with a route: "Stop <index> of <total>" + "about <UI.Minutes> left" ("paused" while paused, else `RR.Count`); finished: "Route complete"; else "No route yet" + "needs Questie" (`RP.Ready()` false), "N stops ready from M sources" or "nothing ready".
- One action without a route, `band.plan`: the 96 px "Plan route" stretch button, hidden at build. It plans `RoutePage.ReadyKeys` (enabled sources with a count above 0, `books-all` skipped while `books-here` has a count above 0; the band's ready count uses the same keys) through `RP.AddSources(keys, done)`. Inactive with "Needs Questie." (`RP.Ready()` false) or "Nothing ready to route.". Tooltip gold "Plan route", grey the reason or "Orders these stops from where you stand.", plus "Runs after combat." when active in combat.
- The band has no help line (`band.help` is gone): the skip hint is the Stops footer, the planning hints are the Start card's note and the Plan route tooltip.

Panels (`page.panels`, by `gridName`):

| `gridName` | Slot | Title | Filled by |
|---|---|---|---|
| `current` | `{ 0, 8, 0, 4 }` | "Next stop" ("Start" without a route) | `ns.RouteCurrentStop` |
| `add` | `{ 0, 8, 4, 2 }` | "Add to route" | `ns.RouteSourcesPanel.Fill` (ctx `lines`, `counts`, `active`, `legs`, `message`, `redraw = RoutePage.Update`) |
| `stops` | `{ 8, 4, 0, 6 }` | "Stops" (scroll and footer) | `ns.RouteStopsPanel.Fill` |

#### Next stop and Start card

The `current` panel (plain, body 500x246) is a card of two columns that both start at body y 0.

- `ns.RouteCurrentStop.Fill(panel, view)` ("Next stop"; falls back to Start when `view.blocks` has no open stop) and `FillStart(panel, view)` (= `ns.RouteStart.Fill`, "Start") set the title, clear count and note, and stack through `panel:Stack`.
- `Cur.Parts(panel)` makes the parts once (`panel.banner`, `panel.cols`, `panel.head` = `cols.left.head`, `panel.factPool`) and the header tools: `skip` (rightmost; gold "Skip this stop", grey the NPC; `RP.SkipLeg(leg)`) and `pin` (`mapPin`; gold "Point the <arrowName> arrow here" or "Set the map waypoint here", grey "Follow the remaining route steps to <NPC>."; `RP.PointAt(leg)`; hidden while paused and without a guidance provider). Both are hidden on Start. `Cur.Retip(panel)` re-shows a hovered tool's tooltip after a redraw and drops it when the tool hides.
- `Cur.Stack(panel, banner)` stacks the 20 px warn banner `view.banner` (only while paused, full width) and `panel.cols`, sized to the rest of `BodyHeight()`, so the card always fills the body (246, or 222 under the banner).

Columns (`ns.RouteStopColumns`, `Cols`):

- `Cols.Columns(parent)` -> `cols` with `left` (inset `LABEL_X - INSET`) and `right` (inset 0), each `floor((BodyWidth() - GUTTER) / 2)` wide and `GUTTER` apart, laid out again by `cols:SetRowWidth(w)`.
- `col:Fill(sections)`: a section is `{ head = spec }`, `{ label, lines }` or `{ frames }`; `GROUP_GAP` between sections, `ROW_GAP` between lines; `col.used` is the height used.
- `col.head` (`Cols.HEAD_H` 36): `name` in `heading` white, `line2` body with `main` white and `rest` grey after `UI.Style.SEP` (`head.plain` the uncoded text); no icon, bar or rule. With `note`, a wrapped body grey text of up to four lines under it. A plain tooltip of its cut parts.
- `col.labels`: `small` grey, `Cols.LABEL_H` 14.
- `col.lines`, the one line part, 16 px: a 14 px icon (a `UI.Textures` name, a file id cropped, or `done` for the done check; `dim` draws it at `UI.IDLE_ALPHA`), body text white or `grey`, or `small` grey, and a right-aligned `value` (green with `valueGreen`, else white). Hover: `UI.ShowItemTooltip` with the cut name as extra when the spec has `item`, else its `moreTip` or `tip` lines, else the plain cut text `long`.
- `Cols.Room(height, used)` -> line slots. `Cols.Fold(entries, room, anchor)` and `Cols.Folded(label, entries, room, anchor)`: when entries exceed the room one slot becomes "+N more" (`small` grey, data tooltip: the gold label and one white line per hidden entry). The shown entries are the first entry not before `anchor` and what follows, then the entries before it; "+N more" sits first when every hidden entry comes before the shown ones, else last.

Next stop:

- Left: the head (NPC, "<zone>" + "<n quests>" + "<m min>" from `UI.Minutes(max(1, ceil(leg.time / 60)))`, minutes omitted without a time), then "Getting there": the leg's steps (`RR.StepText`, "Fly to"/"Sail to" with a "From <place>" tooltip; a passed step grey with the done check at `UI.IDLE_ALPHA`; anchor = the first step not passed), folded into the room the tail leaves, then the stop hint (`info` icon) when set and "Go to <NPC>" (`mapPin`), always. 9 line slots, 8 while paused.
- Right (`Cur.Right`, also the item info refill): "At this stop" with "<verb>: <quest>" lines and the source's stop icon (tooltip gold the full line, white "<verb> at <NPC>"), then, only with items, "Items": `ns.RouteStopItems.Lines(Items.Of(stop))`, each with the item's icon (`C_Item.GetItemIconByID`, `questItem` without an id, never `itemUnknown`), the name ("Item <id>" until the client knows it) and "have/need" (green once have >= need). Quests and items share the slots (11 without items, 10 with; one less while paused), quests first, items keeping at least `ITEM_MIN` 3, each list folded by itself.

`ns.RouteStopItems`: `Of(stop)` gives Rep hand-ins from `ns.CharData("repTracker").routed[questId].items` (bag count, name from `C_Item.GetItemNameByID`) and quest-log turn-ins from `QIC.Objectives` (no id; name without its "n/m"), plus each `QIC.Extra` item of a quest in the log that the log does not already name (id, bag count, declared need); `CountText`; `Lines(items)` -> line specs and the id set; `Watch(frame, refill)` listens to `GET_ITEM_INFO_RECEIVED` while the frame shows and refills once per frame for an id in `frame.itemIds`, hidden ones included. It has no Rep Finder dependency and draws no tiles.

Start (no route, or finished):

- Left: the head with `GetSubZoneText()` else `GetZoneText()`, "<zone> SEP <continent>" (the zone left out when it is the name, the continent from `ns.RouteTravel.PlayerContinent()`), and the note: `view.message.text` when finished, else `Mix.LastMessage()`, else "Plan route orders these stops from where you stand." or, while `RP.Ready()` is false, "Planning a route needs Questie.".
- Right: the `UI.FactLine`s of `panel.facts` (pooled in `panel.factPool`, parented to the right column, so values sit next to labels): "Guidance" ("<arrowName> arrow and marks", "<arrowName> arrow", the provider label, or "Map only"), "Waypoints" ("Add to KLH's"/"Replace KLH's", only with a `marks` provider), "Fly to next stop", "Hearthstone", "Mage teleports" (On/Off from the settings `autoFly`, `useHearth`, `useTeleports`). There is no "Stop cap" or "Last plan" fact.

Test: `route_current_stop_test.lua` on `route_page_fixture.lua` (`fx.place`, `fx.items`, `fx.objectives`, `fx.routed`, `fx.Paused`, `fx.Finished`).

#### Add to route panel

`ns.RouteSourcesPanel.Fill(panel, ctx)` fills the plain `UI.Panel`. `ctx = { lines (RoutePage.Lines()), counts (Mix.Count by key), active (a route runs), legs (RP.LegCount()), message (the AddSources done callback), redraw (the page's redraw, called after a switch; Fill asserts it) }`. It returns the `Stack` height (six 26 px rows in two columns = 86).

- Title "Add to route" in every state. The two books lines read "Books here" and "All books" (scope line "On this continent." / "On every continent." in their tooltips).
- Count: no route "N of M on" (enabled lines); route running "+N new" (the largest count per `dedup` group, summed over enabled lines), "nothing new", "" while every count is unknown, "full" at `STOP_CAP`.
- Rows (`panel.sourceRows`, pooled by line index, `UI.TwoLineRow` with `toolSlots = 2`; tools read `row.src` at click time):
  - icon: the source's own at 16 px, `spec.rowIcon`, else `spec.stopIcon`, else `questActive` (quests `questActive`, writs `hubWrits`, repgivers `questAvailable`, repitems `hubReputation`, books `loreBook`), never the done check;
  - value: only "+N" (green, grey at the cap or while blocked); no value for zero, unloaded and off;
  - note: "off" (first), else "N in route" (stops of its dedup group, `Mix.RoutedStops(key)`: stops not done with a quest of the group; an unkeyed stop counts for no source), else "not loaded";
  - a row with nothing to add is dimmed (`SetDim`) and has a data tooltip (gold title, white reason "Nothing new to add.", "Not loaded yet." or "Switched off.", grey scope), as do the books rows ("N new stops").
- Tools:
  - `switchTool`, rightmost and always shown (`toggleOn` at alpha 1, `toggleOff` at `UI.IDLE_ALPHA`, plain white, never accent-tinted; gold "Switch on/off <title>", grey state, "Its stops stay until you refresh." while the route holds them);
  - `addTool` in the second slot (`add`; gold "Add <title>", grey "N new stop(s)", scope, "<free> of 25 stop slots free" with a route, "N will be left out." when the count exceeds the free slots, "Runs after combat." only while active). Shown only while the row has "+N" and a free slot, hidden otherwise (its slot stays reserved, so the values form one column), except on Rep givers, where it stays shown while the faction picker exists, since that is where factions are chosen.
- A tool hidden under the mouse drops its hover and tooltip; row, tool and the hovered tooltips follow a redraw.

Test: `route_sources_panel_test.lua`.

#### Stops panel and stop rows

`ns.RouteStopsPanel.Fill` fills the `stops` panel.

- Count `p.total` and note "N done" (`p.done`, also after a reload that lost the done legs; hidden while nothing is done) with a route; else "N ready" and "not planned yet".
- Rows merge `view.doneBlocks` and `view.blocks` by leg number, then the previews.
- Tools, shown only with a route: `stopTool` (`RP.ConfirmStop`; icon `stopSquare`, `Media/stop-square.png`, a filled square, since the watcher's X reads as "close" on a page; gold "Stop the route", grey "Removes its N stops. Asks first.") and `refreshTool` (`RP.RefreshRoute`, tooltip the route's `refreshTip`).
- Footer with a route: "25-stop limit" + "N stops left out" in warn while `RouteMix.LeftOut() > 0`, else "N flights" + "N boats" (the band owns the time left), else "Right-click a stop to skip it.". Without a route: the planner's reason while `RP.Ready()` is false ("Needs Questie."), "25-stop limit" + "N will be left out" in warn while more than 25 are ready, "Plan route puts these in order." or "Switch on a source or finish a quest.".
- No rows: `SetEmpty` "Nothing to route yet." ("N stops ready." when some are ready but unlisted).

`ns.RouteStopRow(parent, handlers)` (walk kind `routeStopRow`), 36 px:

- `row:Set({ number | done | preview, icon?, title, detail, value, valueColor?, selected, tooltip, leg })` redraws every field; omitted ones clear.
- Number slot (18 px at x 6): a grey digit, white on the selected (arrowed) stop; the done check at `SMALL_ICON` with `row.content` at `UI.IDLE_ALPHA` and no click; empty for a preview, also no click.
- The source stop icon only when given: the panel passes it on a mixed route (more than one source key among the stops), or for previews with more than one plan key. Without it title and line 2 start at x 26, with it at 44.
- NPC in body, line 2 small grey ("<zone>" + `UI.Style.SEP` + "N quests"), value right-aligned 6 px from the edge on line 1 (the leg's `time` through `UI.Minutes`, grey); the title ends 8 px before the value, line 2 runs to the edge less 6 px.
- Manual `UI.HoverWash` (hover only). The arrowed row (`row.arrowed`, never `selected`, which the design walk reads as a selection fill) has the 2 px accent bar `row.bar` and no fill.
- `SetRowWidth(w)`. The tooltip (lines or a function) is re-shown by `Set` and `SetRowWidth` while hovered; without one, the cut title and line 2 show in full (also on done and preview rows). An open row's tooltip is `RR.Tooltip` with a gold first line and the row's line 2 as its second; a done row's is the gold name, white line 2 and grey "Done."; a preview's the same with "Not planned yet.".
- Click = `RP.PointAt(leg)`, right-click = `RP.SkipLeg(leg)`; Ctrl+click points like a click.

### Leg times and progress

A leg's `time` is its planned seconds (`TV.Plan` legs carry it, from `searches[a].dist`). `RP.Start` copies each planned leg's `time` and `RP.Restore` reads it back, both only when `ns.Plain.Number` gives a finite number >= 0; a leg time above 1e7 is dropped. `St.Save` writes it. A legacy saved leg has none; there is no schema step, since it is an optional field in `ns.CharData("turnInRoute").route`.

`RP.Progress()` (`RouteProgress.lua`, memoised under `Hub.Memo("route.progress")`) is nil without legs, else:

| Field | Meaning |
|---|---|
| `total` | the highest `leg.number`, at least `#legs` |
| `left` | legs not done |
| `done` | `total - left` |
| `seconds` | sum of `leg.time` over open legs; nil when one lacks a time |
| `allSeconds` | sum over every held leg; nil when one lacks a time |
| `flights`, `boats` | steps of that kind not `passed` in legs not done |
| `current` | `W.ArrowLeg()` when that leg is not done, else the first leg not done |
| `index` | `current.number` |

- A restored route keeps its original numbers; a replan through `RP.Start` (Refresh, an add) renumbers legs from 1 and drops done history.
- After a reload `p.done` can exceed `#view.doneBlocks`, since done legs are not saved; `allSeconds` covers held legs only.
- Minutes shown are at least 1.
- `RP.HubCell()` is the hub's "Route stop" cell: "<index> of <total>", a bar done/total, "<m> min left", "<h>h <mm>m left" or "<left> stops left", "Next: <NPC>"; without a route "No route" in grey, line 2 "Plan one on Route", and `RouteMix.LastMessage()` as the cell `tip`.

Test: `route_time_test.lua`.

### Source options

A source is registered with `RP.RegisterSource(key, spec)`; `ns.RouteSources` (`Src`) keeps it through `Register`. Besides `title`, `order` and `collect`, `spec` may carry the fields below; `refresh` is kept only when `true`, `dedup` only as a string.

- `hidden`: the source is left out of `RP.Sources()` and so of the turn-in menu; a feature plans it itself.
- `noun`: `{ singular, plural }` for counts in messages (default turn-in, turn-ins; a route with more than one source counts "stop", "stops").
- `empty`: the text when nothing is left to route (default "Nothing to turn in.").
- `done(questId)`: tells whether a stop's quest is finished. Restore and the sweep (`RP.SweepDone`, on `QUEST_ACCEPTED`, `QUEST_TURNED_IN`, `QUEST_REMOVED` and `BAG_UPDATE_DELAYED`) judge each quest by its own source's `done` (`RouteMix.IsDone`); a `done` that errors counts as not done and is reported once per key. A quest without a source key (an old save) is done only when every key of the route says so, a source without `done` by `C_QuestLog.IsQuestFlaggedCompleted`.
- `questLog = false`: a quest turn-in or removal event does not drop the stop at once; only the sweep does. `writs`, `repgivers` and `repitems` set it, so a stop stays while more can be handed in. `Mix.QuestLogDriven(stop, k, keys)` decides: an unkeyed quest is never removed by the event while any route key has `questLog == false`.
- `count()`: how many stops the source would add now (stops already on the route are left out through `Mix.Routed` and `Mix.NewStops`), read under `xpcall` by `RouteMix.Count`; nil when unknown, not loaded, switched off or erroring. It must not start the Rep Finder index or call Questie.
- `ended()`: called when the route ends (Stop, finish, last stop skipped; not on a replacement; also when a restore keeps no stop). `repgivers` forgets its chosen factions there.
- `preview(limit)`: at most `limit` rows `{ name, detail, icon? }` of the stops a plan would add, from cached data only (never Questie or the Rep Finder index; nil = unknown), routed stops left out; for the no-route page. `Src.Preview(key, limit)` calls it under `xpcall` and returns nil for an unregistered, previewless or switched-off source or a failing call (reported once per key). `Src.NewRows(key, stops, limit, detail)` builds a source's rows from its stops that still have an unrouted quest (`detail(stop, fresh)` is line 2, `fresh` = that stop's unrouted quest ids, never the routed ones). A nil `limit` means no limit, here and in `Src.Preview`. A source's `count` is the number of stops its `preview(nil)` lists (pinned by `hub_cheap_test.lua` and `route_preview_test.lua`; a book with no known zone reads "Unknown zone"); `hub_cheap_test.lua` walks every registered `preview` with Questie and the index poisoned.
- `rowIcon`: the source's identity icon on the Route page's Add rows (default the `stopIcon`).
- `hint()`: grey text for the Route page when `count` is 0.
- `dedup`: a group name (default the source's key). A quest id already routed by a source of the same group is not added again; `books-here` and `books-all` share `books`.
- `refresh = true`: Refresh replans the route's keys through `RP.PlanSources` when every key has it. Any other route uses the turn-in refresh.
- `collect` may return `nil, reason, kept` for "not loaded yet" (the key goes to `failedKeys`, the sixth value of `Src.Collect`, with the reasons seventh) (`reason` for an add of a key not yet on the route, `kept` for a Refresh or an add of a key already on the route, "<title> are not loaded yet; their stops stay."): the key counts as failed, its stops stay in the route, no error is raised and the plan message adds the reason. A throw is reported to the error handler and the message says "Couldn't read quests from <title>.".
- `verb` (default "Turn in"), `windowTitle` (default "Quest Route", set through `w:SetTitle`), `refreshTip` (default "Route your turn-ins again."), `finishedText` (default "Refresh routes your next turn-ins.") and `stopIcon` (a `UI.Textures` name, default `questActive`, drawn before each stop at `UI.Textures.DrawDims(name, 16)`; the book sources use `loreBook`): the words the route window reads through `ctx.words`. `ns.RouteSources.Words(keys)` chooses every word in one place: a route with one source takes that source's words, each falling back to its default; a route with several sources uses the defaults, except the noun ("stop", "stops") and `refreshTip` ("Route your stops again.").

`Src.Collect` tags every quest with its source in `stop.sourceKeys` (parallel to `questIds`; a stop with any unkeyed quest has none), skips off sources and returns their titles as the fifth value; `Src.Merge` lists a quest id once per merged stop, the first source winning. `PlanSources(keys, settings, done, getSettings, opts)` plans synchronously (`TV.Plan`) and the planner always routes itself: there is no planning hand-off, pending plan or cancellation.

A stop may also carry `zone` and `hint`, which the route list shows. Each quest of a stop carries its source key in `stop.sourceKeys`, and the window and page take the verb in the leg tooltip and the stop icon from that source (`ctx.sourceOf`), so one route can show "Turn in", "Pick up" and "Hand in" lines side by side.

### Mixed routes

Every plan action adds: the map button (`T.Plan`; with no keys it plans `quests`, `writs` and the keys already on the route, never the rep sources), the Route page's Add, Library Books' Route and the Rep Finder's givers button all call `RP.AddSources`. Adds queued before the planner runs (under `UI.Defer("KLH_RouteAdd")`, so a click in combat plans after combat) are unioned into one plan and print one message. An add replans the remaining stops plus the new ones from the player's position (`Mix.Join`), drops a quest id already routed by the same `dedup` group and, when nothing new is routable, leaves the route alone ("Nothing new to add to the route."; when the kept stops equal the running ones, "The route is unchanged."). Only Refresh (and a route saved without source keys, through `T.Replan`) replans from scratch. A failing add or `RP.Start` leaves the old route, or ends it cleanly when it was half rebuilt.

- **Cap**: `Mix.STOP_CAP` is 25 legs. `Mix.Cap(plan)` keeps the first 25, records the rest as `leftOut` (saved in `ns.CharData("turnInRoute").leftOut`, cleared when the route ends) and sets the total to the kept legs' `time`. The message says "N stops left out.", the strip and the Route page show it, and while any are left out an add collects the whole key union again so the cut stops are candidates.
- **Switch**: `Mix.Enabled(key)` and `Mix.SetEnabled(key, on)`, per character (`sourcesOff`). `Collect` skips an off source; the message names it ("Switched off: <title>."; "left out" means only the 25-stop cap). Its stops stay until Refresh. The Library Books Route button and menu entries are inactive with "Books are switched off on the Route page." while their keys are off.
- **Carry**: a source that failed to read or is not loaded keeps its stops through an add or Refresh (`Mix.Carry`); a source that just collected fine does not, whatever its `count` reads. While stops are left out, an add collects the whole key union again and also carries the stops of a switched-off source.
- **Sweep**: `Mix.Sweep(legs)` removes each keyed quest whose own source's `done` is true; the same check (`Mix.IsDone`) runs on restore, where `quests` does not judge a quest by its absence from an empty quest log (a slow login): only a flagged-completed quest goes (`Mix.Restoring`). A saved `sourceKeys` of the wrong length is dropped; a saved stop without keys takes the route's key when there is exactly one.
- `Mix.Batch` and `Mix.Memo` read the bags once per sweep, count and restore; `Mix.Guard` reports an error through `geterrorhandler()` instead of raising it, and runs in a coroutine of its own, so an `ns.Async.Yield` under it never reaches a surrounding job across its `xpcall`.
- **Messages**: `Mix.SetMessage` and `Mix.LastMessage` keep the last plan result, set by `Src.PlanSources` for every caller and cleared when the route ends. `Mix.LeftOut()` reads `leftOut` (0 when nil), `Mix.SetLeftOut` saves it.
- **Add internals**: `Mix.Add(keys, done)` is `RP.AddSources`; it plans with `PlanSources(..., { add = true })`. `Join` and `Gather` build the replan, `Unique` dedups the recollected union per `dedup` group, and the no-news message mentions unknown-location quests. `Mix.Cap` also sets `plan.leftOutQuests` and lowers `routed`. A plan whose kept (quest, source) set equals the running route's remaining set does not restart it (`SameRoute`); the new keys are still recorded and saved, and the message is "The route is unchanged." plus the left-out count. Each caller's `done(message, started, quiet)` runs under `Guard` and only the last one is not quiet, so one flush prints one message. A throwing `RP.Start` restores the old meta keys, and when it disturbed the legs (`Snapshot`/`Intact`) the old route is ended with `RP.Abort` ("The old route was stopped."). Re-adding a source offers its stops again, including ones the user dropped; a replan recomputes transit steps and the arrow from the current position. Refresh passes `{ carry = true }`; off sources are named in the message comma-separated (" Switched off: <source>.").
- **Planning job**: every plan action plans through `Src.Queue(fn)`, the one `ns.Async` job `KLH_RoutePlan`: `Mix.Add` (after its `UI.Defer("KLH_RouteAdd")`), `RP.RefreshRoute` and `T.Replan`. A plan asked for while one runs waits and runs after it, in order; `Mix.Add` calls asked for before their plan starts join its key union. The plan's yields come from the travel graph (`G.Dijkstra`, `GroundEdges`, `FlightTimes`, `RT.Bind`, the fine search and the `Exact` order), so a plan spreads at about 4 ms a frame. `Src.Collect` calls each `collect` through `ns.Async.Try`, never `pcall`, so a collect may yield too. While a plan is queued or running `Src.Planning()` is true: the strip shows the banner `RR.PLANNING`, an empty route says it, and the Route page's band reads "Planning route" (or "planning" beside the stop) with Plan route waiting. Stop (`RP.Abort`, `ClearRoute`) calls `Mix.CancelAdd`, which drops the queued keys and cancels the job, so a stopped route is not replanned. `RP.Seen()` counts the sweep events (`QUEST_TURNED_IN`, `QUEST_REMOVED`, `QUEST_ACCEPTED`, `BAG_UPDATE_DELAYED`); when one fired while a plan ran, `PlanSources` sweeps the new route right after `RP.Start`. Test: `routejobs_test.lua`; `routeplan_pin_test.lua` pins plans and map paths, run plain and inside a yielding job.
- **Done checks**: `RP.StopDone(questId, key?)` and `RP.StopDoneMany(ids, key)` refresh once. `RP.SweepDone()` runs one `C_Timer.After(0)` per frame on its four events, only while a route is active. `Mix.IsDone(stop, k, savedKeys)` is the one per-quest check, also used by `RP.Restore` through `RP.RestoreKeep(questIds, isDone(id, k))`; `CleanSaved` drops a saved `sourceKeys` of the wrong length. With no keys at all a quest is judged by `C_QuestLog.IsQuestFlaggedCompleted` alone.

Tests: `routemix_test.lua`, `routeadd_test.lua`, `routesweep_test.lua`.

### Library Books sources

`Features/Books/Route.lua` registers `books-here` and `books-all` (`hidden`, `refresh`, verb "Pick up", window title "Book Route", noun book or books; empty "Every book is found." for `books-all` and "No books left to find on this continent. Route all continents for the rest." for `books-here`). `collect` calls `BooksLogic.RouteStops` for the continent or all continents; `done` is true for a book that is handed in, in the log or in the bags, and `count` is the number of stops `collect` would return (from the cached states, 0 without a continent). Both sources share `dedup = "books"`. The Books page adds them with `RP.AddSources` through `B.Plan`. Found books leave any route, mixed or not, through the planner's sweep; the Books feature no longer syncs the route itself. See [Library Books](<Library Books.md>).

### Options (`TurnInRoute` feature)

Defaults `useHearth = false`, `useTeleports = false`, `waypoints = "add"`, `autoFly = true`, `terrainPaths = true`, `stripStops = 4` ("Stops in the route window", a slider from 1 to 8: the Quest Route window lists the current stop in full, the following stops as one line each and, from 3 up, the last finished stop greyed out first; with none finished another following stop takes its place) ("Follow walkable terrain"; off plans walks with the zone gates only). Options on the Route settings page: Use Hearthstone, Use Mage Teleports, Fly to the next stop (`autoFly`) and Follow walkable terrain, under one grey line naming the waypoint tool in use ("Waypoints: TomTom. Change it under General."). The `waypoints` setting keeps its key, but its control, "Route Waypoints" (add to or replace KLH's own waypoints; replace never removes another addon's; disabled with the provider's reason when the resolved provider has no `marks`), is on the General page under Waypoints: it is the Guidance feature's `routeMarks` option with `arg = { feature = "TurnInRoute", key = "waypoints" }`, so it stores into `features.TurnInRoute.waypoints`; its values are "Add to KLH's waypoints" and "Replace KLH's waypoints", and its description is `Wp.ManyMarksReason()` while it is disabled. `terrainPaths` is described under Walkable terrain.

### Travel times for other features

`RP.TravelTimes(points, opts)` (`RouteTravel.lua`) returns the travel time from the player to each `{ mapID, x, y }` point over the same travel graph, or nil without HereBeDragons or a player position. The Rep Finder uses it to time quest givers and drop NPCs with the Turn-in Route's hearth and teleport settings. It runs inside the Rep Finder's `ns.Async` build job, so its loops (`G.GroundEdges`, `G.FlightTimes`, `G.Dijkstra`, `RT.Bind`, the terrain near search) call `ns.Async.Yield()`, which does nothing for the synchronous route plan; nothing on that path may run inside `pcall`. Offline, 1000 givers with terrain paths take about 440 ms in total and at most about 4.3 ms per frame as a job.

## Dependencies

- Internal: `ns.RouteGraph`, `ns.RouteView`, `ns.RouteWaypoints`, `ns.RouteWindow`, `ns.RouteRows`, `ns.UI`, `ns.GetSettings`, `ns.WritState.BagCounts` (optional), `ns.Data.Writs`, `ns.Teleports`.
- External: Questie (`QuestieDB`, `ZoneDB`, `DistanceUtils`, `HBD`), Krowi_WorldMapButtons-1.4, a waypoint provider through `ns.Waypoints` (TomTom, Shortest Path Forever, the game waypoint or EllesmereUI's arrow, all optional), RestedXP (paused through `SlashCmdList.ACECONSOLE_RXP`), WoW map, taxi, quest, item, spell book APIs.

## Testing

- `routerows_test.lua`: pure route view model and states.
- `routewindow_test.lua`: Quest Route strip rendering, the title button and drag, the footer count fallbacks and the scroll reset for message states.
- `routemix_test.lua`: `Count`, `Enabled`, `Cap`, `LeftOut`, `Join`, `Carry`, `Batch`, `Guard`.
- `routeadd_test.lua`: additive planning: adds keep the route, dedup, the 25-stop cap and left-out stops, no-news adds, failing adds, Refresh on a mixed route, off sources in the message.
- `routesweep_test.lua`: the per-source sweep, restore by source, writs kept while more can be handed in, saved key repair.
- `route_board_test.lua` and `route_board_flow_test.lua` (redraw count, selection, pool, hint and panel errors, reloaded, books rule, line 2 widths), helpers in `route_board_kit.lua`, on `route_page_fixture.lua`: a stubbed planner with the real `RouteStop.lua`; `Build({ state, realWidths })` with the states of `route_board_states.lua` (none, typical, full, one, paused, finished, off, notReady, combat, mixed (25 legs, 2 done), untimed, long (the longest footer and a long zone), capOne, reloaded (legs 3 to 9 held; a state's `first` numbers its legs)); `fx.SetState`, `fx.calls.count`/`fx.calls.preview`, `fx.popups`. `route_current_stop_test.lua`, `route_sources_panel_test.lua` and `route_stoprow_test.lua` cover the components; `route_page_real_test.lua` runs the page on the real planner.
- `route_board_guards.lua`, run from `hub_pages_guards.lua`: the design walk with `done:routeStopRow.doneIcon` in the meaning list; tooltip shapes (plain allowlist `head`, `lines[]`, `factPool[]`; item tooltip allowlist `lines[]`; allowlists match the walk label, not the kind); layout: `G.Judge`, `PanelProblems`, the band (`BandProblems` over `band:Actions()`), Plan route shown only without a route, no cut stop line 2 at real widths in typical, full, long and reloaded, at most 80 px blank under the last row in typical and full (the card is measured by its columns frame, which fills the body; `BLANK_EXEMPT` lists `one: stops`, a one-stop route's short list), no cut text at real widths without a tooltip giving it in full, every panel bottom on one line, each state on a fresh build and after a transition.
- `route_stop_confirm_test.lua`: the stop confirmation and its serial. `route_time_test.lua`: leg times and `RP.Progress()`. `route_preview_test.lua`: previews and counts. `routeautofly_test.lua`: auto-fly.
- `repfinder_route_test.lua`, `repfinder_givers_button_test.lua`: the `repgivers` source, and that the faction page has no givers button. `reptracker_route_test.lua`: the `repitems` source.
- `routesplit_test.lua`: split planner module wiring.
- `routefiles.lua`: shared route file list for tests.
- `routegraph_test.lua`: `FlightTimes`, `FlightHops`, `DockRides`, `GroundEdges` (with gates), `Dijkstra` (free vertices are no walk hubs; both arrival states), `KeyCosts`, `Steps`, `ShortestPath`, `PathCost`, `Reverse`, and `#ns.Transports == 13`.
- `routeopts_test.lua`: `G.Shortcuts` for hearth and teleports, `#ns.Teleports == 6`.
- `teleports_test.lua`: spell IDs, sides, continents and coordinate bounds of `Data/Teleports.lua`.
- `routeplanner_test.lua`: `MergeStops`, `RegisterSource`, `Sources`, `Collect`, `WaypointSteps`, `Start`, `RestoreKeep`.
- `routedraw_test.lua`: a ground step is a joined solid bow from stop to stop that bulges 10% at its middle, its end converted with the end's instance; a boat step is dotted; a flight becomes evenly spaced dots no longer than the dot length, covering about 4 of every 9 units of the path, and no dot cuts across a bend; a flight mostly off the canvas makes only the dots inside the margin, evenly spaced across the skipped part; layers are raised on a map change or show, not on a redraw or zoom; the fallback conversion drops points of another instance; markers keep their screen size and offsets at canvas scales 2 and 0.5. A walk with a known path is drawn point to point, one nothing is known about keeps the bow, a step not built in time is drawn through its nodes and drawn again, and later steps are only read once the draw's time is spent. `routepath_test.lua`: the drawn paths on real data (docs/terrain-routing.md, Data test).
- `routeguide_single_test.lua`: single-target routes on the game and Shortest Path providers. `guidance_reguide_test.lua`: provider switches during a route.
- `routeevents_fixture.lua` (shared stubs and TomTom fake) with `routepause_test.lua` (instance pause, Dire Maul entrances), `routemarks_test.lua` (TomTom callbacks, one waypoint per transit step, the arrow, partial turn-ins, removed legs, reload burst) and `routetaxi_test.lua` (taxi and mount speed, guarded and saved entrance routes, auto-fly): `RoutePlanner` with the real `RouteDraw` and `RouteWaypoints`.
- `routequestie_test.lua`: `TurnInRoute` with and without a complete Questie API (`T.MissingQuestieApi`).
- `routewiring_fixture.lua` with `routerestore_test.lua` (save, restore, legacy saves, `RestoreKeep`), `routewiring_test.lua` (continent, instance and plan wiring, hearth and cooldown rules) and `routeoptions_wiring_test.lua` (options, auto-fly, the Shortest Path refusal): the game API and HereBeDragons stubbed. `routefinal_test.lua`: Plan all keys, `ended`, the empty-log restore, carry, wording and counts; `route_page_real_test.lua`: the Route page on the real planner (Add, Refresh, skip, the cap).
- `routezones_test.lua`: `RZ.ZoneOf`, `RZ.Gated`, `RZ.GateVertices`.
- `routeterrain_test.lua`: `ns.RouteTerrain` on a small synthetic terrain: lookup and snap, open and blocked portals, the gate range, ground without a zone, the link, gate binding, no walk through a stop, node distances, `Bind`, and the edges and steps through `G.GroundEdges` with `RT.Walk`.
- `routeterrain_plan_test.lua`: `TV.Plan` on the real `Data/Maps/Terrain.lua` with world coordinates (gate points from `.tools/tests/zone_rects.lua`, the zone map rectangles of wago.tools UiMapAssignment; it pins 53 open and 14 blocked portals on Kalimdor, 84 and 19 in the Eastern Kingdoms, and a taxi node walking to its region's crossings by the stored distance): the open and blocked portal counts with the real gate points (zone rectangles in `zone_rects.lua`), no open portal over 1000 yards from its gates outside the two river pairs (`river = true` in `Data/ZoneGates.lua`, every portal open) and no listed pair disconnected, the three kept gates, south Durotar to Ratchet across the river far from its bridge, a real crossing for each of the five newest gates, the Dustwallow coast to Freewind Post and Theramore to Gadgetzan along the Dustwallow path instead of around through the Barrens, Kharanos to Thelsamar through the South Gate Pass and Loch Modan to Ironforge through the pass and the gate, Un'Goro to Thousand Needles through Tanaris, the option off, on again and a continent without data, no flight to Marshal's Refuge, Darkshore to Teldrassil planned by release only, a Stormwind stop through the Stormwind gate, a stop at sea. `routezones_plan_test.lua` keeps the gate model and adds one terrain run of its Needles case.
- `routeterrain_grid_test.lua`: `ns.RouteTerrainGrid` and the rules built on it, on a small synthetic terrain: rows and the swim mask, the swum part of a line, the larger of swum line and portal surcharge in `RT.Walk`, the long-swim rule and its two exceptions, rebinding.
- `routeterrain_field_test.lua`: `ns.RouteTerrainField` on a small synthetic field (blend, wall, nearest block, the cap near a node, two stops), the format of every real field and real pins.
- `routeterrain_near_test.lua`: `ns.RouteTerrainNear` on a synthetic mask (clear line, wall with a gap, snap, another region, limit, budget, cache, wet cells), the format of every real mask row and an Orgrimmar pair through a canyon wall.
- `routecities_test.lua`: the shape of `Data/Maps/Cities.lua` (the gates first among the hubs, one walk per hub pair, never under its line or over a way through a third hub), the layered grid's format, the binding and the rule on a synthetic city with two floors, twenty pinned walks from the gates, a point on each floor of one map spot, the Undercity sewer against the lifts, four lift rides and the lift links' cost, and a plan through the Stormwind gate with and without the city data.
- `terrain_fixed_test.lua`: the fixed points of `Data/Maps/Terrain.lua` against `Data/TaxiPaths.lua` and `Data/Teleports.lua`; a mismatch names the regenerate command.
- `routeterrain_limits_test.lua`: real data: the Searing Gorge walk inside one region, Brill to the Undercity through the bound lifts, a stored swim at about 1.5 times its line, deep sea without a region, the two coast swim gates with their terrain and gates-alone times, Sentinel Hill to Darkshire not by the swim, the long Westfall swim closed, three walks across lakes priced by their swum line.
- `routeterrain_models_test.lua`: real data: the links taken from model placements (Darkwhisper Gorge caves and tunnel, the Thunder Bluff rise bridges, the North Gate Outpost tunnel), the unlinked mountain top over the Badlands and the Stranglethorn chasm bridge.
- `routeterrain_gaps_test.lua`: real data: stops off the live ground rebound within `RT.REBIND` (a book spot on a ledge and its counter-check, a point inside Blackrock Mountain; not without it, not inside a city, the Ironforge city rule), Camp Mojache on the Feralas main region, Everlook to Bluebell and Bluebell to the Hyjal Summit entrance with terrain and gates alone, the Rut'theran Village portal and Deadwind Pass bridge links, the Darkwhisper Gorge tunnel into Mount Hyjal and the ledge link between its two regions, east Feralas on the main region, a lava cell, the ledges, rims and closed pairs the one-cell step rule must not join, Faldir's Cove through its tunnel link, the closed long swims with every region still joined.
- `routezones_plan_test.lua`: `TV.Plan` on a stubbed Kalimdor: Alliance in Gadgetzan never flies to Marshal's Refuge for a Thousand Needles stop, Horde flies to Freewind Post, the vertex count with gates, no step ends at a gate, a stop with no gate data is still planned (and so is its travel time), and an Orgrimmar stop is reached through the city gates, a stop placed through its entrance takes the entrance's zone, two stops reached only by hearth and teleport (cut off from each other) are both planned, a free stop between Marshal's Refuge and the Needles does not shorten the walk to the Needles stop, `RZ.Order` with 15 keys places a stop the greedy path dead-ends on and releases only the one that fits nowhere, and with the real `Data/ZoneGates.lua` the Needles stop is planned without a release or a flight to Marshal's Refuge.
- `zonegates_data_test.lua`: the shape, pairs and connectivity of `Data/ZoneGates.lua`.
- `routeheap_test.lua`: heap `Dijkstra` and incremental `G.TwoOpt` against the old scan and full-recompute versions on 200 random inputs each.
- `turnin_test.lua`: `T.ReadyWrits`, `T.WritQuestIds`, `T.MenuItems`.
- `retaildata_test.lua`: no flight or teleport data on retail.

The map drawing and markers have no tests.

## Potential Improvements

- Time estimates for boats assume half the loop as waiting time. Real schedules are not read.
- Teleport landings are only mage city teleports. Other sources (portals, engineering items) are not modelled.
- `ns.Transports` is a static list of 13 transports and is not tied to the client build except through the generator.
