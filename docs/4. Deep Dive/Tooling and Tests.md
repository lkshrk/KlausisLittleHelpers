# Deep Dive: Tooling and Tests

## Overview

Development tooling lives in `scripts/` (Bash and Python), `.tools/` (Lua helpers and tests), `lefthook.yml` (git hooks), `.github/workflows/` (CI and release), `.pkgmeta` (packaging) and `.luacheckrc` (lint rules). None of it ships in the addon package: `.pkgmeta` ignores `.github`, `.luacheckrc`, `.tools`, `docs`, `lefthook.yml`, `README.md`, `CONTRIBUTING.md`, `renovate.json5`, `scripts` and `tests`, `AGENTS.md`, `CLAUDE.md`, plus editor and agent folders and dotfiles.

## Responsibilities

- Validate every change locally and in CI (syntax, TOC coverage, tests, lint, ASCII).
- Copy the addon into the game folders for manual testing, with a usable version string.
- Read in-game errors without opening the game.
- Look up Blizzard UI source.
- Cut a release and publish it only after CI passes.

## Architecture

```mermaid
graph LR
    DEV["Developer"] --> LH["lefthook: pre-commit, pre-push"]
    LH --> CK["scripts/check.sh"]
    CK --> TS["scripts/test.sh"]
    TS --> RN[".tools/tests/run.lua"]
    CK --> CT[".tools/check-toc.lua"]
    CI["check.yml"] --> CK
    CI --> PK["BigWigs packager -d"]
    REL["scripts/release.sh"] -->|"tag X.Y.Z"| RW["release.yml"]
    RW --> PK2["BigWigs packager"]
```

## Key Files

| File | Purpose |
|---|---|
| `scripts/check.sh` | Full local check. Exit status is 1 if any step failed. |
| `scripts/test.sh` | Runs every `.tools/tests/*_test.lua` through `lua5.1 .tools/tests/run.lua`, then the Python tests. |
| `scripts/libs.sh`, `scripts/externals.sh` | Fetch the pinned `.pkgmeta` libraries into `Libs/`. |
| `scripts/sync.sh` | Copies the addon into the live AddOns folders. |
| `scripts/errors.sh` | Prints `!BugGrabber` errors. |
| `scripts/ui-source.sh` | Clones and searches Blizzard's UI source, and fetches the WoW API annotations for the editor. |
| `scripts/release.sh` | Tags and pushes a release. |
| `scripts/taxi-data.py`, `scripts/writ-data.py` | Data generators (see [Data and Generators](<Data and Generators.md>)). |
| `scripts/rep-quests.py`, `scripts/rep_quests_readers.py` | Rep Finder report of open reputation quests and a per-faction quest list (see [Data and Generators](<Data and Generators.md>)). |
| `scripts/rep-rewards.py`, `scripts/rep_rewards_sources.py`, `scripts/rep_rewards_evidence.py` | Rep Finder reward catalog updater, its sourced tables and its reviewed evidence. |
| `scripts/foreverdb.py`, `scripts/foreverdb_client.py` | Cached ForeverDB.net lookups. |
| `scripts/books-check.py` | `python3 -I scripts/books-check.py <QuestieDB_Forever.toc>` compares quest, item, object and object spawns in `Features/Books/Data/Books.lua` with the installed QuestieDB (read only). Prints one line per difference and exits 1 on any (see `docs/books.md`). |
| `scripts/media/*.svg` | Sources of the PNG icons in `Media/`. |
| `.tools/check-toc.lua`, `.tools/errors.lua` | Lua helpers for `check.sh` and `errors.sh`. |
| `.tools/tests/run.lua`, 206 `*_test.lua` and 8 `*_test.py` files | Test runner and tests. |
| `.tools/tests/frames.lua`, `hub_fixture.lua`, `hub_pages_fixture.lua`, `hub_pages_guards.lua`, `hub_walk_lists.lua`, `repfinder_givers_load.lua`, `route_page_fixture.lua`, `route_board_guards.lua`, `crafting_page_fixture.lua`, `crafting_page_guards.lua`, `craftdemand_kit.lua`, `layout_fixture.lua`, `layout_parts_guards.lua`, `hub_grid.lua`, `hub_grid_rect.lua`, `walk_controls.lua`, `repfinder_books_walk.lua`, `writs_page_fixture.lua`, `writs_page_guards.lua`, `repfinder_setup.lua`, `repfinder_window_fixture.lua`, `repfinder_walk.lua`, `routefiles.lua`, `fixtures/` | Shared test helpers and fixtures. |
| `.luarc.json` | LuaLS settings: Lua 5.1, the addon and test globals, and `~/.local/share/wow/vscode-wow-api/Annotations` as library. |
| `lefthook.yml` | Git hooks. |
| `.github/workflows/check.yml`, `release.yml` | CI and release. |
| `.luacheckrc` | `std = "lua51"`, no line limit, WoW globals, per-file overrides. |

