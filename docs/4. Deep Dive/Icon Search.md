# Deep Dive: Icon Search

## Overview

Icon Search adds a search box to Blizzard's shared icon picker on retail and Forever: macros, equipment sets, guild bank tabs, bank tabs and any other frame built on `IconSelectorPopupFrameTemplateMixin`. A query matches an icon by its texture filename, by an English item or spell name, by the name of an item or spell the player has, or by what the picture shows. Hovering an icon in the grid shows its name, its icon ID and the IDs of the spells and items that use it.

## Files

- **`Features/IconSearch/Data.lua`**: `ns.IconData`, lookups in and searches over the packed data strings (see Data loading).
- **`Features/IconSearch/Index.lua`**: `ns.IconSearch` (`S`), the pure matching: `S.Key`, `S.Query`, `S.Add`, `S.Filter`, and the three functions that read game APIs: `S.Names` (the runtime names), `S.Friendly` and `S.TipLines` (spell and item names through `C_Spell.GetSpellName` and `C_Item.GetItemNameByID`).
- **`Features/IconSearch/PickerHooks.lua`**: `ns.IconPickerHooks`, what both pickers share: `Debounce(box, applied, apply)` (the `UI.SEARCH_DELAY` wait, a query equal to the applied one does nothing, Escape clears) and `HoverTip(button, iconOf, place)` (the `S.TipLines` tooltip, hooked once per button).
- **`Features/IconSearch/EUIPicker.lua`**: `ns.IconSuitePicker`, the same search and hover tooltip in EllesmereUI's own icon picker (see EllesmereUI's picker).
- **`Features/IconSearch/IconSearch.lua`**: registration, the search box and the picker hooks.
- **`Core/UI/SearchBox.lua`**: `UI.SearchBox(parent, width, height, placeholder)`, the search field shared with the Rep Finder (`R.UI.SearchBox`) and the Crafting page's recipe search (`D.SearchHead`). It keeps the template's icons and takes the EUI button skin when EllesmereUI is loaded. It also holds `UI.SEARCH_DELAY` (0.15 seconds), the typing delay Icon Search and the recipe search share.
- **`Data/Icons/IconNames.lua`**, **`Data/Icons/IconDisplayNamesRetail.lua`**, **`Data/Icons/IconDisplayNamesForever.lua`**, **`Data/Icons/IconIDsRetail.lua`**, **`Data/Icons/IconIDsForever.lua`**, **`Data/Icons/IconVisualTags.lua`**: generated packed strings on `ns.IconPacked`; **`Data/Icons/IconSearchLower.lua`**: a generated table. Described in [Data and Generators](<Data and Generators.md>) (Packed format).
- **`Features/IconSearch/UI/Page.lua`**, **`UI/Grid.lua`**: the hub's Icon Search page, described under The Icon Search page.
- **`.tools/tests/icon_search_test.lua`**, **`.tools/tests/icon_picker_lifecycle_test.lua`**: matching and picker lifecycle tests; the page's tests are listed under Tests.

## Data loading

The data files only set packed strings (`ns.IconPacked.names`, `display`, `tags`, `tagsForever`, `ids`; format in [Data and Generators](<Data and Generators.md>), Packed format); the addon loads normally and nothing is load-on-demand. Nothing is unpacked: `ns.IconData` reads the strings in place, so the icon data stays at its load size (retail about 9 MB, Forever about 5 MB, a handful of strings for the garbage collector) for the whole session.

- Lookups: `D.Name(id)`, `D.Display(id)`, `D.Tags(id)` (the Forever override first, on Forever only; the overrides string is dropped on retail) and `D.IDs(id)` (spell ids, their total, item ids, their total, parsed straight out of the string so a hover makes only those lists) binary-search the string by byte offset, which needs the lines in ascending id order (`icon_data_test.lua` checks the real data). About 15 microseconds each; tooltips use them on hover. `D.FileID(file)` finds the id of a texture file name (`S.Key` caches it per name, and inside a job checks the clock after each lookup, since a miss reads the whole names string, about 0.15 ms).
- Searches: `D.Hits(query)` is the set of ids whose file name or display name holds the query, found by `string.find` over the whole string and counted only when the match lies after the line's `=`; `D.TagHits(query)` the set whose tags hold every word as a whole tag (four exact needles per word: space or `=` before, space or newline after). Both call `ns.Async.Yield()` per match, so inside a job they spread over frames.

Offline on desktop Lua 5.1 with the real retail data: "sword" takes about 8 ms and 150 KB of garbage, "zzzq" 5 ms and nothing, a one-letter query 20-30 ms and 2 MB, each spread over frames in a job.

