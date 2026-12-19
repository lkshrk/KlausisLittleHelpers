# Deep Dive: Icon Search

## Overview

Icon Search adds a search box to Blizzard's shared icon picker on retail and Forever: macros, equipment sets, guild bank tabs, bank tabs and any other frame built on `IconSelectorPopupFrameTemplateMixin`. A query matches an icon by its texture filename, by an English item or spell name, by the name of an item or spell the player has, or by what the picture shows.

## Files

- **`Features/IconSearch/Index.lua`**: `ns.IconSearch` (`S`), the pure matching: `S.Key`, `S.Query`, `S.Add`, `S.Filter`, and `S.Names` (the one function that reads game APIs).
- **`Features/IconSearch/IconSearch.lua`**: registration, the search box and the picker hooks.
- **`Core/UI/SearchBox.lua`**: `UI.SearchBox(parent, width, height, placeholder)`, the search field shared with the Rep Finder (`R.UI.SearchBox`) and the Crafting page's recipe search (`D.SearchHead`). It keeps the template's icons and takes the EUI button skin when EllesmereUI is loaded. It also holds `UI.SEARCH_DELAY` (0.15 seconds), the typing delay Icon Search and the recipe search share.
- **`Data/IconNames.lua`**, **`Data/IconDisplayNamesRetail.lua`**, **`Data/IconDisplayNamesForever.lua`**, **`Data/IconVisualTags.lua`**, **`Data/IconSearchLower.lua`**: generated tables, described in [Data and Generators](<Data and Generators.md>).
- **`.tools/tests/icon_search_test.lua`**, **`.tools/tests/icon_picker_lifecycle_test.lua`**: matching and picker lifecycle tests.

## Matching

`S.Key(icon)` turns what the picker hands out (a file ID, or a texture path such as `INTERFACE\ICONS\ABILITY_AMBUSH`) into a file ID where the filename table knows it, else the lowercase filename. `S.Query(text)` lowercases and trims the typed text; `Data/IconSearchLower.lua` supplies the lowercase form of non-ASCII letters, which Lua's `string.lower` leaves alone.

`S.Filter(provider, query, names)` walks the native provider once and keeps an icon when the query is found:

1. in its filename (`ns.IconNames`, underscores as spaces),
2. in the edition's English item and spell names (`ns.IconDisplayNames`, one NUL-separated string per icon),
3. in a runtime name from `S.Names()` (spellbook, bags, equipped items; localized),
4. or, word by word, in its visual tags (`ns.IconVisualTags`): every typed word must equal a whole tag, in any order, so "red" does not match "tattered".

The first three are plain substring searches of the whole query. Each icon is listed once.

## Picker integration

`enable` hooks `IconSelectorPopupFrameTemplateMixin.OnShow` and `OnHide` with `hooksecurefunc`. On the first show of a picker `Attach` creates the search box left of the icon type dropdown, as high as the dropdown.

Typing waits `UI.SEARCH_DELAY` (0.15 seconds) before filtering, so a word typed quickly filters once; a query equal to the active one (a trailing space) does nothing, and clearing applies at once. While a query is active, `Apply` replaces four methods on the frame's `iconDataProvider` (`GetNumIcons`, `GetIconByIndex`, `GetIndexOfIcon`, `SetIconTypes`) with versions that read the filtered list, and rebinds the selector through `IconSelector:SetSelectionsDataProvider` with closures that look the provider's methods up on each call. Some pickers (guild bank, retail bank tabs) capture the provider's methods when they bind, so a rebind is needed for the grid to follow the filter, and again when the filter is cleared.

- Index 1 stays the question mark (`UI.Textures` name `itemUnknown`), as Blizzard's code assumes when it sets a default icon; matches start at index 2, and a query with no match shows only the question mark.
- When Blizzard rebinds the selector itself (a tab switch, a provider swap) while a query is active, the hook on `SetSelectionsDataProvider` applies the filter again.
- Changing the icon type dropdown refilters.
- Clearing the box, Escape and closing the picker restore the provider's own methods. Reopening starts with an empty box and fresh runtime names.
- The box hides while the icon grid is hidden, and while the retail gamepad prompt (`BorderBox.DropdownIcon`) is shown, since both sit left of the dropdown.

A frame that uses the mixin without `BorderBox.IconTypeDropdown` or `IconSelector` gets no search box and is left alone. With EllesmereUI loaded the box takes its button skin, font and hover; without it the box keeps the game's own look.

## Options and settings

None. The feature is always on, on the QoL settings page, and saves nothing.

## Limits

- Catalog names are English; localized names come only from what the player has.
- Visual tags exist for icons whose textures could be read from the installed clients; the rest are found by name only.
- Search returns only icons the native picker offers for the chosen icon type. The filename and tag tables hold only icons the picker can offer on either client (see [Data and Generators](<Data and Generators.md>), Icon Search catalogs); an icon the picker hands out by path that the table lacks is still matched by its filename.

## Tests

- `icon_search_test.lua`: both editions' tables, known item and spell aliases, runtime aliases, visual tags (the named and tagged icon counts are pinned there) and restoring the provider.
- `icon_picker_lifecycle_test.lua`: the picker hooks (show, rebind, clear, hide).

Nothing of this runs in the live game; the checks below are by hand.

## Testing in game

- Open the macro, equipment set, guild bank tab and (retail) bank tab pickers. Search by an item name you do not own, by a filename, and by appearance ("green potion").
- Switch bank tabs while a query is active, then clear it: the grid follows, and a tab with the default icon keeps the question mark.
- Change the icon type dropdown with a query active.
- Close and reopen the picker: the box is empty and the full list is back.