## Public Interface

### `scripts/libs.sh`

`scripts/externals.sh` parses `.pkgmeta` externals, including comments, CRLF and blank lines, and rejects checkout-type `commit`. `externals_test.lua` covers this parser.

Run `scripts/libs.sh` after a fresh clone to fetch the pinned `.pkgmeta` externals. It requires Subversion and Git. Existing folders are left alone; run `scripts/libs.sh --force` after changing a pin to replace them. CI fetches libraries before running checks.

### `scripts/check.sh`

After checking that the library folders exist, these steps all run even after a failure:

1. `luac5.1 -p` (or `luac`, override with `LUAC`) on every Lua file from `git ls-files --cached --others --exclude-standard`, excluding `Libs/`.
2. `lua5.1 .tools/check-toc.lua KlausisLittleHelpers.toc`: every TOC path exists, and every tracked `.lua` file outside `scripts/`, `tests/`, `Libs/`, `.tools/` is listed.
3. `scripts/test.sh`.
4. `luacheck --no-color -q .` if installed, else "luacheck not installed, skipped".
5. A grep for non-ASCII bytes in `*.lua`, `*.toc`, `*.sh`, `*.py`, `*.md` and `*.xml` (excluding `Libs/`).

### `scripts/test.sh`

There are 138 `.tools/tests/*_test.lua` files. `.tools/tests/run.lua` loads each test file into its own environment. The environment inherits `_G` and adds `eq(a, b, msg)`, `ok(cond, msg)`, `find(list, field, value, pred)`, `has(...)`, a fresh `ns = { Data = {} }`, and `addon(path)`, which runs a repository file with `("KlausisLittleHelpers", ns)` as its varargs (`Core/Core.lua` also loads `Core/Schema.lua` first). Failures print `FAIL ...` to stderr; every failing assertion in a file is reported, then the runner exits with 1. Success prints `PASS <files> files, <assertions> assertions`.

Every test file starts from the same globals: the runner snapshots `_G` before the first file and, after each file (even when it errors), removes the top-level keys the file added and restores the ones it replaced. A field changed inside a shared global table is not restored; tests restore those themselves or through `frames.lua`, whose `AfterFile` hook the runner calls. `runner_test.lua` runs a seeded leaking file through the runner to prove this.

After the Lua tests, `test.sh` runs the Python tests with `python3 -I`: `writ_data_test.py`, `repfinder_catalog_test.py`, `repfinder_price_merge_test.py`, `repfinder_rewards_sources_test.py`, `repfinder_quests_script_test.py` and `foreverdb_script_test.py` (with `foreverdb_fixtures.json`) and `curseforge_test.py`.

### `scripts/sync.sh retail|forever|all [--dry-run]`