## Matching

`S.Key(icon)` turns what the picker hands out (a file ID, or a texture path such as `INTERFACE\ICONS\ABILITY_AMBUSH`) into a file ID where the filename table knows it, else the lowercase filename. `S.Query(text)` lowercases and trims the typed text; `Data/Icons/IconSearchLower.lua` supplies the lowercase form of non-ASCII letters, which Lua's `string.lower` leaves alone.

`S.Unique(provider)` walks a provider once and returns its icons and keys, each once, in the provider's order. `S.Filter(provider, query, names, unique)` keeps an icon of that list (built when `unique` is not given) when the query is found:

1. in its filename (packed `names`, underscores as spaces),
2. in the edition's English item and spell names (packed `display`, one NUL-separated value per icon),
3. in a runtime name from `S.Names()` (spellbook, bags, equipped items; localized),
4. or, word by word, in its visual tags (packed `tags`, with `tagsForever` on Forever): every typed word must equal a whole tag, in any order, so "red" does not match "tattered".

The first three are plain substring searches of the whole query. Each icon is listed once. The first two and the tags are searched in the packed strings (`D.Hits`, `D.TagHits`), the runtime names per icon.

## Picker integration

`enable` hooks `IconSelectorPopupFrameTemplateMixin.OnShow` and `OnHide` with `hooksecurefunc`. On the first show of a picker `Attach` creates the search box left of the icon type dropdown, as high as the dropdown.

Typing waits `UI.SEARCH_DELAY` (0.15 seconds) before filtering, so a word typed quickly filters once; a query equal to the active one (a trailing space) does nothing, and clearing applies at once. The filter runs as the `ns.Async` job `KLH_IconPicker<n>` (one key per picker frame): the grid keeps what it shows until the job ends, a newer query cancels the running one, and closing or clearing cancels it too; in combat it waits for the end of combat, as every `ns.Async` job does, and the grid keeps the full list or the last matches until then; clearing the search in combat restores the full list at once. The provider's icon list is walked once per open (`S.Unique`, cached on the picker's state) and again only after an icon type change or a rebind by Blizzard. When the job ends, `Apply` replaces four methods on the frame's `iconDataProvider` (`GetNumIcons`, `GetIconByIndex`, `GetIndexOfIcon`, `SetIconTypes`) with versions that read the filtered list, and rebinds the selector through `IconSelector:SetSelectionsDataProvider` with closures that look the provider's methods up on each call. Some pickers (guild bank, retail bank tabs) capture the provider's methods when they bind, so a rebind is needed for the grid to follow the filter, and again when the filter is cleared.

- Index 1 stays the question mark (`UI.Textures` name `itemUnknown`), as Blizzard's code assumes when it sets a default icon; matches start at index 2, and a query with no match shows only the question mark.
- When Blizzard rebinds the selector itself (a tab switch, a provider swap) while a query is active, the hook on `SetSelectionsDataProvider` applies the filter again.
- Changing the icon type dropdown refilters.
- Clearing the box, Escape and closing the picker restore the provider's own methods. Reopening starts with an empty box and fresh runtime names.
- The box hides while the icon grid is hidden, and while the retail gamepad prompt (`BorderBox.DropdownIcon`) is shown, since both sit left of the dropdown.

- Hover: `Attach` post-hooks the selector's `RunSetup`, which Blizzard calls for every grid button it sets up (both clients), and walks `EnumerateButtons()` once for the buttons already drawn; each button gets one `OnEnter`/`OnLeave` hook (`klhIconTip`). `OnEnter` reads the button's own `GetSelection()`, so a reused scroll button names its current icon, and shows `S.TipLines` through `UI.ShowLinesTooltip`, short rows only so nothing wraps and the title and file name set the width: gold the friendly name (`C_Spell.GetSpellName` of the first stored spell id that has one, else `C_Item.GetItemNameByID` of the first item), grey the file name (`IconNames`, spaces back to underscores, or the path); without a friendly name the file name is the gold title and not repeated. Then double rows, grey label left and white value right: "Icon ID", "Spell IDs" and "Item IDs" (singular for one), at most `S.TIP_IDS` 3 ids from `S.IDs` and a grey "+N" for the rest of the total; a list without ids is left out. No blank lines, no separate totals, no inline labels.

A frame that uses the mixin without `BorderBox.IconTypeDropdown` or `IconSelector` gets no search box and is left alone. With EllesmereUI loaded the box takes its button skin, font and hover; without it the box keeps the game's own look.

## EllesmereUI's picker

