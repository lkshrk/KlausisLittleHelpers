# Deep Dive: Library Books

## Overview

Library Books (feature key `Books`, Forever only, Helpers tab) lists the 40 library books of WoW Forever, 38 of them live. For each book it shows what you have found and handed in, where it lies, and a hint. It marks the books you still need on the map and plans a route to them. It opens with `/klh books`, the "Toggle Library Books" key binding or the helpers menu entry "Library Books".

The feature is `alwaysOn`: it has no Enable toggle and no options; only a saved window position (`settingsKey` "Books"). `TomTom` and `Questie` are `optional`: without TomTom the pins set the game's own waypoint, and the route and the hand-in line need Questie. Data sources are in `docs/books.md`.

## Files

- **`Features/Books/Data/Books.lua`**: `ns.Data.Books`: `continents`, `zones` (map id -> name and continent), `milestones` (the four reward quests, with the books they need and an optional level) and `list` (quest, item, object, tier, name, `spots`, `hint`, optional `path`, optional `notLive`). A spot is `{ mapID, x, y, maybe? }` with coordinates as fractions; `maybe` marks a reported but unconfirmed spot. A `path` is `{ mapID, x, y, name }`, the entrance to reach the book.
- **`Features/Books/Logic.lua`**: `ns.BooksLogic`, pure: `State`, `States`, `Progress`, `Groups`, `MarkTargets`, `RouteStops`, `NewlyFound`.
- **`Features/Books/Route.lua`**: the route sources (`B.RegisterRoutes`, called from `enable`) and `B.CanRoute`, `B.Plan`, `B.RouteActive`, `B.SyncRoute` on `ns.Books`.
- **`Features/Books/Books.lua`**: registration, facts, events, `B.Toggle`, `B.Rebuild`, `B.HandIn`.
- **`Features/Books/UI/Header.lua`**: the header row (`B.UI.Header`).
- **`Features/Books/UI/BookRow.lua`**: the 36 px book row (`B.UI.BookRow`, `B.UI.Points`, `B.UI.StateIcon`).
- **`Features/Books/UI/HintBlock.lua`**: the block under a selected row (`B.UI.HintItems`, `B.UI.HintBlock`).
- **`Features/Books/UI/Window.lua`**: `B.CreateWindow`, `B.View`, the list.
- **Shared pieces** it uses: `Core/Waypoints.lua`, `UI.Layout`, `UI.PaintRule`, `UI.Plural`, `UI.Style.SEP`, and from `Core/UI/`: `ZoneHeader`, `HideToggle`, `EmptyState`, `MarkButton`, `RequirementLine` with an `icon`, and `Menu` entries with `disabled`. See [UI and ListWindow](<UI and ListWindow.md>).
- **`scripts/books-check.py`**: compares the data with the installed QuestieDB (read only).
- **Tests**: `books_data_test.lua`, `books_logic_test.lua`, `books_route_test.lua`, `books_events_test.lua`, `books_window_test.lua`, with `books_window_fixture.lua` and `design_walk_lists.lua`; also `waypoints_test.lua`, `ui_layout_test.lua` and `ui_markbutton_test.lua`.

## States

`BooksLogic.State(book, facts)` gives one of, in this order:

| State | When |
|---|---|
| `notLive` | The book is flagged `notLive` (not in WoW Forever yet). |
| `done` | The book's quest is flagged completed. |
| `inLog` | The quest is in the quest log. |
| `inBags` | The player holds the book item, bank included. |
| `missing` | None of the above. |

Facts come from `B.Facts()`: quest completion and log state (also for the milestone quests), `C_Item.GetItemCount(item, true)`, the player's level, the player's continent and whether the player is inside an instance (`B.Continent()`, which is `RouteTravel.PlayerContinent()`; the continent is nil in an instance or without the planner). Secret values are dropped. `Progress` counts live books only: `total`, `handedIn`, `found` (log and bags), `remaining`, `toHandIn` (in the log and complete), and `next`, the first milestone not completed, with `need`, `ready` and a `level` while the player is below the required level.