- `WOW_DIR` (default `/mnt/stuff/Games/World of Warcraft`) holds `_retail_` and `_forever_`. The target is `<WOW_DIR>/<flavor>/Interface/AddOns/KlausisLittleHelpers`.
- Exclusions: every dotfile, `*.zip`, and each path in the `.pkgmeta` `ignore:` list (read with `sed`).
- `rsync -a --delete --delete-excluded --itemize-changes`.
- **Version token**: the TOC contains `## Version: @project-version@`. The BigWigs packager fills it at release time. `sync.sh` fills it for the local copy only: `git describe --tags --match '[0-9]*.[0-9]*.[0-9]*' --dirty` if there is a tag, else `dev-<short sha>` with `-dirty` when the tree differs from `HEAD`. It runs `sed -i` on the copied TOC, never on the repository file.
- A dry run changes nothing and prints "would be version X".
- Afterwards the player types `/reload` in game.


### `scripts/errors.sh [retail|forever] [pattern] [--all-sessions]`

Finds `<WOW_DIR>/<flavor>/WTF/Account/*/SavedVariables/!BugGrabber.lua` and runs `.tools/errors.lua` on each. The default pattern is `KlausisLittleHelpers`. Without `--all-sessions` it only prints errors of the latest session (`BugGrabberDB.session`). Output: counter, session, UTC time, message, stack, and a final count. It needs `!BugGrabber` installed and a `/reload` so the SavedVariables are written.

### `scripts/ui-source.sh update | grep <regex> [live|forever]`

`update` clones or refreshes `https://github.com/Gethe/wow-ui-source` (branches `live` and `forever`, depth 1) into `~/.local/share/wow/` (override with `WOW_UI_SOURCE`), and `https://github.com/Ketho/vscode-wow-api` into `~/.local/share/wow/vscode-wow-api`, whose `Annotations` folder `.luarc.json` uses for WoW globals. `grep` searches `*.lua` and `*.xml` under `Interface/` and shows the first 200 hits.

### `scripts/release.sh major|minor|patch|X.Y.Z`

1. Must be on a branch. Pulls fast-forward only when the tree is clean, else checks that the branch is not behind `origin`.
2. Offers to commit remaining changes as a release prep commit (default message "chore: prepare release").
3. Re-checks `origin` and computes the next version from the latest `X.Y.Z` tag (SemVer without a `v` prefix, starting at `0.0.0`; a `v` given on the command line is dropped). Refuses an existing local or remote tag.
4. Asks for confirmation, creates an annotated tag, and pushes the branch and the tag.
5. It prints the Actions URL. The workflow publishes later.

### Design guards

Each guard proves itself on a seeded violation inside its test, and names every exception with a reason; an exception that nothing matches fails as stale.

