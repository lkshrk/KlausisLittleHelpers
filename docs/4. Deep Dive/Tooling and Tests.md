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
| `scripts/sync.sh` | Copies the addon and its load-on-demand folders into the live AddOns folders. |
| `scripts/errors.sh` | Prints `!BugGrabber` errors. |
| `scripts/ui-source.sh` | Clones and searches Blizzard's UI source, and fetches the WoW API annotations for the editor. |
| `scripts/release.sh` | Pushes the branch, waits for CI, then tags the release. |
| `scripts/release-squash.py`, `scripts/klhrelease/` | Squashes the commits since the last tag into one commit per topic from a plan (see Preparing a release). |
| `scripts/release-notes.py` | Writes `CHANGELOG.md` from the release commits; `--check` exits 1 when it is stale. |
| `scripts/taxi-data.py`, `scripts/writ-data.py` | Data generators (see [Data and Generators](<Data and Generators.md>)). |
| `scripts/rep-quests.py`, `scripts/rep_quests_readers.py` | Rep Finder report of open reputation quests and a per-faction quest list (see [Data and Generators](<Data and Generators.md>)). |
| `scripts/rep-rewards.py`, `scripts/rep_rewards_sources.py`, `scripts/rep_rewards_evidence.py` | Rep Finder reward catalog updater, its sourced tables and its reviewed evidence. |
| `scripts/foreverdb.py`, `scripts/foreverdb_client.py` | Cached ForeverDB.net lookups. |
| `scripts/books-check.py` | `python3 -I scripts/books-check.py <QuestieDB_Forever.toc>` compares quest, item, object and object spawns in `Features/Books/Data/Books.lua` with the installed QuestieDB (read only). Prints one line per difference and exits 1 on any (see `docs/books.md`). |
| `scripts/media/*.svg` | Sources of the PNG icons in `Media/`. |
| `.tools/check-toc.lua`, `.tools/errors.lua` | Lua helpers for `check.sh` and `errors.sh`. |
| `.tools/tests/run.lua`, the `*_test.lua` and `*_test.py` files | Test runner and tests. |
| `.tools/tests/frames.lua`, `hub_fixture.lua`, `hub_pages_fixture.lua`, `hub_pages_guards.lua`, `hub_walk_lists.lua`, `repfinder_givers_load.lua`, `route_page_fixture.lua`, `route_board_guards.lua`, `crafting_page_fixture.lua`, `crafting_page_guards.lua`, `bossnotes_page_fixture.lua`, `bossnotes_page_guards.lua`, `craftdemand_kit.lua`, `layout_fixture.lua`, `layout_parts_guards.lua`, `hub_grid.lua`, `hub_grid_rect.lua`, `walk_controls.lua`, `repfinder_books_walk.lua`, `writs_page_fixture.lua`, `writs_page_guards.lua`, `repfinder_setup.lua`, `repfinder_window_fixture.lua`, `repfinder_walk.lua`, `routefiles.lua`, `fixtures/` | Shared test helpers and fixtures. |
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

`.tools/tests/run.lua` loads each test file into its own environment. The environment inherits `_G` and adds `eq(a, b, msg)`, `ok(cond, msg)`, `find(list, field, value, pred)`, `has(...)`, a fresh `ns = { Data = {} }`, and `addon(path)`, which runs a repository file with `("KlausisLittleHelpers", ns)` as its varargs (`Core/Core.lua` also loads `Core/Schema.lua` first; the shared Core modules such as `ns.Plain`, `ns.Bags` and `ns.Prices` are preloaded when missing), and `addonInto(path, namespace)`, the same into a namespace the test builds itself. Failures print `FAIL ...` to stderr; every failing assertion in a file is reported, then the runner exits with 1. Success prints `PASS <files> files, <assertions> assertions`.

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

### `scripts/ui-sim.sh setup|test [client]`, `shots [client] [--eui] [--addons] [page ...]`, `store [--save | --plain | --addons] [page ...]`

