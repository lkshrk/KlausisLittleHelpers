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
- **`Features/TurnInRoute/RoutePlanner.lua`**: `ns.RoutePlanner` (`RP`), lifecycle and public API.
- **`Features/TurnInRoute/RouteTravel.lua`** (also `ContinentOf`), **`RouteState.lua`**, **`RouteSources.lua`**: `ns.RouteTravel`, `ns.RouteState`, `ns.RouteSources`.
- **`Features/TurnInRoute/RouteMix.lua`**: `ns.RouteMix` (`Mix`), loaded after `RouteSources.lua`; see Mixed routes below.
- **`Features/TurnInRoute/RouteRows.lua`**, **`RouteLeg.lua`**, **`RouteWindow.lua`**: `ns.RouteRows` builds the view model, `RouteLeg.lua` renders leg blocks, and `ns.RouteWindow` owns the strip window.
- **`Features/TurnInRoute/RoutePage.lua`**, **`RouteStopRow.lua`**: `ns.RoutePage` (the hub section, `Lines`, `Count`, `Update`) and `ns.RouteStopRow(parent, handlers)`, the 36 px stop row.
- **`Features/TurnInRoute/RouteDraw.lua`**: `ns.RouteView` (`Attach`, `Init`, `Draw`, `QueueDraw`). Ground legs are solid yellow bows (a quadratic curve bulging 10% of the leg's length to the left of the travel direction, drawn as 16 pieces; purely visual, since the game gives addons no walking path); flights (blue) and boats (teal) are dotted (4 px dot, 5 px gap, kept in screen pixels at any map zoom): flights along the real flight path from `Data/TaxiPaths.lua`, with the dot pattern carried across the path's bends so the spacing stays even, and boats straight from dock to dock. Each dotted segment is clipped to the canvas plus a 50 screen px margin (`V.Clip`), and the dot phase advances over the skipped length, so a zoomed-in map makes only the visible dots and the spacing stays even across the clip edge. Every point converts with its own instance (`GetZoneCoordinatesFromWorldInstance`; both ends of a boat or ground bow use their own), so the Azeroth world map shows both continents in place. Without that HereBeDragons function a point whose instance differs from the map's (`GetWorldCoordinatesFromZone(0.5, 0.5, mapID)`) is off the map. Lines and markers sit on two layers of the map canvas that `RaiseLayers` puts above the highest other map frame (other addons stack their pins up to level ~3000; capped at 9900) when the map ID changes or the map is shown, not on zoom redraws: lines first, the numbered markers just above. The markers are our own frames, scaled to a constant screen size, not shared map pins. A ground step whose `path` `ns.RoutePath` can turn into points is drawn as that joined line instead of the bow, in the same colour and width: `RoutePath.Points(step, build)` is asked with `build` false once a draw has spent 8 ms (`debugprofilestop`), such a step is drawn through its nodes and the draw is queued again; `false` keeps the bow.
- **`Features/TurnInRoute/RoutePath.lua`** and **`RoutePathCity.lua`**: `ns.RoutePath` (`Points`, `Nodes`, `Ground`, `Begin`, `Run`, `Pull`; `City`, `CityBegin`, `CityRun` in the second file), pure: the world points of a ground step along the way the plan priced, searched on the terrain region grid and the two-layer city grids at draw time, refined on the 8.33-yard mask over the following frames and kept per step table (docs/terrain-routing.md, Drawn paths). Where the game paints a road near the two points, road cells of the terrain's `road` list cost 0.6 times their length (`P.ROAD`), so the line follows the road; walk prices, leg times and the stop order never read that list (docs/terrain-routing.md, Roads). `G.Steps` gives each ground step its `path` and `RouteState.lua` saves it.
- **`Features/TurnInRoute/RoutePause.lua`**: `ns.RoutePause`, loaded before the planner. A stop may carry `entrance = { mapID, x, y, name, instanceID }`, visited first and passed on entering the instance whose id is `instanceID`, a `zone` the route list shows when the client lacks its map, and a `hint` text. Inside an instance the arrow pauses and the window shows the stop hint; they resume on leaving. Leaving before a stop is done re-arms its passed entrance.
- **`Features/TurnInRoute/RouteWaypoints.lua`**: `ns.RouteWaypoints` (`W`) guides through the resolved `ns.Waypoints` provider and never touches TomTom: `Guided`, `Marks`, `Guidance`, `NewRoute`, `AddLeg`, `RebuildLeg`, `RemoveLeg`, `RemoveRoute`, `ClearAll`, `ArrowTo`, `PointAt`, `FollowArrow`, `ArrowLeg`, `SetPaused`, `OnTaxiTaken`, `Reguide`. With a `marks` provider it adds one mark per unpassed transit and per stop and points the arrow at the first live one; each leg remembers its provider (`leg.provider`). **`RouteGuide.lua`**: `ns.RouteGuide` follows one target for a provider without `marks` (the leg's first unpassed transit, else the stop), shows it deferred under `KLH_RouteGuide`, advances on a transit arrival, keeps a reached stop's leg without showing it again, and treats a removed target as external until a stop is clicked. A target the provider refused is not retried on refresh, only after the leg or step changes, a stop click (`G.PointAt`), a new route or a provider change. On the game and EllesmereUI providers an arrival is reported whether `NAVIGATION_DESTINATION_REACHED` fires before or after the game clears the waypoint in the same frame.
- **`Features/TurnInRoute/TurnInRoute.lua`**: feature registration, `T.ReadyWrits`, `T.WritQuestIds`, `T.MissingQuestieApi`, `T.MenuItems`, `T.Plan` (adds), `T.Replan` (replaces; the Refresh handler of a route without source keys), and its hub entry: `section` (the Route page), `today` (one "Quest turn-ins" line: quests ready to turn in by `C_QuestLog.IsComplete`, which can differ from the planner's Questie check, with an add-to-route action; links to the Route page), `progress` (the "Route stop" cell, `RouteProgress.lua`), `helper` (stops, Plan or Abort; Open is the section; hint "Plan one on the Route page.") and `running` ("Route" with "N stops left" and the time left, links to the Route page; no pause or stop). One quest log watcher frame recounts only while the hub is shown.
- **`Data/TaxiPaths.lua`**: `ns.TaxiPaths[from][to] = { yards, stopSeconds, { x1, y1, x2, y2, ... } }` in HereBeDragons world coordinates, plus `ns.Transports`: 13 entries of `{ docks = { { instance, wx, wy, side? }, ... }, legs = { yards... }, stops = seconds }`.
- **`Features/TurnInRoute/RouteZones.lua`**: `ns.RouteZones` (`ZoneOf`, `Gated`, `GateVertices`, `AddGates`, `Release`, `Order`); see Zone gates below.
- **`Features/TurnInRoute/RouteTerrainGrid.lua`**: `ns.RouteTerrainGrid` (`Cell`, `At`, `Wet`, `Line`, `SWIM_EXTRA`, `MAX_LINES`), pure: the coarse grid and swim mask decoded row by row, and the swum part of a straight line.
- **`Features/TurnInRoute/RouteTerrainField.lua`**: `ns.RouteTerrainField` (`Reach`, `Index`, `Size`, `Apart`, `SPREAD`, `REACH`), pure: the per-node distance fields of `Data/Terrain.lua`.
- **`Features/TurnInRoute/RouteTerrainNear.lua`**: `ns.RouteTerrainNear` (`Yards`, `Begin`, `RANGE` 500, `LIMIT` 2000, `BUDGET` 6000, `REACH` 4), pure: a bounded search on the 8.33-yard mask `fine` of `Data/Terrain.lua` for two stops of one region under 500 yards apart; false for a clear line, nil when unknown or the plan's budget is spent.
- **`Features/TurnInRoute/RouteCities.lua`**: `ns.RouteCities` (`Walk`, `Yards`, `Bind`, `Spot`, `Upper`, `Cell`, `Hub`, `Between`, `City`), pure: walks inside Stormwind, Ironforge and the Undercity from the measured hub walks of `Data/Cities.lua`.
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

`TurnInRoute.enable` needs `QuestieLoader`, `WorldMapFrame`, and the modules `QuestieDB`, `ZoneDB`, `DistanceUtils` and `HBD`; if `T.MissingQuestieApi` finds something missing it prints that route planning is off and stops. It registers two sources, `quests` (order 1) and `writs` (order 2), calls `RP.Init` (its `onRefresh` is `T.Replan`), and hooks `WorldMapFrame` `OnShow` to create the button (once, through `Krowi_WorldMapButtons-1.4`, skipped when that library is missing).

- `quests`: for each quest log entry that is not a header, not a writ quest and complete according to Questie, take the finisher's nearest spawn and convert the area ID with `ZoneDB:GetUiMapIdByAreaId`. Stops get `quests = { title }` and `questIds = { id }`.
- `writs`: a writ is ready when its writ item is in the bags (or its quest is in the log) and the requested item count is in the bags. Writs without `mapID` count as unknown.
- `repgivers` (order 30, "Rep givers", verb "Pick up", icon `questAvailable`; `Features/RepFinder/RouteGivers.lua`): the quest givers of the factions the player chose in the menu of the Rep givers add tool on the Route page (the same menu removes one). The stops are the same located givers the Rep Finder's Mark all uses (`R.GiverStops`; an NPC with only an entrance is placed at the entrance as "<NPC> via <Entrance>"). It reads only a real, current model: while the Rep Finder's quests are not loaded, `count` is nil and `collect` returns `nil, reason`. Each routed quest is remembered in `ns.CharData("repFinder").routedGivers`. `done` is true when the quest is completed or in the log. With no faction chosen `collect` returns `{}, 0` at once (never "not loaded", never a model build) and `count` is 0 with the hint "Choose a faction with the Rep givers add button."; `ended` forgets the chosen factions and `routedGivers` when the route ends (Stop, finish or the last stop skipped). The button is inactive with the planner's reason, "No map location known.", "No quests to pick up now." or "Rep givers are switched off on the Route page." (while a faction is already chosen the button stays active as Remove and the tooltip adds that line in grey); while the source is off a click chooses no faction and `R.AddFactionToRoute` returns false.
- `repitems` (order 40, "Rep hand-ins", verb "Hand in", icon `questActive`, `questLog = false`; `Features/RepTracker/RepTrackerRoute.lua`): the Rep Tracker's repeatable turn-ins that the items in the bags can cover. Bags only (the bank is not counted), and one set of items is allocated to one turn-in, in the Rep Tracker's option order, so shared items are counted once. It works with or without a rep session, once the Rep Finder's index exists (it never starts the index; without it `collect` returns `nil, reason`). The hand-in NPC is the Questie finisher, else the giver, resolved once into memory when the turn-ins are built; one with no map location is reported as unknown. Routed quests are kept in `ns.CharData("repTracker").routed`, and `done` is true when the items are no longer there or the turn-in is no longer allowed at the current standing.
- `books-here`, `books-all`: see Library Books sources.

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

With the option "Follow walkable terrain" (`terrainPaths`, default on, read through `ns.GetSettings` on every plan) and `Data/Terrain.lua` for a continent of the graph, `RZ.AddGates` calls `RT.Bind` and returns `RT.Walk`, which `TravelGraph` hands to `G.GroundEdges`; otherwise it returns nil and the zone gates alone decide, as above.

- A vertex on a region that has an open portal or link is bound to it (`regions`, and `zones` = the region's zone). A vertex on no such region takes the nearest connected region of its own zone within 8 coarse cells (`RT.REBIND`). Two bound vertices are linked only inside one region (straight line x `RT.DETOUR`, 1.15, plus half the part of the line that is swum, read from the swim mask through `ns.RouteTerrainGrid`; the ground detour 1.3 stays for the zone gates and the zone rules); regions are crossed through portal and link vertices, whose pairs cost the precomputed walking distance or the link's cost.
- A portal between two zones is open only when `Data/ZoneGates.lua` lists the pair and the portal lies within 1000 yards of one of the pair's gates (the nearest stays when none does), so crossings nobody confirmed (Feralas to Mulgore over the crest) are not walked. Water deeper than 60 yards is no ground, the stored distances count a swum yard as one and a half, and a walk from a stop to a portal standing in water pays the larger of the swum line and that portal's swim surcharge (`ns.Terrain[...].swim`), so a crossing pays its water once. A portal with more than 150 yards of surcharge (`RT.LONG_SWIM`) is closed where a link or a shorter swim joins the same zones and no region loses its only way out.
- A taxi node (by its id), a dock or a teleport landing that is a `fixed` point of `Data/Terrain.lua` walks to the portals, link ends and other fixed points of its region by the stored fine-grid distance (`v.fixed`). A stop or the start walks to a node by that node's distance field read where the stop stands (`ns.RouteTerrainField`, `RF.Reach`), and to another stop of its region by the larger of the line times 1.08 and the largest difference of their walks to one node; the line estimate remains where no field applies.
- Walks pass only through portal, link and gate vertices; a stop, taxi node, dock or landing ends a walk (`hold`), so it can neither undercut a stored distance nor join two regions.
- A vertex with no such region (unknown ground, an isolated plateau, Stormwind, Ironforge, Undercity) keeps the zone rules and links to the bound vertices of its zone. Only the gates no terrain crossing replaces (those three cities') remain vertices; each is bound to the nearest connected region of its outer zone within 100 yards (Elwynn Forest, Dun Morogh, Tirisfal Glades), so a walk reaches the city from that region.
- `RZ.Release` also drops `regions`, so a stop the terrain cuts off is planned as a free walk.

- Two stops of one region under 500 yards apart with something between them take a bounded search on the fine mask instead of the field estimate (`RouteTerrainNear.lua`); a plan spends at most 6000 settled cells on it and keeps the field estimate for the rest.
- Two vertices inside Stormwind, Ironforge or the Undercity take the city rule (`RouteCities.lua`): each is bound through the 10-yard grid of `Data/Cities.lua` (two layers where floors lie over one another: upper Ironforge over Old Ironforge, the ruins over the Undercity) to the hub nearest by walking, with the walk to it; the hub-to-hub walks are measured on the city model's floor; the estimate is the line x 1.3 held between that hub walk less and plus the two bound walks, never under the line. The Undercity is entered at the ruins' gate, through the ruins and down a lift (82 yards a ride: expected wait plus travel), or through its sewer. The lift links of the terrain (Great Lift, Thunder Bluff) and Freewind Post's lift run between the ground at the lift cars and cost their line plus 123 yards; the ground at the foot of Thunder Bluff's lifts counts as Mulgore.

Details, counts and limits: [docs/terrain-routing.md](../terrain-routing.md), Runtime, Close pairs and Cities.

### Ordering

`TV.Plan` (`RP.Plan`) builds the graph with `TravelGraph` and calls `RZ.Order`. `RZ.Order` runs `G.KeyCosts` (`G.Dijkstra` from the start and every stop vertex) to get a cost matrix, keeps the stops reachable from the start and calls `G.ShortestPath`; a stop the path left out is placed at its cheapest finite slot. When a stop is unreachable from the start or fits nowhere, `RZ.Release` drops its zones and a second pass rebuilds the edges (`TravelGraph`'s fourth result), the costs and the order (see Zone gates). Dijkstra uses a binary heap. With 12 or fewer vertices (start included) `ShortestPath` uses an exact bitmask DP (`Exact`). Otherwise it builds a greedy path and improves it with `G.TwoOpt` (incremental cost change) and Or-opt (segments of 1 to 3). Stops still unreachable after the second pass are counted, not routed.

### Learning

- `OnTakeTaxiNode` (hooked on `TakeTaxiNode`) sums yards and stop delays over the route legs from `ns.TaxiPaths`, waits up to 20 half-second ticks for `UnitOnTaxi`, and `OnLanded` computes the speed. Flights under 20 s or speeds outside 15 to 80 yd/s are ignored. The saved `taxiSpeed` is a running average of up to 10 samples.
- `RecordMountSpeed` keeps the last 5 run speeds seen while mounted (`mountSamples`) and saves their maximum as `mountSpeed`.
- `OnHearthBound` (event `HEARTHSTONE_BOUND`) saves the bind position and name. `HearthReady` checks the bind still matches `GetBindLocation()`, a hearthstone (item 6948) is in the bags and its cooldown is over.
- `Plain()` drops secret values before they are compared.

### Flying to the next stop

On `TAXIMAP_OPENED` with a route active, `ns.RouteAutoFly.OnOpened(legs, keys, W.ArrowLeg())` picks the flight itself when the `autoFly` setting is on, Shift is not held and the player is not in combat. It follows the leg the arrow points at (`AF.Leg`: the stop picked in the route window while its arrow is live, else the first leg not done) and takes that leg's first flight step not yet `taken` whose first hop is the node `C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID())` reports as `Enum.FlightPathState.Current`; boat, entrance, teleport and hearth steps before it never block it, since the player standing at that flight point has already made them. Its last hop must be listed there as `Reachable`. Then it calls `TakeTaxiNode(slotIndex)`, which the `OnTakeTaxiNode` hook times like a manual pick, and prints "<window title>: flying to <destination>. Hold Shift at a flight master to choose yourself.", the title from `ns.RouteSources.Words(keys)`. Otherwise the map opens as usual. Every taxi value is read through `ns.Plain`; a secret Shift or combat state counts as held, and a secret node id, state or slot means no flight. A flight step has two flags: `passed` (the window's done tick, also set when TomTom clears its transit waypoint on arrival at the flight point) and `taken` (set only when the player took that flight), which is what auto-fly gates on; both are saved. The `TakeTaxiNode` hook also keeps the destination node (`TV.TakeTaxiTarget()` returns and clears it, and gives nil once it is more than 10 s old; a takeoff wait that gives up clears it too). On every `PLAYER_CONTROL_LOST`, route or not, `W.OnTaxiTaken` runs a second later and consumes that target; when the player is on a taxi it marks the first flight step of the same leg as auto-fly that is not yet taken and ends at that node as taken and passed (removing its transit waypoint, if any), with or without TomTom, so a second flight in the same leg is taken in turn. A known destination that matches no such step marks nothing; only without a known destination does it fall back to the first live flight transit waypoint.

### Showing and progress

Each leg has `number`, `stop`, `steps`, `transit` (waypoint handles for flight and boat steps), an optional `uid` (stop waypoint) and `provider`, the provider that made its handles. When the resolved provider changes mid-route (the Waypoints option, a profile switch or reset, an addon loading late), `W.Reguide` removes each leg's marks and the arrow through the provider that made them, adds marks through the new one when it has them and the route wants them, and shows the current target on the new provider; the saved `waypoints` flag records whether the route wants marks, so a route saved before this change on a provider without marks gets the arrow but no marks until planned again. `RouteRows.View` builds the window model, using `W.ArrowLeg()` to identify the current leg. It displays active, paused, finished and empty states; a paused route shows an instance banner. A saved route of the removed pickup kind is dropped on restore.

The Quest Route window is a strip: it draws only the current stop (`RR.Strip`; `view.strip` is set when the view is built with `strip`), with the count "N stops left - M left out" in the footer, which falls back to "N left - M left out" and then "M left out" when it would run under Refresh. Its title is a button that opens the Route page (`ns.Hub.Open("route")`) and still drags the window. A plan that adds nothing prints its message and leaves the strip hidden. X hides the strip without ending the route; Stop asks for confirmation, and Escape does not close it. Refresh replans from the sources: a route whose keys all have `refresh` replans those keys (`RP.PlanSources` with `carry`), any other route uses `T.Replan`. Clicking a leg aims the arrow at it (`RP.PointAt`); its remove action drops the leg (`DropLeg`, also `RP.SkipLeg`).

The Route page is a Board page with a title band and three panels that keep their places in every state. Next stop is a card of two columns: left the NPC, its zone, quest count and this leg's minutes, then "Getting there" with the travel steps (passed steps grey with a check); right "At this stop" with one line per quest and, when the stop needs any, "Items" with one line per item (icon, name, have/need, green once enough is held; hover shows the item tooltip). Lists that do not fit fold into "+N more" with the rest in its tooltip. Skip and waypoint tools sit in the panel header; a paused route shows its banner above both columns. Without a route, Start shows the player's location and the last plan message or planning hint on the left and the guidance and travel settings on the right. Add to route lists each source with its own icon, "+N" for new stops, a note ("N in route", "off", "not loaded"), an Add button only while there is something to add and room for it, and a pill switch. An off source keeps its stops until Refresh. Stops lists open and completed stops in order, marks the arrowed stop with an accent bar and a white number, shows each leg's minutes in grey, shows the source icon only on a route of several sources, and offers Refresh and a confirmation-protected Stop. Click an open stop to point at it, or right-click to skip it. The band owns the time left ("Stop i of n", "about X left"); the Stops footer shows transit counts, the skip hint, or the 25-stop limit and how many were left out.

Without a route, Plan route adds the available default sources from the player's position and the Stops panel previews up to 25 available stops without planning them. Books here and All books are not double-counted. Counts and previews are memoised within a hub draw; each panel fills independently. A visible page action redraws immediately; `Hub.Drawn` avoids a duplicate queued redraw. `RP.Render` requests a hub refresh.

A leg's optional `time` is its planned seconds, saved and restored only when finite and nonnegative. Legacy legs can lack it. `RP.Progress()` totals remaining times in `seconds`, all held legs in `allSeconds`, and keeps original leg numbers across a reload; either sum is nil if a relevant leg lacks a time. Map lines are drawn on the canvas and markers use HereBeDragons-Pins.

### Source options

A source is registered with `RP.RegisterSource(key, spec)`. Besides `title`, `order` and `collect`, `spec` may carry:

- `hidden`: the source is left out of `RP.Sources()` and so of the turn-in menu; a feature plans it itself.
- `noun`: `{ singular, plural }` for counts in messages (default turn-in, turn-ins; a route with more than one source counts "stop", "stops").
- `empty`: the text when nothing is left to route (default "Nothing to turn in.").
- `done(questId)`: tells whether a stop's quest is finished. Restore and the sweep (`RP.SweepDone`, on `QUEST_ACCEPTED`, `QUEST_TURNED_IN`, `QUEST_REMOVED` and `BAG_UPDATE_DELAYED`) judge each quest by its own source's `done` (`RouteMix.IsDone`); a `done` that errors counts as not done and is reported once per key. A quest without a source key (an old save) is done only when every key of the route says so, a source without `done` by `C_QuestLog.IsQuestFlaggedCompleted`.
- `questLog = false`: a quest turn-in or removal event does not drop the stop at once; only the sweep does. `writs` and `repitems` set it, so a stop stays while more can be handed in.
- `count()`: how many stops the source would add now (stops already on the route are left out through `Mix.NewStops`), read under `xpcall` by `RouteMix.Count`; nil when unknown, not loaded, switched off or erroring. It must not start the Rep Finder index or call Questie.
- `ended()`: called when the route ends (Stop, finish, last stop skipped; not on a replacement; also when a restore keeps no stop). `repgivers` forgets its chosen factions there.
- `preview(limit)`: cached, inexpensive unplanned stop rows for the no-route page; `Src.Preview(key, limit)` skips disabled sources and reports provider errors once.
- `hint()`: grey text for the Route page when `count` is 0.
- `dedup`: a group name (default the source's key). A quest id already routed by a source of the same group is not added again; `books-here` and `books-all` share `books`.
- `refresh = true`: Refresh replans the route's keys through `RP.PlanSources` when every key has it. Any other route uses the turn-in refresh.
- `collect` may return `nil, reason, kept` for "not loaded yet" (`reason` for an add of a key not yet on the route, `kept` for a Refresh or an add of a key already on the route, "<title> are not loaded yet; their stops stay."): the key counts as failed, its stops stay in the route, no error is raised and the plan message adds the reason. A throw is reported to the error handler and the message says "Couldn't read quests from <title>.".
- `verb` (default "Turn in"), `windowTitle` (default "Quest Route", set through `w:SetTitle`), `refreshTip`, `finishedText` and `stopIcon` (a `UI.Textures` name, default `questActive`, drawn before each stop at `UI.Textures.DrawDims(name, 16)`; the book sources use `loreBook`): the words the route window reads through `ctx.words`. `ns.RouteSources.Words(keys)` chooses every word in one place: a route with one source takes that source's words, each falling back to its default; a route with several sources uses the defaults, except the noun ("stop", "stops") and `refreshTip` ("Route your stops again.").

A stop may also carry `zone` and `hint`, which the route list shows. Each quest of a stop carries its source key in `stop.sourceKeys`, and the window and page take the verb in the leg tooltip and the stop icon from that source (`ctx.sourceOf`), so one route can show "Turn in", "Pick up" and "Hand in" lines side by side.

### Mixed routes

Every plan action adds: the map button (`T.Plan`; with no keys it plans `quests`, `writs` and the keys already on the route, never the rep sources), the Route page's Add, Library Books' Route and the Rep Finder's givers button all call `RP.AddSources`. Adds queued before the planner runs (under `UI.Defer("KLH_RouteAdd")`, so a click in combat plans after combat) are unioned into one plan and print one message. An add replans the remaining stops plus the new ones from the player's position (`Mix.Join`), drops a quest id already routed by the same `dedup` group and, when nothing new is routable, leaves the route alone ("Nothing new to add to the route."; when the kept stops equal the running ones, "The route is unchanged."). Only Refresh (and a route saved without source keys, through `T.Replan`) replans from scratch. A failing add or `RP.Start` leaves the old route, or ends it cleanly when it was half rebuilt.

- **Cap**: `Mix.STOP_CAP` is 25 legs. `Mix.Cap(plan)` keeps the first 25, records the rest as `leftOut` (saved in `ns.CharData("turnInRoute").leftOut`, cleared when the route ends) and sets the total to the kept legs' `time`. The message says "N stops left out.", the strip and the Route page show it, and while any are left out an add collects the whole key union again so the cut stops are candidates.
- **Switch**: `Mix.Enabled(key)` and `Mix.SetEnabled(key, on)`, per character (`sourcesOff`). `Collect` skips an off source; the message names it ("Switched off: <title>."; "left out" means only the 25-stop cap). Its stops stay until Refresh. The Library Books Route button and menu entries are inactive with "Books are switched off on the Route page." while their keys are off.
- **Carry**: a source that failed to read or is not loaded keeps its stops through an add or Refresh (`Mix.Carry`); a source that just collected fine does not, whatever its `count` reads. While stops are left out, an add collects the whole key union again and also carries the stops of a switched-off source.
- **Sweep**: `Mix.Sweep(legs)` removes each keyed quest whose own source's `done` is true; the same check (`Mix.IsDone`) runs on restore, where `quests` does not judge a quest by its absence from an empty quest log (a slow login): only a flagged-completed quest goes (`Mix.Restoring`). A saved `sourceKeys` of the wrong length is dropped; a saved stop without keys takes the route's key when there is exactly one.
- `Mix.Batch` and `Mix.Memo` read the bags once per sweep, count and restore; `Mix.Guard` reports an error through `geterrorhandler()` instead of raising it.

### Library Books sources

`Features/Books/Route.lua` registers `books-here` and `books-all` (`hidden`, `refresh`, verb "Pick up", window title "Book Route", noun book or books; empty "Every book is found." for `books-all` and "No books left to find on this continent. Route all continents for the rest." for `books-here`). `collect` calls `BooksLogic.RouteStops` for the continent or all continents; `done` is true for a book that is handed in, in the log or in the bags, and `count` is the number of stops `collect` would return (from the cached states, 0 without a continent). Both sources share `dedup = "books"`. The Books page adds them with `RP.AddSources` through `B.Plan`. Found books leave any route, mixed or not, through the planner's sweep; the Books feature no longer syncs the route itself. See [Library Books](<Library Books.md>).

### Options (`TurnInRoute` feature)

Defaults `useHearth = false`, `useTeleports = false`, `waypoints = "add"`, `autoFly = true`, `terrainPaths = true`, `stripStops = 4` ("Stops in the route window", a slider from 1 to 8: the Quest Route window lists the current stop in full, the following stops as one line each and, from 3 up, the last finished stop greyed out first; with none finished another following stop takes its place) ("Follow walkable terrain"; off plans walks with the zone gates only). Options on the Route settings page: Use Hearthstone, Use Mage Teleports, Fly to the next stop (`autoFly`) and Follow walkable terrain, under one grey line naming the waypoint tool in use ("Waypoints: TomTom. Change it under General."). The `waypoints` setting keeps its key, but its control, "Route Waypoints" (add to or replace KLH's own waypoints; replace never removes another addon's; disabled with the provider's reason when the resolved provider has no `marks`), is on the General page under Waypoints.

### Travel times for other features

`RP.TravelTimes(points, opts)` (`RouteTravel.lua`) returns the travel time from the player to each `{ mapID, x, y }` point over the same travel graph, or nil without HereBeDragons or a player position. The Rep Finder uses it to time quest givers and drop NPCs with the Turn-in Route's hearth and teleport settings.

## Dependencies

- Internal: `ns.RouteGraph`, `ns.RouteView`, `ns.RouteWaypoints`, `ns.RouteWindow`, `ns.RouteRows`, `ns.UI`, `ns.GetSettings`, `ns.WritState.BagCounts` (optional), `ns.Data.Writs`, `ns.Teleports`.
- External: Questie (`QuestieDB`, `ZoneDB`, `DistanceUtils`, `HBD`), Krowi_WorldMapButtons-1.4, a waypoint provider through `ns.Waypoints` (TomTom, Shortest Path Forever, the game waypoint or EllesmereUI's arrow, all optional), RestedXP (paused through `SlashCmdList.ACECONSOLE_RXP`), WoW map, taxi, quest, item, spell book APIs.

## Testing

- `routerows_test.lua`: pure route view model and states.
- `routewindow_test.lua`: Quest Route strip rendering, the title button and drag, the footer count fallbacks and the scroll reset for message states.
- `routemix_test.lua`: `Count`, `Enabled`, `Cap`, `LeftOut`, `Join`, `Carry`, `Batch`, `Guard`.
- `routeadd_test.lua`: additive planning: adds keep the route, dedup, the 25-stop cap and left-out stops, no-news adds, failing adds, Refresh on a mixed route, off sources in the message.
- `routesweep_test.lua`: the per-source sweep, restore by source, writs kept while more can be handed in, saved key repair.
- `route_board_test.lua`, `route_board_flow_test.lua`, `route_page_fixture.lua`, `route_board_guards.lua`, `route_current_stop_test.lua`, `route_sources_panel_test.lua` and `route_stoprow_test.lua`: Route board states, interactions, components and design, tooltip and layout guards.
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
- `routeterrain_plan_test.lua`: `TV.Plan` on the real `Data/Terrain.lua` with world coordinates: the open and blocked portal counts with the real gate points (zone rectangles in `zone_rects.lua`), no open portal over 1000 yards from its gates outside the two river pairs (`river = true` in `Data/ZoneGates.lua`, every portal open) and no listed pair disconnected, the three kept gates, south Durotar to Ratchet across the river far from its bridge, a real crossing for each of the five newest gates, the Dustwallow coast to Freewind Post and Theramore to Gadgetzan along the Dustwallow path instead of around through the Barrens, Kharanos to Thelsamar through the South Gate Pass and Loch Modan to Ironforge through the pass and the gate, Un'Goro to Thousand Needles through Tanaris, the option off, on again and a continent without data, no flight to Marshal's Refuge, Darkshore to Teldrassil planned by release only, a Stormwind stop through the Stormwind gate, a stop at sea. `routezones_plan_test.lua` keeps the gate model and adds one terrain run of its Needles case.
- `routeterrain_grid_test.lua`: `ns.RouteTerrainGrid` and the rules built on it, on a small synthetic terrain: rows and the swim mask, the swum part of a line, the larger of swum line and portal surcharge in `RT.Walk`, the long-swim rule and its two exceptions, rebinding.
- `routeterrain_field_test.lua`: `ns.RouteTerrainField` on a small synthetic field (blend, wall, nearest block, the cap near a node, two stops), the format of every real field and real pins.
- `routeterrain_near_test.lua`: `ns.RouteTerrainNear` on a synthetic mask (clear line, wall with a gap, snap, another region, limit, budget, cache, wet cells), the format of every real mask row and an Orgrimmar pair through a canyon wall.
- `routecities_test.lua`: the shape of `Data/Cities.lua` (the gates first among the hubs, one walk per hub pair, never under its line or over a way through a third hub), the layered grid's format, the binding and the rule on a synthetic city with two floors, twenty pinned walks from the gates, a point on each floor of one map spot, the Undercity sewer against the lifts, four lift rides and the lift links' cost, and a plan through the Stormwind gate with and without the city data.
- `terrain_fixed_test.lua`: the fixed points of `Data/Terrain.lua` against `Data/TaxiPaths.lua` and `Data/Teleports.lua`.
- `routeterrain_models_test.lua`: real data: the links taken from model placements (Darkwhisper Gorge caves and tunnel, the Thunder Bluff rise bridges, the North Gate Outpost tunnel), the unlinked mountain top over the Badlands and the Stranglethorn chasm bridge.
- `routeterrain_gaps_test.lua`: real data: stops off the live ground rebound within `RT.REBIND` (and not without it, not inside a city), the Rut'theran Village portal and Deadwind Pass bridge links, the Darkwhisper Gorge tunnel into Mount Hyjal and the ledge link between its two regions, east Feralas on the main region, a lava cell, the ledges, rims and closed pairs the one-cell step rule must not join, Faldir's Cove through its tunnel link, the closed long swims with every region still joined.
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