EllesmereUI has its own picker (`EllesmereUI.ShowIconPicker`, used by its Bags, Quickdraw and Forever Essentials macros), with a private icon list and no filter option. `Features/IconSearch/EUIPicker.lua` adds the search box and the hover tooltip to it; it is the one Icon Search file allowed to name EllesmereUI (`standalone_test.lua`).

- `enable` calls `ns.IconSuitePicker.Enable()`, which does nothing unless `EllesmereUI.ShowIconPicker`, `CloseIconPicker`, `IconPickerShown` and the game's `GetLooseMacroIcons` are functions. It wraps those three EllesmereUI functions and post-hooks `GetLooseMacroIcons`.
- EllesmereUI fills its list once per session by passing one table to the game's icon list functions. While the wrapped `ShowIconPicker` runs, the hook keeps that table; the first open also copies it as the full list.
- The box (`UI.SearchBox`, 24 px high) sits in its own row above the grid, from the first cell's left edge to the last cell of the first row, 8 px above them. KLH makes room for it through the caller's `subtitle`: it opens with a copy of the options whose subtitle gets one extra blank line (or is a blank two-line subtitle), so EllesmereUI moves the grid down; the caller's own options are never changed. The first open, before the box exists, redraws once at once with that room. Without `EUIIconPickerPopup` or its cells no box is built and the wrappers only pass through.
- The full list is de-duplicated once per session through `S.Unique`, as the `ns.Async` job `KLH_IconEUIUnique` started at the first open; a query typed before it ends waits for it. A query then runs as the job `KLH_IconEUI` (in combat at once, since jobs wait out combat and EllesmereUI's picker works in it) through `S.Filter`, not `S.Results`, so the caller's `?` lead (clear icon, or the spell's own icon) stays searchable; the caller's `lead` is de-duplicated once per open. A failed search resets the query so the same text retries.
- That redraw opens with a new handle. The wrapped `CloseIconPicker` and `IconPickerShown` map the caller's first handle to the current one, so EllesmereUI's callers keep closing and checking their picker.
- The search box also takes the Custom Icon ID. For a caller that asks for it (`customID`, with `customName` also an icon name or texture path), KLH opens EllesmereUI's picker without its Custom Icon ID row, and the box reads "Search or icon ID" or "Search, icon ID or name". Whatever is typed searches the grid; when it is a file ID (up to 9 digits, as EllesmereUI's numeric box allows) or, with `customName`, a name `GetFileIDFromPath` knows (a bare name under `Interface\Icons`), that icon becomes the first cell of the grid (taken out of the matches below it), so a click picks it like any other icon, and Enter in the box picks it too. KLH adds no button: a click in EllesmereUI's grid picks at once, so an Apply would only repeat it.
- Cancel stays centred where EllesmereUI puts it; KLH never moves it.
- Clearing the box restores the full list (only when a search changed it); a new open by any caller and the popup's `OnHide` restore it, clear the box and cancel the job. `OnHide` while the picker still reads as shown (the whole UI hidden with Alt-Z or a cinematic) keeps the search. A close the popup's `OnHide` cannot see (a caller closing while the UI is hidden, or a pick) restores through the wrapped `CloseIconPicker` and `Pick` themselves, and a search that ends after its picker closed draws nothing.
- Every popup child Button with `icon` and `brd` fields gets `OnEnter`/`OnLeave` hooks showing `S.TipLines(cell.value)`, anchored 8 px right of the popup's top right corner so it never covers the grid or the search box (the usual right-of-owner anchor grows up over the rows above).
- It reads EllesmereUI 10.2.1's picker as it is built: an update that renames the popup or stops filling the list through `GetLooseMacroIcons` leaves EllesmereUI's picker without the box, unchanged otherwise.

## The Icon Search page

The hub's Icon Search page (section `icons`, group `tools`, order 10, icon `hubIcons`) lets the user browse every icon the game offers without opening a picker. It has a title band with a search box and, beside it at the same width, a "Show" filter (All icons, Spell icons, Item icons), and one panel: without a header strip, a grid of 36 px icons that fills its body with `GROUP_GAP` above the first and below the last row, with the footer "Click for the icon ID to copy; right-click for more." The title band's summary reads "N icons", or "N of M icons" while a query or a filter narrows the list; a query with no match shows "No icons match" with the typed text. Hovering a cell shows the same tooltip as the picker (`S.TipLines`).

Clicking an icon opens the shared copy popup (`UI.CopyText`, key `KLH_ICON_COPY`) with its icon ID selected, ready for Ctrl+C; addons cannot write the clipboard (`CopyToClipboard` is protected on both clients). No icon ID, as for a path-only icon, falls back to the file name. Right-click opens a menu with the file name, icon ID, spell IDs and item IDs (`S.Copies`); an entry without a value is disabled. The clicked cell shows an accent border (`Grid:Selected`).

- **`Features/IconSearch/UI/Page.lua`**: `ns.IconPage` (`Page.HubSection`, `Page.FILTERS`): the band, the panel, the search and filter, and the provider's life. It depends on `UI`, `ns.IconSearch`, `ns.IconGrid`, `ns.Async`, `ns.Hub` and `ns.CharData("icons")`.
- **`Features/IconSearch/UI/Grid.lua`**: `ns.IconGrid(parent, width, height, onCopy)`: a `WowScrollBoxList` with a grid view (`CreateScrollBoxListGridView`, as many columns as fit beside the scroll bar, centred: the width left over is split evenly left and right of the columns, and the scroll bar keeps the right edge; `SetRowWidth`, which `panel:Stack` calls, lays it out again for a new width), pooled `Button` cells, and KLH's own scroll bar (`UI.ScrollBar`). Methods: `SetIcons`, `Count`, `Selected`, `OnLooksChanged`.
- **`Features/IconSearch/Index.lua`**: the helpers the page uses (`S.Friendly` reads spell and item names; the rest are pure): `S.Results(provider, query, names)` (the provider's icons, or the filtered ones, each once, without the question mark), `S.Copies(icon)`, `S.ClickCopy(icon)`, `S.FileName`, `S.Friendly`, `S.QuestionMark`.

### Data flow

The page owns its own `IconDataProviderMixin` provider, created on the first `show` and kept for the session: Blizzard's `Release` runs a full `collectgarbage()` once its shared count reaches zero, which would stall every close, and a new provider would rebuild the list on every open. The lists (all icons and each filter's) are built as the `ns.Async` job `KLH_IconList` (`S.Unique`, `S.Filter` and the `IconData` scans call `ns.Async.Yield()`), each list walking the provider once per filter (`owner.uniques`); while it runs the page shows "Loading icons..." with no count ("Icons load after combat" while it waits out combat), and a later run (a search or filter change) keeps the previous results on screen until it ends, with the summary "Search updates after combat" while it waits out combat. `S.Results` reuses the keys `S.Unique` stored for an empty query and yields per icon. Closing the hub leaves the grid as it is, so a reopen keeps the scroll position. Switching to another hub page and back keeps the provider, the query, the filter and the view: `show` on a live provider only redraws.

The filter is applied through `provider:SetIconTypes` (spells, items or both), not by filtering the list afterwards, and is saved in `ns.CharData("icons").filter`; a value that is not in `Page.FILTERS` reads as "all". The unfiltered list of each type is built once per provider and cached in `owner.lists`; a query is filtered by `S.Results` with the runtime names (`S.Names()`, read on the first query after each show) over the same provider, so matching is the picker's (see Matching). Typing waits `UI.SEARCH_DELAY` and a serial number drops a stale timer; an empty query applies at once, Escape clears a query before the hub handles it (`onEscape`).

### Scroll bar

`ScrollUtil.InitScrollBoxListWithScrollBar` needs a Blizzard `ScrollBar` mixin, which would bring the template's art, so the grid binds nothing from `ScrollUtil`: its bar is the shared `UI.ScrollBar` (`Core/UI/ScrollBar.lua`, also used by `UI.ScrollList`), a plain frame with a track and a thumb, repainted from the ScrollBox's own callbacks (`OnScroll`, `OnLayout`, `OnSizeChanged`, `OnAllowScrollChanged`) through `GetVisibleExtentPercentage`, `GetScrollPercentage` and `HasScrollableExtent`. The bar hides while nothing scrolls. Dragging the thumb sets `SetScrollPercentage` from the cursor in an `OnUpdate` that runs only during the drag; a click on the track pages; the mouse wheel on the bar goes to the box. The thumb and track use `UI.Solid`, `UI.Palette.line` and `UI.TRACK_ALPHA`.

### Cells

A cell is a plain `Button` the ScrollBox pools, marked `klhKind = "iconCell"` for the design walks. `Init` runs for every reuse and rewrites the icon, the texture crop (`UI.Textures.CropIcon`), the selection mark and its accent colour, and shows the tooltip again when the cell is under the mouse and owns it (a wheel scroll while hovering), so nothing carries over from the icon a cell showed before. Hover washes go through `UI.HoverWash`, the selection border through `UI.Border` and `UI.OnLooksChanged`.

Cost: a query scans the packed strings once and the cached icon list once; both the page and the picker run it as an `ns.Async` job, so no frame does more than about 4 ms of it. See Data loading for the offline numbers.

## Options and settings

None. The feature is always on, on the QoL settings page. The picker search saves nothing; the Icon Search page saves only its filter, per character (`ns.CharData("icons").filter`).

## Limits

- Catalog names are English; localized names come only from what the player has.
- Visual tags exist for icons whose textures could be read from the installed clients; the rest are found by name only.
- Search returns only icons the native picker offers for the chosen icon type. The filename and tag tables hold only icons the picker can offer on either client (see [Data and Generators](<Data and Generators.md>), Icon Search catalogs); an icon the picker hands out by path that the table lacks is still matched by its filename.

## Tests

- `icon_data_test.lua`: the lookups (ids that only start like another, missing ids, Forever overrides only on Forever, nothing unpacked), the searches (values only, never the id or across the `=`, NUL-separated display names, whole tags in any order, the empty query), a search inside a job spread over frames, and on both clients' real data: lookups equal a direct parse, ids ascend, file names unique and without underscores, and the packed search equals the old table search for seven queries.
- `icon_search_test.lua`: both editions' strings, known item and spell aliases, runtime aliases, visual tags (the named and tagged icon counts are pinned there), restoring the provider, and a search over the whole retail catalog making less than 512 KB of garbage.
- `icon_search_test.lua` also covers `S.IDs` and `S.TipLines` (friendly name from a spell or an item, else the file name as title, icon id, at most three ids and +N, singular labels, paths, no table) and both clients' `IconIDs` tables.
- `icon_display_names_script_test.py`: the generator's id table (named spells and items only, the lowest 12 and the total, the default path).
- `icon_picker_lifecycle_test.lua`: the picker hooks (show, rebind, clear, hide), the hover hooks (buttons drawn before and after, one hook per button) and the job: the grid keeps its list while it runs over several frames, a newer query replaces the older one, the provider is walked once per open and again after a type change, closing cancels it.
- `icon_list_test.lua`: `S.Results`, `S.Copies`, `S.ClickCopy`, `S.FileName`, `S.Friendly` and `S.QuestionMark`.
- `icon_grid_test.lua`: the grid (cells, `iconCell` reuse, click and right-click, selection, the KLH scroll bar and its drag and track paging).
- `icon_page_test.lua` on `icon_page_fixture.lua`: the page through the hub (provider created on the first show and kept after the hub closes, the first open listed over several frames, filter saved and restored, search debounce and empty state, copy, switching pages and back, scroll restored).
- `icon_page_guards.lua`: the design guards for the page, run from the hub walks.
- `frames_scrollbox_test.lua`: the ScrollBox, grid view and data provider stubs in `frames.lua` that the grid tests run on.

Nothing of this runs in the live game; the checks below are by hand.

## Testing in game

- Open the macro, equipment set, guild bank tab and (retail) bank tab pickers. Search by an item name you do not own, by a filename, and by appearance ("green potion").
- Switch bank tabs while a query is active, then clear it: the grid follows, and a tab with the default icon keeps the question mark.
- Change the icon type dropdown with a query active.
- Close and reopen the picker: the box is empty and the full list is back.
- With EllesmereUI: open its icon picker (a Bags category, a Quickdraw slot or a Forever Essentials macro), search, pick a filtered icon, clear the box, and close with Cancel and Escape.
- Hover icons before and after scrolling: each names its own icon.
- Right after login, open a picker and type at once: the matches show after a few frames, with no frame hitch; typing on before they show replaces the search.
- Open Icons in the hub on both clients: the grid fills, the summary shows the count, the scroll bar appears and drags.
- Search by an item name, a filename and an appearance; clear with Escape. Change Show to Spell icons and Item icons: the list and count follow, and the choice is still there after /reload.
- Left-click an icon: a popup opens with its ID selected and Ctrl+C copies it. Right-click: copy the file name, spell IDs and item IDs; an entry without ids is greyed.
- Switch to another hub page and back: query, filter, selection and scroll are unchanged.
- Close the hub and reopen it: the Icon Search page comes back at the same scroll position.
- On retail, time a search over the full list: typing a word stays smooth and the grid updates once after the pause. For a number, run `/run local p=CreateAndInitFromMixin(IconDataProviderMixin, IconDataProviderExtraType.None) local t=debugprofilestop() KLH.IconSearch.Results(p, "he", {}) print(debugprofilestop()-t) p:Release()` (milliseconds; above about 100 ms the filter needs slicing).