Runs KLH in [wow-ui-sim](https://github.com/Osso/wow-ui-sim), a simulated client that loads Blizzard's real interface code. The version and checksums are pinned in the script; everything lives in `~/.cache/klh/ui-sim/` (`KLH_UI_SIM_DIR`), nothing of it in the repository. Locally each run is boxed in with bubblewrap: no network outside `setup`, no home folder, only `Data`, `.build.info` and `.product.db` of the game folder, read only.

- **`setup`**: downloads the simulator, then the interface code (retail: Blizzard's CDN; Forever: the pinned commit of the public mirror).
- **`test`**: every file in `.tools/ui-sim/tests/` on both clients, and on Forever a second run with stand-in addons, about 40 s. It fails on any Lua error of KLH, also one in a timer or while a file loads, which reach only the log, and on a UI file its tests barely use (Coverage below). It needs no game install; CI runs it.
  - `01-login.lua`: the chat hint on entering a raid, before any other test touches KLH.
  - `pages.lua`: every hub and settings page opens, the slash command, the Boss Notes preview and switch.
  - `raid.lua`: Boss Notes in a raid: entering, areas, pull, wipe, kill, lockout, arrows, closing, difficulty, the fight and combat settings, leaving and coming back.
  - `group.lua`: Soulstone Reminder, the steps of the Conjured Trade key and Rep Tracker (both Forever only), icon search, the Features page's "Turn on".
  - `helpers.lua`: Mail Keep, Layer Change Prompt, Farm Tracker.
  - `sweeps.lua`: changes every toggle, slider and menu setting and puts it back; clicks every button on every hub page.
- **`shots`**: draws pages with the game's own fonts and art to `~/.cache/klh/ui-sim/out/<client>[-eui][-addons]-<page>.png` and runs `scripts/ui-sim-lint.py` over their frames: Lua errors, cut-off text, text outside the window or over other text, two lines close together. It needs the installed game, so it is local only. `--eui` adds the installed EllesmereUI. Look at the pictures before syncing a change to the UI; the lint does not judge looks.
- **Coverage**: `test` records every KLH function that runs and `scripts/ui-sim-coverage.py` compares it with the functions `luac5.1 -l` finds in each UI file (`UI/`, `Core/Hub/`, `Core/Widgets/`, and any file that builds buttons, text, textures or a component of `Core/UI/`; new files count before they are committed). A file below half fails unless `EXCEPTIONS` names it with a reason, and an exception fails once its file is covered. Functions that ran only while the addon loaded do not count. `--list` on a test log prints every file's share. Test: `ui_sim_coverage_test.py`.
- **`--addons`** (`shots`, `store`): adds the installed Questie, QuestieDB, TomTom, Auctionator and TradeSkillMaster. The simulator ignores the `_Forever` TOC suffix, so the staged copy renames those files. Pictures show only KLH's windows (`K.Alone`), since first-run windows of Questie and EllesmereUI would cover them.
- **`store`**: the CurseForge and Wago pictures, Forever only, into `~/.cache/klh/ui-sim/out/store/`, with the current set committed in `docs/screenshots/`, numbered in upload order (`docs` stays out of the package); `--save` redraws them there and writes only pictures that changed. All are drawn with the installed EllesmereUI. `--plain` draws them without it, to check KLH's own look. The page name `rewards` draws a faction's Rewards view, for checking only. `scripts/ui-sim-lint.py --strict` checks every picture first: cut-off or overlapping text, doubled lines, missing icons, placeholder names and errors in the log; one with a finding is not saved and the command exits 1 (`ui_sim_lint_test.py` plants each fault). It keeps `11-bossnotes-window.png` unless `KLH_UI_SIM_PROGRAM` names the folder of a simulator that draws its colours. Drawing all takes about 40 s (`K.SCENES` in `.tools/ui-sim/store.lua`). Besides EllesmereUI they need only the game's art: the stand-in addons supply quests and prices, `--addons` uses the installed Questie, TradeSkillMaster and Auctionator instead. The sample character, sessions, plan and icon list are in `.tools/ui-sim/samples.lua` (`K.Samples`), real item names and icons in `items.lua`, real quests in `addons/Questie/Quests.lua`; standings, progress and prices are made up. `tests-addons/a-scenes.lua` runs every scene and checks what it shows, so a new scene needs an entry there. An item missing from `items.lua` prints `KLHITEM <id>` to the scene's log. Simulator 0.1.42 draws notes with icons in one colour and typed search text over the magnifier.

- **Stand-in addons**: `.tools/ui-sim/addons/` holds tiny Questie, TradeSkillMaster and Auctionator folders with made-up quests and prices. The second Forever run loads them with `tests/pages.lua`, `tests/sweeps.lua` and everything in `.tools/ui-sim/tests-addons/`, so Route, Crafting, quest details and the Writ Planner are tested without the real addons. A test that needs one of these addons goes in `tests-addons/`. The two runs go side by side, in CI one after the other. `kit.lua` also stands in for the icon list the simulator lacks (four icons).

Each simulator run has a time limit of 90 seconds, 240 in CI (`KLH_UI_SIM_LIMIT` overrides it). A run that hits it is reported as "stopped after ... s" and the coverage check is skipped, since code the run never reached would count as untested. Test: `ui_sim_limit_test.py`.

Page names: a hub section id, `bossnotes-window` or `settings-<page id>`. `.tools/ui-sim/kit.lua` holds the helpers and loads first: time stands still until `KLHSim.Pump(seconds)`. Write tests with `K.Test`, `K.True` and `K.Equal`, whose last argument names the case; the simulator's own `assert*` functions drop such a message. `K.HoverAll(root, what)` hovers everything shown under a frame. `K.Stub(owner, key, value)` replaces what the simulator cannot supply (the instance map id, roles, loot, auras of others) until the test ends; `K.Later(fn)` cleans up, also after a failure. So these tests prove how KLH reacts, not what the real game reports. `A_Admin.SetPartySize(10)` makes a raid group.

The simulator's own GitHub Action is not used: it runs a retail-only image with one addon folder, and KLH needs Forever and its load-on-demand folders.

Limits: the Route page needs Questie; the icon list is empty, so Icon Search shows no icons; speed says nothing about the game. Simulated retail does not know the `camelot` game type, so the staged retail TOCs leave those files out. More than two pictures at once run out of memory and hang.

### `scripts/ui-source.sh update | grep <regex> [live|forever]`

`update` clones or refreshes `https://github.com/Gethe/wow-ui-source` (branches `live` and `forever`, depth 1) into `~/.local/share/wow/` (override with `WOW_UI_SOURCE`), and `https://github.com/Ketho/vscode-wow-api` into `~/.local/share/wow/vscode-wow-api`, whose `Annotations` folder `.luarc.json` uses for WoW globals. `grep` searches `*.lua` and `*.xml` under `Interface/` and shows the first 200 hits.

### `scripts/release.sh major|minor|patch|X.Y.Z`

1. Must be on a branch. Pulls fast-forward only when the tree is clean, else checks that the branch is not behind `origin`.
2. Offers to commit remaining changes as a release prep commit (default message "chore: prepare release").
3. Re-checks `origin` and computes the next version from the latest `X.Y.Z` tag (SemVer without a `v` prefix, starting at `0.0.0`; a `v` given on the command line is dropped). Refuses an existing local or remote tag.
4. Asks for confirmation, pushes the branch, and waits up to 30 minutes for the `check` workflow on that commit (needs `gh`).
5. When CI passes, creates an annotated tag on the commit, pushes it and prints the Actions URL; the tag push starts the release workflow. When CI fails, nothing is tagged: fix it, or rerun the job, and run the script again with the same version. Test: `release_script_test.py`.

### Preparing a release

The `klh-release` skill (`.claude/skills/klh-release/SKILL.md`) drives it after one approval of the plan, changelog and version, then runs `scripts/release.sh`, waits for CI and the published release, and deletes the backup branch.

`python3 -I scripts/release-squash.py <plan.json> [--apply]` reads a plan `{"base": "<last tag>", "head": "<sha>", "branch": "<name>", "topics": [{"subject", "body", "player": true|false, "commits": ["<sha>", ...]}]}`. It refuses (exit 2, one line per problem) when `base` is not the latest tag, HEAD or the branch differ from the plan, the tree is dirty, the range holds a merge or a pushed commit, a commit of `base..head` is in no topic or in several, a subject is empty, multi-line or above 72 characters, a body is empty, text is not ASCII, or `Libs/` has no fetched libraries. It then builds the new history in a temporary `git clone --shared` checked out at `base`, with the repository's hooks folder and its `user.*`, `gpg.*` and `commit.gpgsign` config, the gitignored `Libs/` folders copied in, and no inherited `GIT_DIR`, so a hook that runs an old test cannot reach the real repository; the new head is fetched back for the tree check, and a build that changed the real `.git/config` restores it and fails. Topics in the order of their last commit, commits inside a topic in their original order, each topic committed with the full pre-commit hooks and the author of its last commit. It prints `ok <subject>` or `FAILED <subject>: <error>` per topic and `tree: identical|differs`, and exits 1 on a failure or a different tree. `--apply` also refuses an existing backup branch; after the build it checks the plan again (HEAD, branch, clean tree), moves the branch with `git update-ref` against the old head (nothing moves when HEAD changed during the build), only then creates `backup/pre-release-<tag>-<old head>` at the old head, and prints `backup: <name>` and the new commits. A git error prints one `error:` line. Non-player topics get the trailer `Release-Notes: skip`.

`python3 -I scripts/release-notes.py [--check]` writes `CHANGELOG.md` from the commits since the last tag: `# What's new`, then the bullet lines of the commits without `Release-Notes: skip` in two lists: `## Features`, and `## Bug fixes` for bullets starting with "Fixed:" (the word dropped); other body lines are not printed, and the plan check refuses them in a player topic; a final paragraph is dropped as trailers only when every line starts with a known key (`Release-Notes`, `Signed-off-by`, `Co-authored-by`, `Reviewed-by`, `Acked-by`, `Fixes`, `Change-Id`). `--check` exits 1 when the file is stale and 2 on a git error; `scripts/test.sh` does not run it, the skill does.

### Design guards

Each guard proves itself on a seeded violation inside its test, and names every exception with a reason; an exception that nothing matches fails as stale.

| Guard | What it enforces |
| --- | --- |
| `.tools/tests/run.lua` (`runner_test.lua`) | every test file starts from the same globals (see `scripts/test.sh` above) |
| `repfinder_design_walk_test.lua` | button sizes and templates, hover washes, the alpha scale, atlas sizes, texture fallbacks, where the done check and lock may appear |
| `repfinder_tooltip_shape_test.lua` | action, data and plain tooltip shapes, and where the game's item tooltip may appear |
| `repfinder_layout_constants_test.lua` | edges, gaps and heights from `UI.Layout` / `R.UI.Layout` on the rail, the Reputation page and the Books page |
| `hub_grid_test.lua`, `hub_grid_gaps_test.lua`, `hub_grid_sections_test.lua` | the Board grid, panels, band and vertical rhythm of every hub section |
| `textures_test.lua` | atlas native sizes, plain fallbacks, our own media, no hard-coded texture paths |
| `settings_walk_test.lua` | every settings page, plain and themed: grid and value-row positions, the 30 px pitch, label fit, 22 px stretch buttons, the row hover wash, the alpha scale, slider parts, one dropdown arrow |
| `ui_button_contract_test.lua` | stretch buttons at 22 px, icon buttons at 16 or 20 px |
| `repfinder_literals_test.lua` | no literal alphas or text colours |
| `typescale_test.lua` | no font call outside `UI.Style`, only the five text roles |
| `ui_watcher_test.lua` | the watcher's item row wash and gold summary tooltip titles |
| `standalone_test.lua` | no EllesmereUI reference outside the two allowed files |

The design walk, tooltip shape and layout constants tests are "the three guards". Besides the hub window they run, through guard files, over every hub page:

- `hub_pages_guards.lua` over the Tracking page built by `hub_pages_fixture.lua` (every row kind: running, off, gated, failed; the hover wash and the Start tooltips). It also runs `route_board_guards.lua`, `writs_page_guards.lua`, `crafting_page_guards.lua` and `bossnotes_page_guards.lua`.
- `writs_page_guards.lua` over the Writs page from `writs_page_fixture.lua` (all atlases, none, themed; idle, adding up, options, an option picked, a group folded, away from the AH, plus the empty state without Auctionator), with its allowlists in the same file: option rows and zone headers are `HEADER_H` high, and the amount host and the standing arrow are the listed raw controls. Its layout guard checks the controls at `PAD`, the rule `ROW_GAP` below them, two `COLUMN_W` (378 px) columns with `COLUMN_GAP` between and `BOTTOM` under them, and the option, header and line gaps.
- `crafting_page_guards.lua` over the Crafting page from `crafting_page_fixture.lua` (see the Craft Demand page).
- `bossnotes_page_guards.lua` over the Boss Notes page from `bossnotes_page_fixture.lua` (all atlases, none, themed; states typical, empty and folded).
- `layout_parts_guards.lua` over the layout fixture (below).

#### Design walk (`repfinder_design_walk_test.lua`)

It walks `KLHHubWindow` (its rail, with the running block full, and the Reputation page) with every atlas, with none and themed, in the quests and rewards views. The hub's allowlist entries are in `.tools/tests/hub_walk_lists.lua`. Every window goes through one `Walk(fx, lists, run, ...)`, each with its own allowlists (the Books ones in `design_walk_lists.lua`). It checks:

- every labelled button is a 22 px `UIMenuButtonStretchTemplate` button; a raw 22 px button is a page arrow or the search host; an icon button is 16 or 20 px; any other button is a listed row or control at its size (`walk_controls.lua` holds the `CONTROL_OK` size predicates by control kind);
- every hover wash is white at `UI.HOVER_ALPHA` over the full frame and clears on leave; a selection is at `UI.SELECTED_ALPHA`;
- every region and fill alpha is on the scale: 0, 1, `HOVER`, `RULE`, `IDLE`, `DISABLED`, `TILE`, `SELECTED`, `TRACK`;
- no atlas is drawn above its native size;
- no shown texture is blank or keeps the previous name's art, and a requested name that does not resolve shows a plain colour or nothing, never a file or atlas;
- the done check and the lock appear only in their listed places, keyed by owner row or parent field (`left.countIcon`, `reqLines[].status`, `detail.stateIcon`); the Hide completed eye never falls back to the done check;
- icon buttons dim to `UI.DISABLED_ALPHA` and idle at 1 or `UI.IDLE_ALPHA`, and a stretch button's face dims with `SetActive(false)`.

The same checks walk the Books page inside `KLHHubWindow` from `books_window_fixture.lua` with every atlas, with none, themed, without TomTom and without the route planner, each in three states: `fx.Mixed()` (a handed-in, an in-log and an in-bags book and an open hint block), `fx.AllHidden()` (the empty state), then every book handed in and shown. Book rows are 36 px, the done check appears only on `bookRow.icon`, `header.countIcon` and `zoneHeader.status`, and the mark control and the eye toggle carry the two faces.

`repfinder_walk.lua` names frames by their field (`Label`), classifies rows and controls (`Kind`) and builds allowlists that fail when an entry goes unused (`Allow`). It knows the kinds:

- `railRunning`: a hub rail running entry (`o.SetEntry`), a row kind, 149x36, listed in `hub_walk_lists.lua`;
- `railMore`: the "+N more" slot (`o.isMore`), a row kind, 149 x `HEADER_H`, listed there, with a seeded oversize violation in `hub_walk_seeds.lua`;
- `twoLineRow`, `panel`, `titleBand` and `factLine` (`factLine` is listed first, before `alsoLabel`, which a fact line would otherwise match).

#### Tooltip shapes (`repfinder_tooltip_shape_test.lua`)

It hovers every frame of the hub window (plain, themed, cut text forced, without TomTom, rewards view):

- an action's tooltip is a gold verb and grey lines;
- a data tooltip is a gold subject and at least one white line; grey lines are allowed as secondary lines, and a title with only grey lines is flagged, except the listed `priceToken` (a money price's gold unit and its grey base hint);
- a row's tooltip starts gold, and a row's own icon or stretch control (star, chain icon) follows the action rule;
- a plain tooltip only on the listed overflow and state-word hits;
- the game's item tooltip only on item entries, reward rows and price parts.

It also hovers the Books page inside the hub (plain, themed, without the planner; a hint open, cut text forced, without TomTom, the empty state) with no plain or item tooltip allowed; a book row is a row, and its pin follows the action rule. The Writs page is hovered too (all atlases, themed).

#### Layout constants (`repfinder_layout_constants_test.lua`)

- **Hub rail**: the first label at `PAD`, labels at `LABEL_X`, a line `ROW_GAP` below its label, lines stacked, a group `GROUP_GAP` after the previous one. The running block is checked in `rail_layout_guards.lua` with seeded violations: entries 36 high, stacked with no gap at x 0, at most two; the block's bottom (the "+N more" slot when shown, else the lowest entry) at `BOTTOM`; the "+N more" text at `LABEL_X` inside its 26 px slot; the heading `ROW_GAP` above the top entry; the block clear of the section lines.
- **Page host**: x 150, 800x470.
- **Reputation page**: content edges at `Layout.PAD`, bottoms at `Layout.BOTTOM`; header labels, the no-match line and the count icon at `Layout.LABEL_X`; headers at `Layout.HEADER_H`; nav gaps `Layout.NAV_GAP`. In the overview, quest list and rewards a header follows the previous group's last line, or a collapsed header, by exactly `GROUP_GAP`, a line follows a header or another line by `ROW_GAP`, and quest rows, chain steps and the Also label stack with no gap. Passes include a collapsed kind, zone and standing, the empty Favourites hint and a repeatables-only faction.
- **Books page** (`BookEdges` in `.tools/tests/books_layout_edges.lua`, with seeded violations): the list at `PAD`, 392 wide, its bottom at `BOTTOM`; the detail pane one `PAD` right of it, down to `-PAD` and `BOTTOM`; the count icon at `PAD + LABEL_X`; the hide toggle and the rule at `PAD`; headers at `HEADER_H` with labels at `LABEL_X`. In the book list a header follows by `GROUP_GAP`, a row by `ROW_GAP`, and the hint block sits at the pane's top-left. Passes with a hint open, a collapsed continent and the empty state (centred on `emptyArea`).

#### Grid guard (`hub_grid.lua`, `hub_grid_rect.lua`, `hub_grid_rhythm.lua`)

`hub_grid_test.lua` and `hub_grid_gaps_test.lua` prove every check on a seeded violation. Every Board page must pass it.

- `G.Rect(o, page)` (in `hub_grid_rect.lua`) resolves a frame's `SetPoint` chain to page coordinates, or returns `nil, why` for no anchor, no size, a cycle, an anchor outside the page, a zero or negative size or a scale other than 1.
- `G.Slots` checks every frame with a `gridSlot` against `UI.Grid.Rect`; a slot outside 12 columns by 6 tracks fails too.
- `G.Cover` checks that every column and track is covered exactly once.
- `G.Clipped` checks that a body's own children end inside it.
- `G.Thumbs` checks the real extent of a scroll panel's content.
- `G.Inside` checks that header, body and footer parts stay inside their own rect, and that any other direct panel child but the fill, rule and empty state stays inside the body. The inside of a `SearchBoxTemplate` box is not judged, only the box.
- `G.Band` checks the title band: bounds from `UI.Grid`, no overlap among actions, title and summary. Labelled buttons: any number marked `bandTab`, at most three marked `bandDropdown` (set where the button opens a `UI.DropdownMenu`), and at most one other.
- `G.PanelRhythm(panel, page, UI, allow)` and `G.Rhythm(page, UI, allow)` (in `hub_grid_rhythm.lua`) return findings and the number of gaps examined. A shown body child's predecessor is the child whose bottom is at or above its top, with overlapping x ranges and the lowest bottom; the gap is `ROW_GAP`, `GROUP_GAP` before a zone header, or an `allow` entry `<panel>: <label> after <label>` with a reason. A child with no predecessor sits at y 0, or `<panel>: <label> at top` is allowed. A child whose `x - stackX` is no column origin of its stacked panel (for a hand-placed body: differs from its predecessor's) is "off its column", once per child, and two children with intersecting boxes "overlap". Labels are the walk kind, else `gridName`, else the field name, else the frame kind. Stale entries fail. It works for column stacks and hand-placed bodies alike.
- `G.Check(page, UI, allow, rhythm)` runs all of them plus the rhythm, and flags a missing band and any shown page child that is neither a panel nor the band, unless `allow` names it with a reason. A page with no `gridSlot` frame reports "no grid panels".
- `G.Judge(id, page, UI, exempt, rhythm)` is the one call per page, with the rhythm allowlist. It also reports "<panel>: no gaps examined" for a panel of two or more children with none (unless `<panel>: no gaps` is allowed), "<panel>: no shown children" for a shown body with none (unless `<panel>: empty` is allowed) and "<panel>: body unresolved" for a body it cannot resolve. An exempt page must fail the grid; one that passes is a stale exemption.

`hub_grid_sections_test.lua` opens every section of `ns.Hub.Sections()` in the fixture that builds its real page (`hub_pages_fixture` for `helpers`, `repfinder_window_fixture`, `books_window_fixture`, `route_page_fixture`, `crafting_page_fixture`) and runs `G.Judge` on it. Another fixture's stand-in of a real id is skipped, and so is `hub_fixture`'s `other`, through a stale-checked list. The rhythm allowlist is empty.

Exemptions: `reputation` (permanent). `today`, `books`, `route` and `crafting` pass. The Writ & Crate Planner has its own window and no hub section. An unknown section must be on the grid, and a page phase removes its entry when its page passes.

The grid test also runs the layout fixture with every atlas, with none, themed, and with real text widths: `.tools/tests/frames.lua` with `env.realWidths = true` (opt-in) measures characters x 0.55 x the string's font size, colour codes stripped; the default is 5 px a character.

#### Layout fixture and part guards

`layout_fixture.lua` (`Build({ atlases, themed, realWidths, state = "typical"|"sparse"|"full"|"variant" })`, `fx.SetState`, `fx.page` with `band`, `panels` and `cells`, each panel's `gridName`) builds the test-only `layout` hub section out of the six shared parts on the 6/6 map: a done-check row, a tinted icon with a red line 2 and three tools, a bar row; fact lines in two columns with an indented first line (sparse); a long band title and panel count (full); plain sample frames in the cells. `reputation` is the one listed grid exemption there.

`layout_parts_guards.lua` (`Design`, `Tooltips`, `Layout`, called by the design walk, tooltip shape and layout constants tests) runs the three guards over that page (all atlases, none, themed; states typical, sparse, full, variant) with its own allowlists:

- controls `twoLineRow` (36 or 26 px) and `zoneHeader`;
- plain tooltips `summaryHit`, `titleHit`, `rows[]` (a fact line's cut label or value) and `cells[]` (a cell without a section);
- every scrolling panel with two-line rows is hovered with cut text and no plain allowlist in each state, and each of the part kinds must show at least one tooltip;
- the design walk's `meaning` list allows `done:twoLineRow.icon`.

It checks every panel through `PanelProblems` in `layout_panel_checks.lua`: `G.PanelRhythm` of its body; every stacked row shown, in the body and in its column or span with the stack's heights; the first row of each column at y 0 and its column x plus `stackX`; header, rule, footer and tools; hidden and unparented rows are flagged. It also checks the band at (14, -8), 772x32, with its shown actions (`band:Actions()`) right-anchored 8 px apart (the Route page's Plan route too), and the three cells (width and x from `BodyWidth()` and `Grid.GUTTER`, height `BodyHeight()`, rule hidden on the first). It runs plain, themed and with real text widths (`realWidths`), with a seeded off-column first row.

The literals, button-contract and typescale scans cover the board part files: `Grid`, `TitleBand`, `Panel`, `TwoLineRow`, `TableRow`, `FilterButton`, `FactLine`.

#### Scans

- `textures_test.lua`: every atlas entry declares `atlasNative` or `atlasDims` unless it is listed stretch art; every entry without a `file` names its plain fallback; addon media is ours and exists; and no Rep Finder, Books (outside `Features/Books/Data/`), `Features/WritCrate/UI/`, `Core/Hub` or `Core/UI` file hard-codes a texture path, atlas literal or file id. `loreBook` declares `atlasDims` 36x31.
- `ui_button_contract_test.lua`: every `Style.Button` call in the Rep Finder uses the stretch template (resolving file locals), no height but 22 and no `tab`; every `UI.IconButton` call there is 16 or 20 px with an icon no larger. Raw buttons elsewhere are counted per file. The scan covers `Features/Books/` (the Route button and the row pin) and `Features/WritCrate/UI/` (the option rows and the amount box host) too.
- `repfinder_literals_test.lua` scans `Core/UI.lua`, `Core/UI/`, `Core/Hub/`, the Rep Finder UI, `Features/Books/UI/`, `Features/WritCrate/UI/` and `Features/RepTracker/` for literal alphas (`SetAlpha`, the alpha of `SetColorTexture`, `SetVertexColor`, `SetStatusBarColor`, `SetColor`, `UI.Solid`, `UI.Border`, `UI.Fill`), `*_ALPHA`/`*_WASH` number constants and literal `SetTextColor` colours; the primary button is listed.
- `typescale_test.lua`: no font call outside `UI.Style` in the Rep Finder, `Features/Books/`, `Features/WritCrate/UI/`, `Core/Hub/` and `Core/UI`, and the built windows (the hub window with the Books page, its empty state too, and with the Writs page) use only the five text roles.
- `ui_watcher_test.lua`: an item row's hover wash is white at `UI.HOVER_ALPHA` over the full row on the HIGHLIGHT layer (never locked on), and every summary tooltip with a title starts gold, with a seeded white title that must be flagged.
- `standalone_test.lua`: no EllesmereUI reference outside the two allowed files.
- `toc_gating_test.lua`: every file of a feature that `ns.FEATURE_CLIENTS` marks `"forever"` carries `[AllowLoadGameType camelot]` in the TOC (retail never compiles it), no gated file belongs to an `"all"` feature, and no ungated file reads an `ns` table that only gated files define (listed guarded reads excepted; seeded by the TOC itself). `check-toc.lua` and the TOC-reading tests strip the tag.

### `scripts/curseforge.py [--check]`

Writes `docs/curseforge.md`, the CurseForge project description, from `README.md`: blocks between `<!-- curseforge:skip -->` and `<!-- /curseforge:skip -->` are dropped and relative links become `https://github.com/lkshrk/KlausisLittleHelpers` links. The lefthook pre-commit command `curseforge` runs it and stages the file whenever `README.md` is staged. `--check` exits 1 when the file is stale; `curseforge_test.py` (run by `test.sh`) does the same check. The description is pasted into CurseForge by hand, since CurseForge has no API for it.

### Rep Finder data scripts

See [Data and Generators](<Data and Generators.md>) for `scripts/rep-quests.py`, `scripts/rep-rewards.py` and `scripts/foreverdb.py`.

## CI and Release Workflows

### `check.yml` (name `check`)

Triggers: push to `main`, pull requests, manual. `contents: read`, concurrency per ref (cancels older runs except on `main`).

- Job `check`: `ubuntu-26.04`, installs `lua5.1`, `lua-check`, `rsync`, `shellcheck`, runs `scripts/check.sh`, then shellcheck, actionlint and gitleaks. `check.sh` fails when luacheck is missing and `CI` is set.
- Job `ui-sim`, once per client in parallel: `scripts/ui-sim.sh setup` and `test`, `~/.cache/klh/ui-sim` cached by the hash of the script. It skips a client when the files that client loads already passed: `scripts/ui-sim-inputs.py <client>` hashes them (TOC gates decide; a file without a known gate counts for both; `--list` shows them), and a passed run leaves a small cache entry under that hash. A failed run leaves none, so it is tested again until it passes. Starting the workflow by hand tests both.
- Job `package` (needs `check` and `ui-sim`): checks out with full history, runs the BigWigs packager with `-d` (no upload) and uploads `.release/*.zip` as an artifact kept 14 days.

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
- **Stub frames**: `.tools/tests/frames.lua` installs a fake `CreateFrame` and texture, font string and atlas stubs that record points, sizes, colours, alphas and scripts. A font string measures 5 px a character; with `env.realWidths = true` (opt-in, off by default) it measures characters times 0.55 times the font size the string actually has, without colour codes, which is about the real width of each text role. `hub_fixture.lua` builds the hub window and its registry on them, and `repfinder_window_fixture.lua` builds the Reputation page inside it (`Build({ atlases = "all", themed = true })` returns `win` (the page), `hub` (`KLHHubWindow`), `fm`, `rec`, `R`, `ns`, `env`, `errors`, `ClearErrors()` and `Done()`, which asserts that no error reached the error handler; load it with `setfenv(loadfile(...), getfenv(1))()`). `repfinder_walk.lua` names frames by their parent field (`Label`), classifies rows and controls (`Kind`) and builds allowlists that fail when an entry goes unused (`Allow`).
- **Craft Demand tests**: `recipes_data_test.lua` (the generated recipe data), `craftdemand_config_test.lua` (no gate or formula in the feature's files), `craftdemand_logic_test.lua` (with the formats of `DemandFormat.lua`), `craftdemand_feature_test.lua` (catalog, stepped scan, sections and cells, tooltip block, command, options) and `craftdemand_store_test.lua` (the stored scan's encoding, malformed records, outdated reasons, relative times and the record size for the full catalog), `crafting_store_page_test.lua` (storing, a simulated reload, no rescan on open, each outdated reason on the page), `crafting_cooldown_test.lua` (the cooldown clock tooltip against a stubbed spell cooldown: running, ready, unknown, secret), `crafting_teach_test.lua` (gold a day of failing rows, the teaching item's map marks), `craftdemand_loss_test.lua` (the loss of a row without profit: the negated result text, break-even, unknown, order, tooltip line, storage), `crafting_search_test.lua` (the recipe search: words, delay, counts, opened and locked sections, the empty state, Escape, the clear button, what keeps and what drops the text; the quality colour of names from the data and from the game) and `crafting_page_test.lua` (the Crafting page inside the hub: table, sections and their folds with the migration of the removed hide option, dropdowns, column sorting, modified click, and its hub functions with TradeSkillMaster poisoned); `crafting_page_guards.lua` runs the design, tooltip and layout guards over the page, the column heads against the rows' columns, their label and arrow anchors and the single sort arrow included. The shared parts it uses have their own tests: `ui_tablerow_test.lua`, `ui_filterbutton_test.lua` and the `SetColumns` block of `ui_panel_test.lua`.
- **Hub tests**: `hub_contract_test.lua` (validation, with seeded bad contracts), `hub_rail_test.lua` (rail layout, counts, running block), `hub_window_test.lua` (registry, open, toggle, refresh, Escape, failed builds) and `repfinder_hub_test.lua` (the Reputation section: the view is kept on a repeated `show`, resets only after a real close or a section switch, and a notice retries the build). `repfinder_setup.lua` is the setup `repfinder_test.lua` and `repfinder_hub_test.lua` share. The Tracking page and the entries: `hub_order_test.lua`, `hub_helpers_test.lua`, `hub_empty_test.lua`, `hub_entries_test.lua` (what each feature reports), `hub_entry_test.lua` and `hub_cheap_test.lua` (no hub function touches Questie or the Rep Finder index, with a seeded violation); `hub_pages_fixture.lua` builds the pages and `hub_pages_guards.lua` runs the design, tooltip and layout guards over them from the three guard tests above (`hub_fixture.lua`'s `Install` takes `noHelpers`). `repfinder_track_test.lua` and `repfinder_givers_button_test.lua` check that the faction page has no Track or Add givers button and that the `repgivers` source still works (`repfinder_window_fixture.lua`'s `Build({ tracker = ..., planner = "ready"|"missing", chosen = ... })`); `route_board_test.lua`, `route_board_flow_test.lua`, `route_current_stop_test.lua`, `route_sources_panel_test.lua`, `route_stoprow_test.lua` and `route_board_guards.lua` the Route board, whose guards `hub_pages_guards.lua` also runs.
- **Writs page fixture**: `.tools/tests/writs_page_fixture.lua` builds the Writs page inside the real hub (`Build({ atlases, themed, reputation, ... })`, returns `win` (the page), `hub`, `P`, `ns`, `env` and helpers `Search`, `Complete`, `Pick`, `Done`); `writ_files_test.lua` keeps every `Features/WritCrate/` TOC file at 400 lines or fewer, with `WritCrateState.lua` the one listed exception.
- **Books window fixture**: `.tools/tests/books_window_fixture.lua` builds the Books page inside the real hub through `hub_fixture.lua` (`Build({ atlases, themed, planner, tomtom, noContinent, mapID })`; load it like the Rep Finder one) and returns the page (`win` = `B.window`), `hub`, `hubfx` and the namespace with helpers such as `AllHidden`. `design_walk_lists.lua` holds the allowlists the guards use for it.
- **Test inventory**, by area: farm tracker (`farmlogic`, `farmtracker`), Rep Tracker (`reptracker`, `reptrackerstate`, `reptrackerlogic`, `reptrackerlines`, `reptracker_turnins`, `reptracker_data`, `reptracker_route`), Library Books (`books_data`, `books_logic`, `books_route`, `books_events`, `books_window`), shared helpers (`waypoints`, `ui_layout`, `ui_markbutton`), shared watcher and helpers (`ui_watcher`, `reputation`, `globalpatterns`, `repquests`), Core (`core`, `slash`, `bindings`, `livefeature`, `schema`, `storage`, `storage_contract`, `minimapbutton`), options (`options`, `optionsmodel`, `optionswindow`, `settingsentry`, `widgets`), shared UI (`ui`, `uibutton`, `uifont`, `uilooks`, `uiscroll`, `uisection`, `theme`, `uistyle`, `uisurfaces`, `uiflatbutton`, `uiwindow`, `palette`, `textures`, `frames`), routes (`routegraph`, `routeheap`, `routeopts`, `routeplanner`, `routerows`, `routewindow`, `routesplit`, `routewiring`, `routerestore`, `routeoptions_wiring`, `routepause`, `routemarks`, `routetaxi`, `routefinal`, `route_page_real`, `routequestie`, `routedraw`, `routemix`, `routeadd`, `routesweep`, `route_board`, `route_board_flow`, `route_current_stop`, `route_sources_panel`, `route_stoprow`, `turnin`, `teleports`), writs (`cover`, `plan`, `tiebreak`, `candidates`, `observe`, `planner`, `plannerevents`, `writlearner`, `optimal`, `writdepth`, `writdepthqueue`, `writdepthwiring`, `writuse`, `writhistory`, `writsnapshot`, `writmode_tabs`, `writtarget_border`, `pricecheck`, `market`, `writplan_pick`, `planner_groups`, `writ_files`, `writs_page`, `writs_components`, `writs_entry`, `writs_hub`, `writs_status_link`, `repfinder_writlink`), Rep Finder (every `repfinder_*` file, listed in [Rep Finder](<Rep Finder.md>)), RestedXP Quest Sync (`questsync`, `questsynccap`), Soulstone Reminder (`soulstone`, `soulstonewiring`, `soulstonecomms`), Layer Change Prompt (`layerprompt`), TustUI XP bar (`xpbar`), data (`data`, `retaildata`), structure and tooling (`standalone`, `typescale`, `ui_button_contract`, `externals`, `check_script`, `runner`).
- `standalone_test.lua` reads the TOC and fails if any Core, Features or Data file it lists mentions `EllesmereUI`, `EUI.` or `EUI_CLIENT_BLOCKED`, except `Features/TustUIXPBar/TustUIXPBar.lua` and `Core/Theme.lua`.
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