- `repfinder_design_walk_test.lua` walks `KLHHubWindow` (the rail and the Reputation page) with every atlas, with none and skinned, in the quests and rewards views, and with the rail's running block overflowing; `hub_walk_lists.lua` holds the hub's allowlist entries. It also walks the Books page inside `KLHHubWindow` (all atlases, none, skinned, without TomTom, without the planner) through `books_window_fixture.lua`, with its allowlists in `design_walk_lists.lua`, and, through `writs_page_guards.lua` (run from `hub_pages_guards.lua`), the Writs page (idle, adding up, options, an option picked, a group folded, away from the AH, and the empty state without Auctionator) with all atlases, none and skinned, through `writs_page_fixture.lua`. Every labelled button is a 22 px `UIMenuButtonStretchTemplate` button; icon buttons are 16 or 20 px; every hover wash is white at `UI.HOVER_ALPHA` over the full frame and clears on leave; every region and fill alpha is on the alpha scale; no atlas is drawn above its native size; no shown texture is blank or keeps an earlier name's art; the done check and the lock appear only in their listed places; disabled controls dim to `UI.DISABLED_ALPHA`.
- `repfinder_tooltip_shape_test.lua` hovers every frame of the hub window (plain, skinned, cut text forced, without TomTom, rewards view) and of the Books and Writs pages (all atlases, skinned, without the planner) and checks the tooltip shape: an action is a gold verb and grey lines, a data tooltip a gold subject and at least one white line, with grey secondary lines allowed (the `priceToken` entry is the one title-only exception), plain tooltips only on the listed overflow and state hits, and the game's item tooltip only on item entries, reward rows and prices.
- `repfinder_layout_constants_test.lua`: the hub rail (labels, line gaps, running block, page host) and the Reputation page's content edges, bottoms, header labels, header heights and nav gaps use the `R.UI.Layout` constants, and group and row gaps are exactly `GROUP_GAP` and `ROW_GAP` in the overview, quest list and rewards, including collapsed groups, the empty Favourites hint and a repeatables-only faction. The Books page's header, count icon, list and hint pane edges (`BookEdges` in `books_layout_edges.lua`, with seeded violations), and the gaps between its groups and rows, are checked against `UI.Layout` the same way; the Writs page's controls, rule, two 378 px columns and option, header and line gaps are too (`writs_page_guards.lua`).
- `hub_grid_test.lua` and `hub_grid_gaps_test.lua`, on `hub_grid.lua` and `hub_grid_rect.lua`, are the grid guard every Board page must pass; each check is proved on a seeded violation. `G.Rect(o, page)` (in `hub_grid_rect.lua`) resolves a frame's `SetPoint` chain to page coordinates, or returns `nil, why` for no anchor, no size, a cycle, an anchor outside the page, a zero or negative size or a scale other than 1. `G.Slots` checks every frame with a `gridSlot` against `UI.Grid.Rect` (a slot outside 12 columns by 6 tracks fails too), `G.Cover` that every column and track is covered exactly once, `G.Clipped` that a body's own children end inside it, `G.Thumbs` the real extent of a scroll panel's content, `G.Inside` that header, body and footer parts stay inside their own rect and that any other direct child of a panel (not its header, footer, fill, rule or empty state) stays inside the body, `G.Band` the title band (bounds from `UI.Grid`, no overlap among actions, title and summary, at most one labelled stretch button besides the mode tabs a page marks `bandTab` and the buttons that open a dropdown menu, marked `bandDropdown`, of which a band holds at most three) and `G.PanelRhythm(panel, page, UI, allow)` and `G.Rhythm(page, UI, allow)` the vertical rhythm of every body, read from the body's shown direct children grouped by their left x (less a frame's `stackX`) and sorted by y, so it covers column stacks and hand-placed bodies alike: each gap is `ROW_GAP`, or `GROUP_GAP` before a `ZoneHeader`, unless `allow` names `<panel>: <kind> after <kind>` with a reason (an unused entry is stale), and `G.Check(page, UI, allow, rhythm)` all of them plus a missing band and any shown page child that is neither a panel nor the band, unless `allow` names it with a reason (a page with no `gridSlot` frame reports "no grid panels"). `G.Judge(id, page, UI, exempt, rhythm)` is the one call per page (with the rhythm allowlist; a panel of two or more children with no gap examined is reported): an exempt page must fail the grid, and one that passes is reported as a stale exemption. `hub_grid_sections_test.lua` opens every section `ns.Hub.Sections()` returns in the fixture that builds its real page (Helpers in `hub_pages_fixture.lua`, Today in `today_page_fixture.lua`, Reputation, Books, Route and Writs in their own fixtures; another fixture's stand-in of the same id, and `hub_fixture`'s `other`, are skipped) and judges it: `route`, `books`, `writs` and `helpers` are exempt until their phase and `reputation` for good; Today is judged in `today_page_fixture.lua`, so a section that is neither on the grid nor exempt fails and an exemption whose page passes fails as stale. The grid guard runs over the layout fixture with every atlas, with none, skinned, and twice with real text widths.
- `layout_fixture.lua` (`Build({ atlases, skinned, realWidths, state = "typical"|"sparse"|"full"|"variant" })`, `fx.SetState`, `fx.page` with `band`, `panels` and `cells`, each panel's `gridName`) builds a test-only `layout` hub section from the shared Board parts on the 6/6 Today map: rows with the done check, a tinted icon with a red line 2 and three tools, and a bar; fact lines in two columns with an indented first line (sparse); long band title and panel count (full); stat cells placed through `panel:Cells`. `layout_parts_guards.lua` (`Design`, `Tooltips`, `Layout`, called from the design walk, tooltip shape and layout constants tests) runs the three guards over that page (all atlases, none, skinned; every state) with its own allowlists for the `twoLineRow`, `statCell` and `zoneHeader` controls and the cut-text tooltips of the summary, panel title, fact lines and cells, and checks every panel's rhythm (`G.PanelRhythm`; the first row of each column at y 0 and its column x, header, rule, footer, tools), the band at (14, 8) 772x32 and the cells (width and x derived from `BodyWidth()` and `Grid.GUTTER`, height `BodyHeight()`, the first without a rule), plain, skinned and with real text widths. The design walk allows the done check on `twoLineRow.icon`. `walk_controls.lua` holds the design walk's `CONTROL_OK` size predicates by control kind, and `repfinder_walk.lua` knows the kinds `twoLineRow`, `statCell`, `panel`, `titleBand` and `factLine`. The literals, button-contract and typescale scans also cover the six Board part files (`Grid`, `TitleBand`, `Panel`, `TwoLineRow`, `StatCell`, `FactLine`).
- `repfinder_literals_test.lua` scans `Core/UI.lua`, `Core/UI/`, `Core/Hub/`, the Rep Finder UI, `Features/Books/UI/`, `Features/WritCrate/UI/` and `Features/RepTracker/` for literal alphas, `*_ALPHA`/`*_WASH` number constants and literal text colours.
- `ui_watcher_test.lua` checks that an item row's hover wash is white at `UI.HOVER_ALPHA` over the full row on the HIGHLIGHT layer (never locked on), and that every summary tooltip with a title starts gold, with a seeded white title that must be flagged.
- `textures_test.lua`: every atlas entry declares its native size unless it is listed stretch art, every entry without a file names its plain fallback, addon media is ours and exists, and no Rep Finder, Books, Writs page, `Core/Hub` or `Core/UI` file hard-codes a texture path, atlas literal or file id.
- `ui_button_contract_test.lua`: every `Style.Button` call in the Rep Finder uses the stretch template at 22 px and no `tab`, every `UI.IconButton` call there is 16 or 20 px, and raw buttons elsewhere are counted per file (the book row, the Writs option rows and the amount box host are listed there). The same rules cover `Features/Books/` and `Features/WritCrate/UI/`.
- `typescale_test.lua`: no font call outside `UI.Style` in the Rep Finder, `Features/Books/`, `Features/WritCrate/UI/`, `Core/Hub/` and `Core/UI`, and the built windows (the hub window with the Books page, its empty state too, and with the Writs page) use only the five text roles.
- `standalone_test.lua`: no EllesmereUI reference outside the two allowed files.

### `scripts/curseforge.py [--check]`

Writes `docs/curseforge.md`, the CurseForge project description, from `README.md`: blocks between `<!-- curseforge:skip -->` and `<!-- /curseforge:skip -->` are dropped and relative links become `https://github.com/lkshrk/KlausisLittleHelpers` links. The lefthook pre-commit command `curseforge` runs it and stages the file whenever `README.md` is staged. `--check` exits 1 when the file is stale; `curseforge_test.py` (run by `test.sh`) does the same check. The description is pasted into CurseForge by hand, since CurseForge has no API for it.

### Rep Finder data scripts

See [Data and Generators](<Data and Generators.md>) for `scripts/rep-quests.py`, `scripts/rep-rewards.py` and `scripts/foreverdb.py`.

## CI and Release Workflows

### `check.yml` (name `check`)

Triggers: push to `main`, pull requests, manual. `contents: read`, concurrency per ref (cancels older runs except on `main`).

- Job `check`: `ubuntu-26.04`, installs `lua5.1`, `lua-check`, `rsync`, `shellcheck`, runs `scripts/check.sh`, then shellcheck, actionlint and gitleaks. `check.sh` fails when luacheck is missing and `CI` is set.
- Job `package` (needs `check`): checks out with full history, runs the BigWigs packager with `-d` (no upload) and uploads `.release/*.zip` as an artifact kept 14 days.

Actions are pinned by commit SHA.

### `release.yml` (name `release`)

Triggers: `workflow_run` of `check` completed, a pushed tag `X.Y.Z`, manual. Runs are serialized (`concurrency: release`, no cancel).

- Job `gate`: runs for a successful `push` check run (or any tag or manual run). It finds the latest `check` run for the commit through `gh api` and requires `completed` and `success`. If CI is still running it defers to the later `workflow_run` trigger (except for manual runs). It then looks for an `X.Y.Z` tag on `HEAD`, and skips if no tag exists or a GitHub release for it already exists.
- Job `release`: runs only when `gate` found a tag. It uses the `release` environment, `contents: write`, and the BigWigs packager with the secrets `CF_API_KEY`, `WOWI_API_TOKEN`, `WAGO_API_TOKEN` and `GITHUB_OAUTH` (the GitHub token).

### `lefthook.yml`

- `pre-commit` (parallel): `gitleaks git --staged`, `luac5.1 -p` on staged Lua (not `Libs/`), `luacheck` on staged Lua, `scripts/test.sh`, the TOC check, `shellcheck -S warning` on `scripts/*.sh`, `yq` parse of staged YAML, `actionlint` on workflow files (skipped when not installed), and `scripts/curseforge.py` plus `git add docs/curseforge.md` when `README.md` is staged.
- `pre-push`: `scripts/check.sh`.

Run `lefthook install` once per clone. Do not skip hooks with `--no-verify` (project rule).

## Implementation Notes

- **Lint config**: `.luacheckrc` excludes `Libs/**` and `.release/**`, sets `max_line_length = false`, `unused_args = false`. Read-only WoW globals are listed, and the addon's own globals are `KLH`, `KLH_Store`, `SlashCmdList` (legacy globals are retained for tests), `SLASH_KLH1..3`. Test files may use `eq`, `ok`, `find`, `has`, `addon` and the global `ns`.
- **Why tests stub globals**: each test file runs in an environment that falls back to `_G`. The runner restores top-level globals after each file; fields inside shared tables are the test's own job.
- **Stub frames**: `.tools/tests/frames.lua` installs a fake `CreateFrame` and texture, font string and atlas stubs that record points, sizes, colours, alphas and scripts. A font string measures 5 px a character; with `env.realWidths = true` (opt-in, off by default) it measures characters times 0.55 times the font size the string actually has, without colour codes, which is about the real width of each text role. `hub_fixture.lua` builds the hub window and its registry on them, and `repfinder_window_fixture.lua` builds the Reputation page inside it (`Build({ atlases = "all", skinned = true })` returns `win` (the page), `hub` (`KLHHubWindow`), `fm`, `rec`, `R`, `ns`, `env`, `errors`, `ClearErrors()` and `Done()`, which asserts that no error reached the error handler; load it with `setfenv(loadfile(...), getfenv(1))()`). `repfinder_walk.lua` names frames by their parent field (`Label`), classifies rows and controls (`Kind`) and builds allowlists that fail when an entry goes unused (`Allow`).
- **Craft Demand tests**: `recipes_data_test.lua` (the generated recipe data), `craftdemand_config_test.lua` (no gate or formula in the feature's files), `craftdemand_logic_test.lua` (with the formats of `DemandFormat.lua`), `craftdemand_feature_test.lua` (catalog, stepped scan, sections and cells, tooltip block, command, options) and `craftdemand_store_test.lua` (the stored scan's encoding, malformed records, outdated reasons, relative times and the record size for the full catalog), `crafting_store_page_test.lua` (storing, a simulated reload, no rescan on open, each outdated reason on the page), `crafting_cooldown_test.lua` (the cooldown clock tooltip against a stubbed spell cooldown: running, ready, unknown, secret), `crafting_teach_test.lua` (gold a day of failing rows, the teaching item's map marks), `craftdemand_loss_test.lua` (the loss of a row without profit: the negated result text, break-even, unknown, order, tooltip line, storage), `crafting_search_test.lua` (the recipe search: words, delay, counts, opened and locked sections, the empty state, Escape, the clear button, what keeps and what drops the text; the quality colour of names from the data and from the game) and `crafting_page_test.lua` (the Crafting page inside the hub: table, sections and their folds with the migration of the removed hide option, dropdowns, column sorting, modified click, and its hub functions with TradeSkillMaster poisoned); `crafting_page_guards.lua` runs the design, tooltip and layout guards over the page, the column heads against the rows' columns, their label and arrow anchors and the single sort arrow included. The shared parts it uses have their own tests: `ui_tablerow_test.lua`, `ui_filterbutton_test.lua` and the `SetColumns` block of `ui_panel_test.lua`.
- **Hub tests**: `hub_contract_test.lua` (validation, with seeded bad contracts), `hub_rail_test.lua` (rail layout, counts, running block), `hub_window_test.lua` (registry, open, toggle, refresh, Escape, failed builds) and `repfinder_hub_test.lua` (the Reputation section: the view is kept on a repeated `show`, resets only after a real close or a section switch, and a notice retries the build). `repfinder_setup.lua` is the setup `repfinder_test.lua` and `repfinder_hub_test.lua` share. The Today page: `hub_today_page_test.lua` and `hub_today_panels_test.lua` (the page and its fillers, on `today_page_fixture.lua`), `hub_today_lines_test.lua` and `hub_progress_test.lua` (what the Route, Rep Finder and Books report, the cells through a real stat cell at real widths), `hub_factions_test.lua` (the Factions list) and `today_page_guards.lua` (the design, tooltip and layout guards in sparse, typical and full states, every variant and look, including a blank-space check). The Today and Helpers pages: `hub_today_test.lua`, `hub_helpers_test.lua`, `hub_empty_test.lua`, `hub_entries_test.lua` (what each feature reports), `hub_entry_test.lua` and `hub_cheap_test.lua` (no hub function touches Questie or the Rep Finder index, with a seeded violation); `hub_pages_fixture.lua` builds the pages and `hub_pages_guards.lua` runs the design, tooltip and layout guards over them from the three guard tests above (`hub_fixture.lua`'s `Install` takes `noToday` and `noHelpers`). `repfinder_track_test.lua` and `repfinder_givers_button_test.lua` check that the faction page has no Track or Add givers button and that the `repgivers` source still works (`repfinder_window_fixture.lua`'s `Build({ tracker = ..., planner = "ready"|"missing", chosen = ... })`); `route_board_test.lua`, `route_board_flow_test.lua`, `route_current_stop_test.lua`, `route_sources_panel_test.lua`, `route_stoprow_test.lua` and `route_board_guards.lua` the Route board, whose guards `hub_pages_guards.lua` also runs.
- **Writs page fixture**: `.tools/tests/writs_page_fixture.lua` builds the Writs page inside the real hub (`Build({ atlases, skinned, reputation, ... })`, returns `win` (the page), `hub`, `P`, `ns`, `env` and helpers `Search`, `Complete`, `Pick`, `Done`); `writ_files_test.lua` keeps every `Features/WritCrate/` TOC file at 400 lines or fewer, with `WritCrateState.lua` the one listed exception.
- **Books window fixture**: `.tools/tests/books_window_fixture.lua` builds the Books page inside the real hub through `hub_fixture.lua` (`Build({ atlases, skinned, planner, tomtom, noContinent, mapID })`; load it like the Rep Finder one) and returns the page (`win` = `B.window`), `hub`, `hubfx` and the namespace with helpers such as `AllHidden`. `design_walk_lists.lua` holds the allowlists the guards use for it.
- **Test inventory**, by area: farm tracker (`farmlogic`, `farmtracker`), Rep Tracker (`reptracker`, `reptrackerstate`, `reptrackerlogic`, `reptrackerlines`, `reptracker_turnins`, `reptracker_data`, `reptracker_route`), Library Books (`books_data`, `books_logic`, `books_route`, `books_events`, `books_window`), shared helpers (`waypoints`, `ui_layout`, `ui_markbutton`), shared watcher and helpers (`ui_watcher`, `reputation`, `globalpatterns`, `repquests`), Core (`core`, `slash`, `bindings`, `livefeature`, `schema`, `storage`, `storage_contract`, `minimapbutton`), options (`options`, `optionsmodel`, `optionswindow`, `settingsentry`, `widgets`), shared UI (`ui`, `uibutton`, `uifont`, `uilistrow`, `uilooks`, `uiscroll`, `uisection`, `uiskin`, `uistyle`, `uisurfaces`, `uitabs`, `uiwindow`, `palette`, `textures`, `frames`, `windowbutton`), routes (`routegraph`, `routeheap`, `routeopts`, `routeplanner`, `routerows`, `routewindow`, `routesplit`, `routewiring`, `routerestore`, `routeoptions_wiring`, `routepause`, `routemarks`, `routetaxi`, `routefinal`, `route_page_real`, `routequestie`, `routedraw`, `routemix`, `routeadd`, `routesweep`, `route_board`, `route_board_flow`, `route_current_stop`, `route_sources_panel`, `route_stoprow`, `turnin`, `teleports`), writs (`cover`, `plan`, `tiebreak`, `candidates`, `observe`, `planner`, `plannerevents`, `writlearner`, `optimal`, `writdepth`, `writdepthqueue`, `writdepthwiring`, `writuse`, `writhistory`, `writsnapshot`, `writmode_tabs`, `writtarget_skin`, `pricecheck`, `market`, `writplan_pick`, `planner_groups`, `writ_files`, `writs_page`, `writs_components`, `writs_entry`, `writs_hub`, `writs_status_link`, `repfinder_writlink`), Rep Finder (every `repfinder_*` file, listed in [Rep Finder](<Rep Finder.md>)), RestedXP Quest Sync (`questsync`, `questsynccap`), Soulstone Reminder (`soulstone`, `soulstonewiring`, `soulstonecomms`), Layer Change Prompt (`layerprompt`), TustUI XP bar (`xpbar`), data (`data`, `retaildata`), structure and tooling (`standalone`, `typescale`, `ui_button_contract`, `externals`, `check_script`, `runner`).
- `standalone_test.lua` reads the TOC and fails if any Core, Features or Data file it lists mentions `EllesmereUI`, `EUI.` or `EUI_CLIENT_BLOCKED`, except `Features/TustUIXPBar/TustUIXPBar.lua` and `Core/Skin.lua`.
- `renovate.json5` configures dependency updates.

## Dependencies

- Required locally: `bash`, `lua5.1`, `luac5.1`, `python3` (the Python tests in `test.sh`), `git`, `svn` (libraries), `rsync` (sync).
- Optional: `luacheck`, `lefthook`, `gitleaks`, `shellcheck`, `yq`, `actionlint`, `rsvg-convert` (icons), `gh` (release workflow runs it in CI).
- CI: GitHub Actions, BigWigs packager.

## Testing

The tests themselves are described per component in the other deep-dive files. CI runs the same `scripts/check.sh` as the pre-push hook.

## Potential Improvements

- The map markers and route lines are only covered through pure helpers and stubbed HereBeDragons; the stub frames cover the windows but not what the game draws.
- `sync.sh` and `errors.sh` default to a fixed `WOW_DIR` path on one machine. Both print an error when the folder or SavedVariables are missing, but the path itself is not discoverable.

The options model, widgets and settings window have dedicated offline tests, alongside the feature options tree tests.


## Storage schema checks

`scripts/check.sh` runs the offline suite, including `schema_test.lua`, `storage_test.lua` and `storage_contract_test.lua`. The contract migrates synthetic fixtures from every declared version through the current target and checks registered steps and fixture verifiers. Add consecutive migration steps and a synthetic fixture with a meaningful verifier for each new version; retain older steps and fixtures. Never use real SavedVariables as fixtures. These checks do not prove fixture completeness, migration semantics or in-game persistence; add behavior tests and verify relevant changes in game.