`B.States()` re-reads the facts when an event marked them dirty. Events: `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, `QUEST_TURNED_IN`, `QUEST_ACCEPTED`, `QUEST_REMOVED`, `QUEST_LOG_UPDATE`, `BAG_UPDATE_DELAYED`, `BANKFRAME_OPENED` and `GET_ITEM_INFO_RECEIVED` (only for a book item). One `C_Timer.After(0)` flush follows a burst: it rebuilds the model when the window is shown, and otherwise only refreshes while a book route is active. A rebuild redraws the window only when something shown changed (the states, the continent, the instance flag, the level, the progress, or a book name that arrived); book names are cached and read again only after `GET_ITEM_INFO_RECEIVED` for a book item, and a rename stays pending until a render shows it, even when a route collect read the names first. The header computes the mark targets and the route counts once per update and reuses them for its tooltips and menu.

## The window

`B.CreateWindow` builds `KLHBookWindow` (420x496, `UI.Window`, 26 px title bar, no settings gear). The view is per character in `ns.CharData("books")`: `hideDone` and `collapsed` by group key.

- **Header** (`B.UI.Header`): the done check with "handed in/total" at the left, then right to left the Hide handed in eye (`UI.HideToggle`), the Route button and the mark control (`UI.MarkButton`), over a rule (`UI.PaintRule`). The count tooltip is the gold "Library Books", handed in, found, the next milestone line ("N more for ...", "Reward ready: ..." or "Reward at level N") and, when books are ready, "N ready to hand in" with a grey "Route turn-ins hands them in."
- **Mark control**: its count is books, not points. The title is "Mark all on the map" and the line reads "N books to mark" (`UI.Plural`). It is inactive with the provider's reason when it cannot mark many places ("Install TomTom to mark many places.", "Update TomTom to 4.4.0 or newer." or "Game waypoint shows one waypoint at a time. Choose TomTom in the Waypoints options."), "Every book is found." when nothing is missing, "No map location known." when books are missing but none has a known map, and "Every book is already marked." when every target is already a waypoint. A click adds the unmarked targets through `ns.Waypoints.AddAll` under `KLH_BooksMarks`.
- **Route button**: opens a dropdown with "This continent" and "All continents", each with its stop count at the right; an entry with no stops, or "This continent" with no known continent, is `disabled`. The button is inactive with the planner reason ("Needs the Turn-in Route, which needs Questie."), "Every book is found." or "No map location known." (nothing is routable on either scope). The tooltip adds, while there is no continent, "This continent: not available inside an instance." inside one or "This continent: your zone is on no known continent." outside, "Replaces the current route." while a route runs, "<provider> shows one stop at a time." when the provider cannot mark many places, "No waypoint addon: the route shows on the map only." with none and "Runs after combat." in combat.
- **List**: `Groups` makes one group per continent, the player's continent first, then by name, and an "Other zones" group for books whose zone is not in the data. Rows sort by zone name, then book name, with not-live books last. Each group is a `UI.ZoneHeader`; its count is handed in over live books. While Hide handed in is on and rows are hidden, it reads "shown/total" instead (live books still shown over live books). A group whose live books are all handed in shows the done check. Groups and rows use `UI.Layout` (`GROUP_GAP`, `ROW_GAP`).
- **Row** (`B.UI.BookRow`): a state icon (a lore book for missing, the ready-quest mark for found (in the log or in the bags), the done check for handed in; none for not live), the book name, and line 2 as "Zone . hint" (`UI.Style.SEP`) or "Not in WoW Forever yet." Handed-in and not-live rows are dimmed to `UI.IDLE_ALPHA`. A cut title or line 2 shows in full on hover. The map pin at the right (16 px, none for not live) marks the book: gold "Mark on the map", then the book and zone in grey, "No map location known." when no spot has a map, and "No waypoint addon: the map opens without a marker." with no provider and "Runs after combat." in combat. A click on a pin goes to `ns.Waypoints.Show` under `KLH_BooksMap` and, with a provider that marks many places, adds the book's other spots and the entrance under `KLH_BooksPin`.
- **Hint block** (`B.UI.HintBlock`): a click on a row that has hint items opens one block under it, one at a time. Whether a row opens comes from `B.UI.Openable` (a hint, an entrance, a found book or a reported spot), so a rebuild builds the hint items, and asks Questie for a hand-in, only for the open row. It lists the hint text, the entrance line (`path`), a use or hand-in line for a found book, and one line per reported spot ("Also reported at <zone>."). Lines with a known map carry a map pin icon and mark that spot on click.
- **Empty state**: with Hide handed in on and every live book handed in, the list gives way to `UI.EmptyState` with the lore book icon and "Every book is handed in."

## Hand-in line

`B.HandIn(questId)` finds the nearest finisher through Questie (`QuestieDB`, `ZoneDB`, `DistanceUtils`) and returns "Hand in to <NPC> (<zone>)" with a point, else "Hand in at the librarian in your capital." It waits for `ns.QuestieReady()` (`Questie.started`), so it never reads the database before Questie has loaded it. While the window shows and Questie has not started, the shared one-second wait (`ns.OnQuestieReady`) waits for it and rebuilds the window once when it has, so the line updates by itself; the poll stops when the window hides. The hint block shows it for a book in the log.

## Marking and routes

- `MarkTargets(books, states, knownMap)` lists one target per distinct point for each missing book: every spot with a known map (a `maybe` spot is titled "<book> (reported)") and the `path` entrance (titled "<book> (<entrance>)"). It returns the targets and the number of books with no located point. Several books on one point share a target.
- `RouteStops(books, states, scope, continent, zones, knownMap)` gives one stop per missing book at its first confirmed spot with a known map (`maybe` spots never route), and counts books left out for lack of one. The scope `here` keeps the books on the player's continent and gives none when the continent is unknown; `all` keeps every continent.
- The route sources `books-here` and `books-all` are registered with the Route Planner (see [Route Planner](<Route Planner.md>)): hidden, refreshed by source, verb "Pick up", window title "Book Route", and the book icon (`loreBook`) before each stop instead of the quest icon. Their empty text differs: `books-all` says "Every book is found.", `books-here` "No books left to find on this continent. Route all continents for the rest." (also inside an instance, where there is no continent). `B.Plan(scope)` plans one of them under the defer key `KLH_BooksRoute`.
- `NewlyFound(before, after)` lists books that went from missing to found. When the active route holds only book sources, `B.SyncRoute` calls `RP.StopDone` for each, so the stop leaves the route without a refresh.
- The shown window redraws when TomTom adds or removes a waypoint (`ns.Waypoints.OnChanged`).

## Verified by tests

The window, header, rows, hint block and empty state are built on stub frames by `books_window_fixture.lua`, which `Build({ atlases, skinned, planner, tomtom, noContinent, mapID })` returns with the window, the namespace and helpers. The Rep Finder design guards also walk `KLHBookWindow` (control sizes, hover washes, alphas, atlases, tooltip shapes, layout constants, type scale); `design_walk_lists.lua` holds its allowlists. See [Tooling and Tests](<Tooling and Tests.md>). The stubs do not prove what the game draws; the window has to be looked at in game.

## Dependencies

- Internal: `ns.UI` and `Core/UI/` components, `ns.Waypoints`, `ns.RoutePlanner` and `ns.RouteTravel` (optional), `ns.CharData`, `ns.RegisterSlashCommand`, `Bindings.xml`.
- External: Questie (`QuestieDB`, `ZoneDB`, `DistanceUtils`, optional), TomTom (optional), WoW quest, item and map APIs.
