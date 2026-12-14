# Deep Dive: Waypoints

The Waypoints feature (`Features/Guidance/Guidance.lua`, key `Guidance`, WoW Forever, a group on the General settings page, `alwaysOn`) chooses what shows KLH's waypoints and arrow for the Turn-in Route, the Rep Finder and Library Books. The providers themselves and `ns.Waypoints` are described in [Core](<Core.md>).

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

## Own marks only

KLH removes only the waypoints it added itself. With TomTom it keeps the uids of its own marks and never reads TomTom's internal tables; "Replace KLH's waypoints" in the Turn-in Route removes those and nothing else. A mark the player or another addon set at the same place is reused for the arrow but never removed.

## Changing the provider during a route

The route's marks and arrow are removed through the provider that made them, marks are added through the new one when it has them and the route wants them, and the current target is shown on the new provider. The game and EllesmereUI providers share one waypoint, so the target carries over between them. See the [Route Planner](<Route Planner.md>) for arrival and replacement rules.

## Tests

`guidance_options_test.lua` (values, disabled rows, fallback text, profile switch and reset), `waypoints_registry_test.lua`, `guidance_tomtom_test.lua`, `guidance_game_test.lua`, `guidance_eui_test.lua`, `guidance_shortestpath_test.lua`, `guidance_reguide_test.lua`, `routeguide_single_test.lua`.
