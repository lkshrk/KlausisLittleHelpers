# Deep Dive: UI

## Overview

`Core/UI.lua` is the helper table `ns.UI`, built on Blizzard APIs only. The shared components in `Core/UI/` (one file each, all on `ns.UI`) and the optional EllesmereUI skin in `Core/Skin.lua` build on it. `Core/UI/WindowButton.lua` makes `ns.CreateWindowButton`, the small selectable button the options window uses.

The Quest Route window (`Features/TurnInRoute/RouteWindow.lua`, see [Route Planner](Route%20Planner.md)), the hub window `KLHHubWindow`, which holds the Rep Finder page (see [Core](<Core.md>) and [Rep Finder](<Rep Finder.md>)), and, as its Books and Writs pages, Library Books and the Writ & Crate Planner (see [Library Books](<Library Books.md>) and [Writ & Crate Planner](<Writ and Crate Planner.md>)) are built on `UI.Window` and the components below. A component starts in a feature's `UI/` folder and moves to `Core/UI/` when a second feature needs it. Windows and features use these components and the menus in `Core/UI/Menu.lua`, never EllesmereUI's directly.

## Responsibilities

- A single accent colour and a fixed type scale (`UI.Accent()`, `UI.Style` text roles, `UI.Font`); with EllesmereUI loaded, `Core/Skin.lua` swaps in EUI's accent, font and panel colour and skins windows, buttons, edit boxes, panels, tabs, close buttons, checkboxes and dropdowns with EUI's matching skins.
- Shared alpha constants, so every hover, rule, idle icon and disabled control looks the same across windows.
- Flat texture and border helpers (`UI.Solid`, `UI.Border`).
- Plain-text and line-list tooltips, a dropdown menu, and a context menu with a fallback for clients without `MenuUtil`. `UI.CloseMenus`, `UI.IsMenuOpen` and `UI.OnMenuClosed` manage menu state. A dropdown toggles closed when its owner is clicked again and displays at most 20 rows at once.
- Shared number and money formatting (`UI.FormatNumber`, `UI.FormatMoney`).
- Combat-safe deferral (`UI.Defer`).
- A small selectable window button (`ns.CreateWindowButton`) for the options window.

## Architecture

```mermaid
classDiagram
    class UI {
        +Accent()
        +FontPath()
        +FontObject(size)
        +Font(parent, size, r, g, b, a)
        +Solid(parent, layer, r, g, b, a)
        +Border(frame, r, g, b, a)
        +ShowTooltip(owner, text, anchor)
        +ShowLinesTooltip(owner, lines)
        +HideTooltip()
        +DropdownMenu(anchor, items)
        +ContextMenu(owner, items)
        +Defer(key, fn)
    }
    class ns {
        +CreateWindowButton(parent, width, text, onClick, tab)
    }
    ns --> UI : uses
```

## Key Files

- **`Core/UI.lua`**: `ns.UI`.
- **`Core/Skin.lua`**: the optional EllesmereUI skin (see below).
- **`Core/UI/*.lua`**: the shared components (see below), in TOC order: `Palette`, `Textures`, `Style`, `SearchBox`, `Menu`, `Button`, `IconButton`, `WindowButton`, `ScrollArea`, `ScrollBar`, `TextArea`, `ScrollList`, `ProgressBar`, `ListRow`, `GroupHeader`, `ZoneHeader`, `HideToggle`, `FilterButton`, `EmptyState`, `MarkButton`, `Section`, `RequirementLine`, `Grid`, `TitleBand`, `ColumnHeader`, `Panel`, `TwoLineRow`, `TableRow`, `StatCell`, `FactLine`, `Confirm`, `CopyText`, `Window`, `WatcherParts`, `Watcher`.
- **`Core/UI/WindowButton.lua`**: `ns.CreateWindowButton`.
- **`.tools/tests/ui_test.lua`**: tests `UI.Defer`, `UI.Accent` and `UI.SetArrowTexture`.
- **`.tools/tests/windowbutton_test.lua`**: tests `ns.CreateWindowButton` (click, selection mark, `SetActive`).

## Public Interface

### `ns.UI`

| Function | Behavior |
|---|---|
| `UI.Plural(n, one, many)` | `one` when `n` is 1, else `many` with its `%d` filled by `UI.FormatNumber(n)` (`"%d books to mark"`); alias of `ns.Numbers.Plural`. |
| `UI.PaintRule(tex)` | The one rule paint: colours a texture with `UI.RuleColor()`. Every rule and divider uses it. |
| `UI.Layout` | The spacing feature windows share: `PAD` 14, `GROUP_GAP` 10, `ROW_GAP` 4, `BOTTOM` 10, `LABEL_X` 10, `HEADER_H` 26, `STATUS_ICON` 14, `SMALL_ICON` 12. The Rep Finder's `R.UI.Layout` copies these, and the Library Books and Writs pages use them directly. Test: `ui_layout_test.lua`. |
| `UI.FormatNumber(n)` | Alias of `ns.Numbers.Format` (`Core/Numbers.lua`): rounds to the nearest integer and groups thousands with the client's `LARGE_NUMBER_SEPERATOR` ("27,726" in English, "27.726" in German; a comma offline). Every user-facing count that can reach 1,000 goes through it; ids users copy stay plain digits. Guard: `numbers_scan_test.lua`. |
| `UI.FormatDecimal(n, places)` | Alias of `ns.Numbers.Decimal`: grouped like `FormatNumber`, with the client's `DECIMAL_SEPERATOR` (percentages, rates, "12.5g"). Coordinates and values typed back into an edit box keep a dot. |
| `UI.FormatMoney(copper)` | Rounds copper; displays gold and rounded silver from 1g, silver and copper below, or copper alone. |
| `UI.Accent()` | Returns `0.05, 0.82, 0.62`, or EUI's accent while skinned. |
| `UI.RuleColor()`, `UI.CheckColor()` | Colour of every rule and check: the accent (rules at `UI.RULE_ALPHA`) while skinned, else the palette line or white. |
| `UI.HexCode(r, g, b)` | Six hex digits for colour codes. |
| `UI.TextWidth(fs)`, `UI.IsCut(fs, width)` | Unbounded text width, and whether a font string's text is wider than `width` (default its shown width; 0 or less counts as never cut). |
| `UI.HoverWash(frame, opts)` | The one hover wash: a white full-frame BLEND texture at `UI.HOVER_ALPHA` on the HIGHLIGHT layer, or with `manual = true` a hidden BACKGROUND one its owner shows, for rows whose child controls keep the hover or that also show a selection. Every hoverable row, header, menu row, requirement line, reward row and item entry uses it, at the frame's full height. |
| `UI.SetArrowTexture(tex)` | Dropdown arrow: a skinned atlas, two dropdown atlases, then a file. |
| `UI.FontObject(size)` | The Blizzard font object for a size on the type scale: 10 `GameFontHighlightSmall`, 12 `GameFontHighlight`, 16 `GameFontNormalLarge`, 20 `GameFontNormalHuge`. Any other size errors. |
| `UI.Font(parent, size, r, g, b, a)` | Creates an OVERLAY font string with that size's font object and colour, re-fonted by EUI while skinned. Kept for the older windows; new code uses `UI.Style.Text`. |
| `UI.Solid(parent, layer, r, g, b, a)` | A colour texture. |
| `UI.Border(frame, r, g, b, a)` | Four 1 px edge textures. Returns an object with `SetColor`. |
| `UI.ShowTooltip(owner, text, anchor?)` / `UI.HideTooltip()` | `GameTooltip` with wrapped text, anchored at `anchor` (default `ANCHOR_RIGHT`). |
| `UI.ShowLinesTooltip(owner, lines, below?)` | `GameTooltip` from `{ left, right?, label?, header?, gold?, grey?, green?, warn?, rightColor?, color? }` lines. `rightColor` names a `UI.Style.Color` for the right text; a plain left-only line's `color` names one for its text, used after `warn`, `green`, `grey`, `header` and `gold` do not apply (the watcher tooltips use it). Grey, white, green and gold come from `UI.Style.Color` (grey is the type scale grey) and warn from `UI.Palette.warn`, never a literal. Scaled down when taller than 95% of the screen. `below` opens it under the owner. |
| `UI.ShowItemTooltip(owner, itemID, extra?)`, `UI.ShowCurrencyTooltip(owner, currencyID)` | The game's item or currency tooltip. |
| `UI.DropdownMenu(anchor, items)` | Our own menu below `anchor`, at least as wide as it and widened to fit the widest label plus its right text or check (see Menu below). |
| `UI.ContextMenu(owner, items)` | `items = { { text, isActive?, title?, onClick }, ... }`. Uses `MenuUtil.CreateContextMenu`: plain buttons, radio entries only for items with `isActive`, titles for `title`; else a hand-made fallback menu. |
| `UI.Defer(key, fn)` | Runs `fn` now out of combat. In combat it stores the latest `fn` per key and runs all on `PLAYER_REGEN_ENABLED` under `xpcall`. |

### `ns.CreateWindowButton(parent, width, text, onClick, tab)`

Makes a `UI.Style.Button` (`UIPanelButtonTemplate`, skinned with EUI's `S.Button`, or as an EUI tab when `tab` is set) with `SetSelected` and a `SetActive` that dims its label. `SetSelected(true)` presses the button and shows a 2 px accent mark along its bottom; as an EUI tab it shows its selection the EUI way, without the mark. `Core/Widgets.lua` uses it.

## Implementation Notes

- **Tall tooltips**: `UI.ShowLinesTooltip` scales GameTooltip down when it is taller than 95% of the screen; the next `ShowTooltip`, `ShowLinesTooltip` or `HideTooltip`, or GameTooltip's own `OnHide`, restores the scale.
- **Dropdown menu**: `UI.DropdownMenu(anchor, items)` opens our own menu below `anchor` (see Menu below). `UI.ContextMenu` still opens Blizzard's menu at the cursor.
- **Scroll areas**: `UI.ScrollArea` has an 8 px gutter, scrolls 40 px a mouse-wheel step and shows a thumb for the position. The gutter is the scroll track: drag the thumb to scroll in proportion, or click above or below it to scroll one view up or down.
- **Fonts**: `UI.Font` uses Blizzard's font objects by size (10, 12, 16 or 20), so whatever face and outline EllesmereUI's "Apply to All Game Text" puts on those objects applies to us exactly as to the AH; `UI.FontObject(size)` returns the object.
- **Fallback menu**: a single reused frame on `FULLSCREEN_DIALOG` that hides on a mouse down outside it (`GLOBAL_MOUSE_DOWN`).
- **Deferral**: `pendingOrder` keeps first-call order, `pending[key]` keeps the latest function. The watcher frame is created on first need.
- **Tooltips**: every tooltip goes through `UI.ShowTooltip(owner, text, anchor?)` (right of the owner unless an anchor is given) or `UI.ShowLinesTooltip`.

## Dependencies

- Internal: `ns.GetSettings` from `Core/Core.lua`.
- External: WoW frame API, `GameTooltip`, `MenuUtil` (optional), `InCombatLockdown`, `IsControlKeyDown`, EllesmereUI's `RegisterSkin` (optional, `Core/Skin.lua` only).

## Testing

`ui_test.lua` stubs `InCombatLockdown`, `geterrorhandler` and `CreateFrame`, then checks that `UI.Defer` runs at once out of combat, queues in combat, keeps only the latest function per key, and runs on regen; it also checks `UI.Accent` and the `UI.SetArrowTexture` fallbacks. `windowbutton_test.lua` covers `ns.CreateWindowButton`.

The components are built on stub frames from `.tools/tests/frames.lua` (`frames_test.lua` tests the stubs): `uibutton_test`, `uifont_test`, `uilistrow_test`, `uilooks_test`, `uiscroll_test`, `uisection_test`, `uiskin_test`, `uistyle_test`, `uisurfaces_test`, `uitabs_test`, `uiwindow_test`, `palette_test` and `textures_test`. The design guards (`typescale_test`, `ui_button_contract_test`, `repfinder_literals_test` and the hub window walks) are described in [Tooling and Tests](<Tooling and Tests.md>). The stubs do not prove what the game draws.

Test fixtures for windows:

- `.tools/tests/frames.lua` builds the stub frames.
- `.tools/tests/repfinder_window_fixture.lua` builds the hub window with the Reputation page on `.tools/tests/hub_fixture.lua`. `Build({ atlases = "all", skinned = true })` returns `win` (the page), `hub` (`KLHHubWindow`), `fm`, `rec`, `R`, `ns`, `env`, `errors`, `ClearErrors()` and `Done()`, which asserts no error reached the error handler. Load it with `setfenv(loadfile(...), getfenv(1))()`.
- `.tools/tests/repfinder_walk.lua` names frames by their field (`Label`), classifies rows and controls (`Kind`) and builds allowlists that fail when an entry goes unused (`Allow`).

## Potential Improvements

- None recorded.

## Settings widgets

`Core/Widgets.lua` and the files in `Core/Widgets/` expose `ns.Widgets`, the settings controls used by the options window: `Header`, `Paragraph`, `Checkbox`, `Dropdown`, `Slider`, `Action` and `Input`. They are built from the shared parts, so the settings look like the other pages: text through the `UI.Style` roles, the dropdown is a field on the shared surface, buttons are 22 px stretch buttons, rules use `UI.PaintRule`, and inputs, value boxes, the dropdown face and the checkbox box share one surface (`W.Kit.Surface`: the raise colour at `UI.TILE_ALPHA` with a 1 px edge in `UI.RuleColor()`, replaced by EUI's edit box border while skinned). A disabled control, and every control of a feature whose "Enabled" checkbox is off, is drawn at `UI.DISABLED_ALPHA`. The kit provides in-place refresh and confirmation handling (`UI.Confirm`) without an external GUI library.

Button labels: `UI.Style.Button` gives every KLH button its own font objects (`KLHButtonFont`, `KLHButtonDisabledFont`, copies of `GameFontHighlight` and `GameFontDisable` passed through `UI.SkinFont`), so labels are white and take EUI's font while skinned. EUI's button skin leaves the label font alone, and a font set on the label's font string is lost on the next button state change, which is why the font objects are ours.

## Alpha constants

`Core/UI.lua` defines every alpha the shared UI uses; no file keeps its own alpha literal (`repfinder_literals_test.lua` scans `Core/UI.lua`, `Core/UI/`, the settings widgets and page and the feature UI files for them).

| Constant | Value | Use |
|---|---|---|
| `UI.HOVER_ALPHA` | 0.06 | The white hover wash of rows, headers and menu rows (`UI.HoverWash`). |
| `UI.RULE_ALPHA` | 0.5 | The accent strength of rules and dividers while skinned. |
| `UI.IDLE_ALPHA` | 0.6 | Idle icons and dimmed content. |
| `UI.DISABLED_ALPHA` | 0.35 | Disabled controls and the desaturated empty-state icon. |
| `UI.TILE_ALPHA` | 0.6 | The raise-colour fill of flat tiles (detail page, item entries, faction rows). |
| `UI.TRACK_ALPHA` | 0.25 | Standing bar tracks. |
| `UI.SELECTED_ALPHA` | 0.15 | A selected row's tint (quest rows, `ListRow`). |
| `UI.WATCHER_ALPHA` | 0.7 | The watcher's background and title strip. |
| `UI.EDGE_ALPHA` | 0.8 | The watcher's border and rules. |
| `UI.GLASS_ALPHA` | 0.3 | The see-through Boss Notes window. |

## Shared components (`Core/UI/`)

| File | Provides |
|---|---|
| `Palette.lua` | `UI.Palette` (`bg`, `panel`, `raise`, `line`, `lineSoft`, `text`, `text2`, `text3`, `good`, `red`, `warn` #ff8700 (the orange tooltip line colour), `gold`, `repeatable`) and `UI.Hex("#rrggbb")`. |
| `Textures.lua` | `UI.Textures`: one named table of every texture (`NAMES`); no feature hard-codes a texture path or file id. See [Textures](#textures) below. |
| `Style.lua` | `UI.Style`: the only place fonts are set. See [Text style](#text-style) below. |
| `Menu.lua` | `UI.DropdownMenu(anchor, items)`, `UI.ContextMenu(owner, items)`, `UI.CloseMenus`, `UI.IsMenuOpen`, `UI.OnMenuClosed`. A dropdown toggles closed for the same owner, shows at most 20 rows at once and is as wide as its owner or, when wider is needed, as its widest label plus right text or check (`ui_menu_width_test.lua`). An entry is `{ text, right?, isActive?, checked?, disabled?, onClick }` or `{ divider = true }`. `disabled` draws the text and `right` at `UI.DISABLED_ALPHA`, takes no mouse, ignores a click and leaves the menu open (the `MenuUtil` path calls `SetEnabled(false)`). `isActive` is a radio choice: accent text and the same check, unless the entry has `right` text; it closes the menu. `checked` (true or false) is a check entry that shows the `checkmark` texture in `UI.CheckColor()` (accent-tinted while skinned), toggles in place after its `onClick` and keeps the menu open; this flips the caller's item table, so build the items anew on each open. A divider is a 1 px rule in `UI.RuleColor()` (the accent at `UI.RULE_ALPHA` while skinned, else the palette line), not clickable. The fallback menu sits on `FULLSCREEN_DIALOG` and hides on a mouse down outside it or on Escape. |
| `Button.lua` | `UI.Button(parent, opts)`: a flat `plain` or `primary` button (`text`, `width`, `height`, `icon`, `fill`, `hoverBorder`, `tooltip`, `onClick`) with `SetActive`, `SetPressed` and `SetSelected`. The primary button's colour is the one listed exception of the literals scan. |
| `IconButton.lua` | `UI.IconButton(parent, opts)`: an icon-only control (`icon`, `size`, `iconSize`, `skin`, `idleColor`, `idleAlpha`, `tooltip` as a string, a lines table, or a function returning either, `dot` for the plain dot fallback when the icon has no art, as the detail map pin uses) that idles at `UI.IDLE_ALPHA` and lights on hover; `SetIcon`, `SetActive`, `SetPressed`, `SetIconSize`, `SetColor`, `SetIdle(color, alpha)` (the idle tint and alpha, as the Crafting Refresh icon's warn state) and `SetIconFile(file)` (a cropped icon file or file id instead of a `UI.Textures` name, as the Crafting rows' teaching item). `UI.SettingsButton(parent, size, onClick)` is the shared gear. See [Icon states](#icon-states). |
| `ScrollArea.lua` | `UI.ScrollArea(parent, opts)`: a scroll frame with a content child, mouse wheel steps and pooled children (`Acquire`, `ReleaseAll`, `SetContentHeight`, `SetScroll`, `ScrollToTop`). `area.thumb` is a 4 px texture; `area.track` is a mouse-enabled Frame as wide as the gutter, shown only with the thumb. A left press on the thumb drags it: scroll = start offset + cursor travel / (height - thumb height) x range, from `GetCursorPosition` over the track's effective scale, on the track's `OnUpdate` until `OnMouseUp`, `OnHide` or content that fits. A press above or below the thumb scrolls one view. `opts.onWheel` also runs after such a scroll. Test: `uiscroll_test.lua`. |
| `TextArea.lua` | `UI.TextArea(parent, width, height, { onChange, maxLetters, placeholder, foot })`: a multi-line text box (role `body`, no auto focus, 4000 letters by default) in a `UI.ScrollArea`, on its own dark fill and border, inset 8 px; with EllesmereUI its edit box skin replaces both, whose border matches the buttons. `foot` keeps that many px at the bottom free for the caller's controls. `placeholder` is grey text (`host.hint`) shown while the box is empty. `host:SetText` starts at the top and never calls `onChange`, which fires only for the user's edits; `host:GetText`, `host:Insert(text)` (at the cursor, focuses the box and calls `onChange`), `host:InsertWord(text)` (the same with a space on each side that lacks one), `host:SetRowWidth` (the `panel:Stack` width protocol), `host.box`, `host.area`. The view follows the cursor line, a click focuses the box, Escape and hiding clear the focus. Test: `ui_textarea_test.lua`. |
| `ScrollBar.lua` | `UI.ScrollBar(owner, box) -> bar`: the thin KLH scroll bar for a `WowScrollBoxList` (`UI.ScrollBar.WIDTH` 8 px, on the owner's right edge, a 4 px track at `UI.TRACK_ALPHA` and a thumb of at least 20 px). It listens to the box's own `OnScroll`, `OnLayout`, `OnSizeChanged` and `OnAllowScrollChanged` callbacks (ScrollUtil's binder needs a Blizzard ScrollBar mixin); `bar:Update()` redraws it after a new data provider. A press above or below the thumb pages one view, a press on it drags, the wheel goes to the box; hidden while everything fits. Used by `ns.IconGrid` and `UI.ScrollList`. Tests: `icon_grid_test.lua`, `ui_scrolllist_test.lua`. |
| `ScrollList.lua` | `UI.ScrollList(parent, width, height, { kinds = { [kind] = { frameType, extent, setup(frame), init(frame, data) } } }) -> list`: a virtual list on a `WowScrollBoxList` with a linear view; only the rows in view have frames. Each item is a table with `kind`; `setup` runs once per new frame of that kind, `init` on every assignment of an item. The box pools plain host frames, each carrying a child built for one kind; a released host hands its child to that kind's spares (hidden, item dropped). `list:SetItems(items, { keep = true })` keeps the pixel scroll offset like the real box (clamped to the new end, the top when the new list fits), without `keep` it starts at the top; `SetItems` errors on an unknown kind before the box sees the list; `Count()`, `ForEachFrame(fn(frame, data))` (visible rows only), `ContentWidth()` (the rows' width: the list less `UI.ScrollBar.WIDTH`), `SetRowWidth(w)` (the list's own width), `SetListHeight(h)` (list and box height, then the bar), `Refill(items)` (same count and the same kind at every index: copies each new item's fields into the stored item, safe when items move between slots, re-inits only the frames in view and keeps the frames and offset; false and nothing changed otherwise); `list.box`, `list.bar`. Test: `ui_scrolllist_test.lua` (stub linear view in `frames.lua`). |
| `ProgressBar.lua` | `UI.ProgressBar(parent, opts)`: a bar with a track (`SetValue`, `SetColor`, `SetBarWidth`). `bar:SetTicks(fractions)` draws 1 px, bar-high marks in `UI.Palette.text2` at alpha 1 (the line colour is the track's own, so it would vanish on the unfilled part) at x = floor(f * width), capped at width - 1; values outside 0..1 and non-numbers are skipped, nil or `{}` hides all, and `SetBarWidth` re-places them. A bar never given ticks owns none. |
| `ListRow.lua` | `UI.ListRow(parent, opts)`: an icon, title and subtitle row with selection, inert and off states. |
| `GroupHeader.lua` | `UI.GroupHeader(parent, opts)`, a collapsible header with a count, and `UI.Divider(parent, opts)`. |
| `Section.lua` | `UI.Section(parent, opts)`: a titled block with a text or a body frame (`SetContentWidth`, `SetTitle`, `SetText`, `Body`, `Layout`); `opts.textMaxWidth` caps its text. |
| `ZoneHeader.lua` | `UI.ZoneHeader(parent, onToggle)`: the 26 px collapsible group header (`Set(key, text, count, collapsed)`, `SetStatus(name)`, `SetLocked(on)`). Blizzard look with the `options_listexpand` 3-slice, else a flat header with a rule. The Rep Finder's zone and kind groups and the Library Books continents use it. |
| `HideToggle.lua` | `UI.HideToggle(parent, { title, shownText, hiddenText, onToggle })`: a 22 px stretch button with an eye icon (open while shown, crossed out while hidden); `SetState(on)`. Used by the Rep Finder (Hide completed) and Library Books (Hide handed in). |
| `EmptyState.lua` | `UI.EmptyState(parent, width)`: a centred icon at 48, desaturated at `UI.DISABLED_ALPHA`, with a gold heading as wide as `width` (default 360; a panel passes its body width) and an optional grey body `text` under it (`e.detail`, made on first use, at most 420 wide, wrapping); `Set({ icon, heading, text })`, `Fit(width)` (the panel calls it on resize). The caller anchors and shows it. |
| `SearchBox.lua` | `UI.SearchBox(parent, width, height, placeholder)`: a raw host button holding a `SearchBoxTemplate` edit box (`host.box`, inset 6/2/1) with its magnifier, clear button and placeholder, both at `body`. A click on the host focuses the box and hovering the box lights the host. With EllesmereUI the host takes the button skin and the template caps hide. Used by the Rep Finder (Search factions), Icon Search (Search icons) and the Crafting page (Search recipes); callers hook the box, never replace its scripts. `UI.SEARCH_DELAY` (0.15 s) is the wait after the last keystroke that Icon Search and the Crafting page share. |
| `Grid.lua` | `UI.Grid`, pure numbers (`ui_grid_test.lua`): the Board's 12 columns of 57 px with 8 px gutters from `PAD`, 6 tracks of 62 px with 8 px gaps from `TOP` 48, plus `BAND_TOP` 8, `BAND_H` 32 and `INSET` 6. `X(c)`, `Width(span)`, `Y(r)`, `Height(n)` and `Rect(c, span, r, n)` give the pixels (the last column ends at x 786, the last track at y 460). `Place(frame, page, c, span, r, n)` asserts a whole slot inside the grid, anchors `TOPLEFT`, sizes the frame and stamps `frame.gridSlot = { c, span, r, n }`, which the grid guard reads. |
| `TitleBand.lua` | `UI.TitleBand(page)`: the 32 px band at the top of a Board page. See [Title band](#title-band) below. |
| `Panel.lua` | `UI.Panel(page, opts)`: the fixed Board panel, and `Core/UI/ColumnHeader.lua`, its sortable column heads. See [Panel](#panel) below. |
| `TwoLineRow.lua` | `UI.TwoLineRow(parent, opts)`: the shared list row, 36 or 26 px. See [Board rows and cells](#board-rows-and-cells). |
| `TableRow.lua` | `UI.TableRow(parent, opts)`: the one-line 26 px table row, and `UI.TableRights(columns)`. See [Board rows and cells](#board-rows-and-cells). |
| `FilterButton.lua` | `UI.FilterButton(parent, opts)`: the "Label: choice" stretch dropdown. See [Board rows and cells](#board-rows-and-cells). |
| `StatCell.lua` | `UI.StatCell(parent, opts)`: a progress stat cell fed by a hub `Cell`. See [Board rows and cells](#board-rows-and-cells). |
| `FactLine.lua` | `UI.FactLine(parent)`: a label and value line. See [Board rows and cells](#board-rows-and-cells). |
| `MarkButton.lua` | `UI.MarkButton(parent, { state, onClick, width? })`: the mark-all stretch button, 52 px unless `width` matches it to its neighbours (map pin and target count). `state()` returns `active, tooltipLine, count`; `Refresh()` repaints. Its tooltip is the gold "Mark all on the map" and the grey count or reason. |
| `RequirementLine.lua` | `UI.RequirementLine(parent, opts)`: one requirement (`Set`, `SetLineWidth`, `SetEndRoom`). A met line shows the done check and an unmet one the `lockQuest` lock with red text, each centred in its icon-size square, the text at icon size plus the gap. `opts.icon` names a `UI.Textures` entry drawn at the icon size through `ApplyOrDot` instead of the check or lock, with the text always white; the Library Books hint lines use it for their map pin. A routable line (mouse enabled) shows the `UI.HOVER_ALPHA` wash on hover and keeps its white or red text. |
| `Watcher.lua`, `WatcherParts.lua` | `UI.Watcher`, the one movable text watcher shared by the Farm Tracker and the Rep Tracker as modes, and `UI.WatcherParts`, its pieces. See [Watcher](#watcher) below. |
| `Window.lua` | `UI.Window(opts)`: a movable window (`name`, `title`, `width`, `height`, `titleHeight` default 40, `settingsKey` for the saved position, `defaultPoint` for its initial position, `onSettings` for a Settings gear left of the close button, `closeTooltip` describing its close action, `alpha` for a see-through window: its own fill (`f.fill`) at that alpha instead of EUI's opaque window skin, `keyboard = false` to skip Escape handling, `onEscape`, `onShow`, `onHide`). A named window with keyboard handling is in `UISpecialFrames` only while in combat (`PLAYER_REGEN_DISABLED` to `PLAYER_REGEN_ENABLED`, and from creation when built in combat), so the game's own Escape closes the whole window there (the hub too, instead of `onEscape` stepping back a page), and its `OnKeyDown` does nothing; out of combat Escape stays the window's own. Strata `MEDIUM` with `SetToplevel`, so the world map (HIGH) stays above it. `RestorePosition`, `Toggle`, `SetTitle`. |

`UI.Style.SEP` is the middle dot separator (`" \194\183 "`) for sub-lines such as "Zone . hint".

Tooltip shapes follow one rule across the UI:

- An action control shows a gold verb title and a grey detail line: "Mark on the map" + the NPC, "Show" + the filter, "Add to favourites" + the faction, "Previous faction" + the target, "Hide completed" + the state.
- Data on hover shows a gold subject title, white data lines and grey secondary lines: at least one white line after the title, and grey lines only as secondary lines (rows, loss icons, the chain rep box titled by the chain).
- A plain `UI.ShowTooltip` is only for cut text shown in full or a single state word.

## EllesmereUI skin (`Core/Skin.lua`)

When EllesmereUI is loaded and has `RegisterSkin`, `Core/Skin.lua` registers "KlausisLittleHelpers" with EUI's public skinning API (`EllesmereUI.RegisterSkin`). Frames skinned before EUI calls back are queued and skinned then. Without EUI every function here does nothing, and `Core/Skin.lua` is, with `Features/TustUIXPBar/TustUIXPBar.lua`, the only file allowed to name EllesmereUI (`standalone_test.lua`).

- `UI.Accent` follows EUI's accent while skinned. `UI.Skinned` tells whether the skin is registered.
- `UI.SkinMedia(rel)` returns EUI's media path while skinned.
- `UI.SkinFont(fs)` gives a font string EUI's UI font at its own size and flags. `UI.Style.Text`, `UI.Style.SetText` and `UI.Font` call it; strings made before the skin registers are re-fonted then. EUI resolves its font once per session.
- The frame skins apply EUI's matching skin in `pcall`:

  | Function | EUI skin |
  |---|---|
  | `UI.SkinWindow` | `S.Shell` |
  | `UI.SkinButton` | `S.Button` |
  | `UI.SkinEditBox` | `S.EditBox` |
  | `UI.SkinPanel(frame, opts)` | `S.Panel` |
  | `UI.SkinInset` | `S.Inset` |
  | `UI.SkinPageButton(button, "<" or ">")` | `S.PageButton` |
  | `UI.SkinBarFill(statusBar, flat)` | `S.ApplyBarFill`; `flat` = EUI's flat or chosen fill texture instead of the bar's own art |
  | `UI.SkinCloseButton` | `S.CloseButton` |
  | `UI.SkinCheckbox`, `UI.SkinDropdown` | EUI's checkbox and dropdown skins |

  A frame's `OnSkinned` method runs after its skin, so it can hide its Blizzard art.
- `UI.SkinTab(button)` skins a button as an EUI tab instead of a button (`UI.Style.Button` with `tab = true`, `ns.CreateWindowButton(..., tab)`; no window passes `tab` today). It hides the button's own label at alpha 0 and drops its highlight lock, and falls back to the button skin when `S.Tab` is missing or errors. `UI.SetTabSelected(button, on)` (called by `SetPressed`) shows the selection through `S.SetTabSelection`, else EUI's `isSelected` flag. `UI.IsSkinnedTab(button)` tells whether a button is one.
- `UI.SkinReplaces(frame, ...)` names a frame's own fill and border, which hide once an EUI skin that borders that frame (Shell, Panel, Button, EditBox, Dropdown) applies. Each call adds to the frame's list, and parts named after that skin applied hide at once. `UI.IsSkinBordered(frame)` tells whether they did, so a part shown on hover stays hidden.
- `UI.PanelColor()` is EUI's panel colour while skinned, else the palette `panel`. `UI.PanelFill(parent, layer, fallback, alpha)` is a fill in it that repaints on looks changes: the `fallback` colour without EUI; `alpha`, when set, is kept in both looks, for see-through overlays.
- `UI.OnLooksChanged(target)` registers a function, or a table whose `OnLooksChanged` method runs, each kept once. It runs when the skin registers and on every EUI looks change, so accent-coloured elements register once at creation and repaint there.

With EUI loaded, controls are skinned and content stays flat (no bordered panels).

### Confirmation dialogs

`UI.Confirm(key, spec) -> shown` (`Core/UI/Confirm.lua`) is the one KLH StaticPopup confirmation. `spec = { text, accept, cancel?, button1?, button2? }`; the buttons default to `YES` and `NO`.

- The dialog is registered once per key, and again when the labels differ: `text` "%s", `OnShow` raises it to `FULLSCREEN_DIALOG`, `timeout` 0, `whileDead`, `hideOnEscape`.
- It returns false without `StaticPopup_Show`, or when that returns nil (every popup slot busy).
- `Core/Widgets.lua`'s confirm (`KLH_OPTIONS_CONFIRM`) and the route Stop action use it. The route confirmation guards against stopping a replacement route. The Options reload popup stays its own.

Test: `ui_confirm_test.lua`.

### Copy-text popup

`UI.CopyText(key, spec)` (`Core/UI/CopyText.lua`) shows a StaticPopup with an edit box holding `spec.value`, focused and fully selected for Ctrl+C, under the line `spec.text`; one button (`spec.button`, default `CLOSE`), Enter and Escape close it, no length limit. It returns whether the popup was shown. The Writ & Crate Planner's "Copy TSM search" uses it. Test: `ui_copytext_test.lua` (stub dialog; the client's own popup is not tested).

## Text style

`UI.Style` (`Core/UI/Style.lua`) is the only place fonts are set.

| Role | Font object | Size |
|---|---|---|
| `title` | GameFontNormalHuge | 20 |
| `heading` | GameFontNormalLarge | 16 |
| `body` | GameFontHighlight | 12 |
| `small` | GameFontHighlightSmall | 10 |
| `count` | NumberFontNormal, OUTLINE | 14, item counts only |
| `plain` | GameFontHighlight's shadow with the game's own font file (`UI.ClientFontPath()`), never EUI's font or text scale | 12, the note in the Boss Notes window |

- Colours: `gold`, `white`, `grey`, `green`, `red`, `warn` (`UI.Palette.warn`, #ff8700) and `accent`. Data colours are set afterwards with `SetTextColor`.
- `Text(parent, role, color, layer)` and `SetText(fs, role, color)` error on an unknown role or an unknown colour name. `UI.Style.Color(name)` itself falls back to white for one; the watcher and `ShowLinesTooltip` call it, so a misspelt colour shows white.
- `SetSized(fs, role, size)` sets a role's font at another size (the Boss Notes window, whose size is a setting).
- `MatchFont(fs, source)` gives a font string the font another one actually uses (for example a hidden measuring string).
- `DifficultyColor`, `QualityColor`.
- `ButtonFace(button, repaint)` makes a child frame over a button for its icons, kept as `button.faceFrame`, so EUI restrips keep them; `Button:SetActive` dims it, and it registers `repaint` for looks changes.
- `ROLES` is public for the tests.
- `Button` makes template buttons (`tab = true` for an EUI tab). Labels use KLH's own font objects `KLHButtonFont` and `KLHButtonDisabledFont` (see Settings widgets above); the Blizzard objects stand in when `CreateFont` is missing.
- `UI.Style.SEP` is the shared middle dot separator.
- `UI.Font(parent, size, ...)` is kept for the other windows and takes only 10, 12, 16 or 20; any other size errors.

`.tools/tests/typescale_test.lua` scans the Rep Finder, `Features/Books/`, `Features/WritCrate/UI/`, `Core/Hub/` and `Core/UI` for any other font call. It also walks `KLHHubWindow` (the rail and the Reputation page), the Books page inside it (a hint open, then the empty state) and the Writs page (a picked plan).

## Icon states

- An icon-only control idles at `UI.IDLE_ALPHA` and lights on hover.
- An icon inside a stretch button is drawn at 1, and the button carries the hover (and the pressed state, only for the current view).
- Exception: an icon that carries an on/off state (the Hide completed eye) idles at `UI.IDLE_ALPHA` while off, even inside a stretch button.

## Textures

`UI.Textures` (`Core/UI/Textures.lua`) is one named table of every texture (`NAMES`). An entry may give an EUI media path, a Blizzard atlas with its native size (`atlasNative` or `atlasDims`), a file fallback with its tint, rotation or desaturation, and a glyph centre. An atlas is never drawn above its native size, and keeps its own texture coordinates.

### Functions

| Function | Behavior |
|---|---|
| `Apply(tex, name)` | EUI media while skinned, else the Blizzard atlas when the client has it, else the file. Returns false when none applies, so the caller draws a plain fallback. An entry's `fileTint` colours its file fallback (reset when the texture takes another name). |
| `ApplyOrDot(texture, name, size)` | Applies a name at `DrawDims`, or draws the plain white `UI.Textures.DOT` (6 px) square and returns false. The one dot fallback of the mark control, the eye toggle and the quest state icons of rows and the detail page. |
| `Dot(texture)` | Draws that dot, clearing any tint, rotation and desaturation. `UI.IconButton` with `dot = true` uses it when its icon has no art. |
| `ApplyDone(texture, size)` | Draws the window's one done check: `stepCheck`, else `stepDone` at its native 9x11, else `met`. Returns width, height and the name used. |
| `DrawSize(name, size)` | The draw size, capped to an entry's `atlasNative`. |
| `DrawDims(name, size)` | Width and height: for an entry with `atlasDims` (a non-square atlas) capped at its native height, else `DrawSize` squared. |
| `Resolve(name, plain)` | The resolved art; `plain` skips the EUI media. A file entry also carries `pushed` and `disabled`. |
| `Asset(name)` | The resolved atlas or file and whether it is an atlas (for status bars and plain `SetTexture`; wrap it in parentheses where only the first value may pass). |
| `AtlasInfo(name)` | The atlas info when the client has it. |
| `CropIcon`, `GlyphOffset` | Icon cropping, and the offset that centres a glyph. |

Entry fields for the file fallback only: `fileDesaturate`, `fileRotation`. `atlasGlyph` (`{ x, y }`, the glyph centre as a fraction of the texture) is passed by `Resolve` as `glyph`, like a file entry's `glyph`, for `GlyphOffset`; `repLoss` = `{ 0.5, 0.43 }`, estimated from screenshots.

### Named textures

- `questRepeatableNow` is the game's `repeatableavailablequesticon` (native 24), else the available "!" desaturated and tinted `UI.Palette.repeatable`. Blue "!" = a repeatable to pick up; blue "?" (`questRepeatable`) = a repeatable ready to turn in.
- `barFlat` (the plain bar), `buttonHighlight`, `renownRadialFill`, `moneyGold`, `moneySilver`, `moneyCopper`.
- `pagePrev` and `pageNext`: EUI's `icons\eui-arrow-left` and `-right` for the skinned arrow, else the spellbook files with `pushed` and `disabled`.
- `itemUnknown` (file id 134400), `hubFishing` (136245, `Trade_Fishing`) and `hubFarming` (136248, `Trade_Mining`); both hub icons cropped, ids checked against the community listfile.
- Our own `Media/` files, no atlas or EUI media, 32x32 checked by `textures_test.lua`: `hubToday`, `hubRoute`, `hubReputation`, `hubWrits`, `hubCrafting`, `add`, `refresh`, `skip`, `reset`, `toggleOn`, `toggleOff`, `noteWindow`, `player` and `raidGroup`. The Writs page's price check chevrons `writCheap`, `writHigh` and `writDontBuy` are our own PNGs too, tinted in code.
- `loreBook`: `Campaign-QuestLog-LoreBook`, `atlasDims = { 36, 31 }` from wago.tools UiTextureAtlasMember for the wowf build, else the cropped `INV_Misc_Book_09` icon file (the book rows and the Library Books empty state). `hubBooks` is the same table.
- `dungeon` and `raid`, the route instance icons, fall back to `Interface\LFGFrame\LFGIcon-Dungeon` and `-Raid` (the Quest Route banner and entrance rows).
- `sortAsc` and `sortDesc`: EUI's up and down arrows, else the rotated chat arrow file.
- The Journeys renown ring, divider and bar, the favourite star pair (EUI `icons\eui-star-filled` and `icons\eui-star` while skinned), the upcoming clock, the overview status icons (`lockQuest` native 18, `stepCheck` native 19), and the quest log lock, step check and expand header atlases are named with their native sizes in mind and never drawn larger.

### Scan

No feature hard-codes a texture path or file id. `textures_test.lua` scans every TOC-listed `Features/RepFinder` file outside its `Data/`, every `Core/UI` file but `Textures.lua`, and `Core/UI.lua` for `Interface\` or `Interface/` in any case, any `Set...Atlas("` literal, `SkinMedia(`, six-digit file ids and `GetAtlasInfo`. `UI.SetArrowTexture`'s two lines are allowlisted, since its chain of a skinned atlas, two dropdown atlases and a file has no single Textures name.

## Media

`Media/` holds our own PNG icons, 32x32, rendered from their SVG sources in `scripts/media/<name>.svg` with `rsvg-convert -w 32 -h 32`. No texture points into another addon's folder (`textures_test.lua`).

- White, tinted in code: the price check chevrons (`writCheap`, `writHigh`, `writDontBuy`); the watcher's `stop.png` (an X: stopping a watcher session also closes the watcher), `pause.png`, `play.png` and `switch.png` (drawn at 10 px); `stop-square.png` (`stopSquare`, the stop tool of the Route page's Stops panel and of Today's running rows); the hub and panel icons `hub-today.png` (calendar), `hub-route.png` (dots on a path), `hub-reputation.png` (shield with a star), `hub-writs.png` (envelope), `hub-crafting.png` (anvil), `add.png`, `refresh.png`, `skip.png` (`>|`), `reset.png`, `toggle-on.png` and `toggle-off.png` (the pill switch).
- In their natural colours: the chain, and `quest-item.png`, a leather pouch with a gold "!" for item-start quests.

## Title band

`UI.TitleBand(page) -> band` (`Core/UI/TitleBand.lua`) is the 32 px band at the top of a Board page: a Frame at `TOPLEFT` (`PAD`, -`Grid.BAND_TOP`), `Grid.Width(12)` wide.

- `band.title`: `title` role, gold; `band:SetTitle(text)`. Capped at the band width less the shown actions, the `ACTION_GAP`s, `TITLE_GAP` and a 120 px minimum summary room; `band.titleCut` is true while capped.
- `band.summary`: one `body` white string 12 px after the title, no wrap. `band:SetSummary(main, rest)` puts `rest` after `UI.Style.SEP` in grey; nil or "" shows `main` only.
- `band:SetActions(list)`: frames anchored `RIGHT`, right to left from the band's right edge, 8 px apart, centred. Frames given before and missing now are hidden; nil or `{}` hides all. `band:Actions()` returns a copy of the shown frames of the last list, in order.
- `band:Layout()` re-anchors the shown actions and sets the summary width (at least 1) to end 8 px before the leftmost shown action. `SetTitle` and `SetActions` call it; a page calls it after showing or hiding an action itself.
- `band.summaryHit`: mouse on, anchored `LEFT` on the band at x 0, as wide as the title, `TITLE_GAP` and the summary, never past the leftmost shown action's left edge. `band:SetSummaryTip(lines)` shows `UI.ShowLinesTooltip(lines)`, plus the full title as a last grey line while `titleCut`. Without lines it shows a plain tooltip of the cut parts joined by newlines: the full title while `titleCut`, the uncoded full summary while it is cut (`UI.IsCut`).
- The hit keeps a `hover` flag. `SetTitle`, `SetSummary`, `SetSummaryTip`, `SetActions` and `Layout` re-tip it while hovered, and its `OnHide` clears hover and tooltip.
- The band registers itself through `UI.OnLooksChanged`; `band:OnLooksChanged()` runs `Layout()`, so widths follow EUI's font.

Test: `ui_titleband_test.lua`.

## Panel

`UI.Panel(page, opts) -> panel` (`Core/UI/Panel.lua`) is the fixed Board panel. `opts = { slot = { c, span, r, n }, title, count?, note?, footer = bool?, scroll = bool? }`; it is placed with `Grid.Place`, which stamps `gridSlot`.

### Parts

| Part | What it is |
|---|---|
| `panel.fill` | `UI.PanelFill` in `UI.Palette.raise` at `UI.TILE_ALPHA`. |
| `panel.header` | 26 px (`HEADER_H`), full width. |
| `panel.title` | `body` gold at `LABEL_X`, capped so the count, note and tools keep their room. |
| `panel.titleHit` | Anchored `LEFT` on the title, as wide as the title plus `COUNT_GAP` and the count and `NOTE_GAP` and the note when shown, `HEADER_H` high. A `hover` flag and its own `OnHide`. A plain tooltip of whichever of the title (cut), the count (`panel.countCut`) and the note (cut, or hidden for lack of room) is cut, joined by newlines; the setters re-tip it while hovered. |
| `panel.count` | `body` grey, 6 px after the title, capped at half the room left of the tools less the gap. |
| `panel.note` | `small` grey, 8 px after the count, else after the title; cut to the room left of the tools, hidden with none. |
| `panel.rule` | The header's last pixel row, y -25. |
| `panel.body` | From y -26 down to the footer top or the panel bottom. |
| `panel.area` | Scroll only: a `UI.ScrollArea` from x `INSET` to the panel's right edge. The content is `BodyWidth()` wide and the 8 px gutter holds the thumb. |
| `panel.footer` | 26 px, `footer = true` only, with `panel.footerRule` (its first pixel row) and `panel.footerText` (`small`, at `LABEL_X`). |
| `panel.empty` | A `UI.EmptyState` as wide as the body, centred on it. |

Both rules repaint through `UI.OnLooksChanged`, and `panel:OnLooksChanged()` re-runs the header layout, since widths follow EUI's font.

### Methods

- `SetTitle(text)`.
- `SetCount(text, colorName?)`: grey by default; an unknown name asserts, through `UI.Style.SetColor(fs, name)`.
- `SetNote(text)`: nil or "" hides count and note; the note then follows the title.
- `AddTool(key, button)`: re-parents the button to the header. The first added is rightmost at -`LABEL_X`, each next `ROW_GAP` left of it. A tool added hidden stays hidden until `ShowTool(key, true)`. Asserts at most 3 tools and on a repeated key.
- `ShowTool(key, on)`: shown tools close up; an unknown key does nothing.
- `SetFooter(text, colorName)`: default grey; asserts on a panel built without a footer.
- `Body()`: `area.content` or `body`.
- `BodyWidth()`: with scroll, width - `INSET` - gutter 8; else width - 2 x `INSET` (a 6-column scrolling panel's body is 368 px, a plain one 370). Page code reads `BodyWidth()`, never literals.
- `BodyHeight()`: height - 26, and - 26 more with a footer.
- `SetEmpty({ icon?, heading })`: shows the empty state and hides `panel.body`; nil reverses it.

### `Stack(frames, opts) -> height`

The one way rows enter a body.

- Re-parents each frame to `Body()`.
- `opts.columns` n (default 1) columns filled row-major, each `floor((BodyWidth() - (n - 1) * Grid.GUTTER) / n)` wide, `Grid.GUTTER` apart; `panel.columns` keeps n.
- Per column: y 0, `ROW_GAP` between frames, `GROUP_GAP` before a `UI.ZoneHeader` (marked `zoneHeader`) that is not first in its column.
- x: `INSET` without scroll, 0 with, plus the column offset and the frame's own `stackX` (for example `LABEL_X - INSET` for a label), which also narrows it.
- Width: through `SetRowWidth` when the frame has one (the one width protocol), else `SetWidth`.
- A frame with `stackSpan = "all"` spans every column: y 0 when first, else the tallest column plus `GROUP_GAP` (a zone header) or `ROW_GAP`; x the base plus its `stackX`; width `BodyWidth() - stackX`. Afterwards every column's height is that frame's bottom, and the next frames fill from column 1 again, row-major.
- Returns the tallest column; a scroll panel's content height is set to it, with no bottom pad.
- Capacity rule: the body holds `BodyHeight()` px, so a 6-track panel with a footer (360 px) fits nine 36 px rows (356 px), and a 4-track scroll panel (246 px) scrolls at seven.
- Every stacked frame is shown. Frames of the previous call that the new list drops lose their anchors and are hidden, but only while their parent is still this panel's body; the caller releases or reuses them. A frame another panel took (re-parented) is left alone by the old panel, whatever the call order: still shown, anchors kept.

### `Cells(cells)`

Re-parents stat cells to `Body()`, sizes each `floor((BodyWidth() - (n - 1) * Grid.GUTTER) / n)` x `BodyHeight()` through `SetCellSize`, and places them `Grid.GUTTER` apart from x `INSET` (0 with scroll) at y 0, calling `SetFirst` on the first. Cells of the previous call it drops are hidden, under the same parent rule as `Stack`. `panel.cells` keeps the list.

### `SetColumns(list)`

`SetColumns({ { key?, text, right | left, onClick?, sort? } })` puts one `UI.ColumnHeader` per entry into the header (`Core/UI/ColumnHeader.lua`, a `HEADER_H` Button, walk kind `columnHeader`; `panel.columnLabels[i]` is its small label and `label.columnHead` the head).

- With `right`, the label's right edge sits `right` px before the right edge of a body-wide row; with `left`, its left edge sits `left` px after the body's left edge. Label and arrow are anchored by their own edges, and the label is as wide as its text, never placed by justification. `UI.TableRights(columns)` gives the `right` offsets of a table row's columns.
- With `onClick(key)` the head takes the mouse, shows the shared hover wash and an action tooltip (gold "Sort by <text>", grey "Click to reverse." on the sorted column, else "Click again to reverse.") and reserves 14 px for its arrow.
- `sort = "asc"` or `"desc"` draws the label white with the 12 px `sortAsc` (up) or `sortDesc` (down) arrow outside the label (left of a right-aligned label, right of a left one); any other value draws it grey without one.
- An entry `{ key?, frame, left, width }` places the caller's frame instead (for example a search box): re-parented to the header, `LEFT` at `INSET + left`, `width` wide at its own height, hidden when a later list drops it. Its slot's head stays hidden, and `panel.columnFrames` holds the placed frames.
- The title ends before the leftmost head; nil removes them.

Tests: `ui_panel_test.lua`, `ui_panel_edges_test.lua`.

## Board rows and cells

### `UI.TwoLineRow`

`UI.TwoLineRow(parent, { height = 36 | 26, iconSize = 14 | 16 | 20, onClick(row, mouseButton), toolSlots? })` (`Core/UI/TwoLineRow.lua`) is the shared list row, a raw button: 36 px (title over a grey detail line) or 26 px (title with a grey note after it).

- `row:Set({ icon | iconFile | done = true, iconColor, title, titleColor, detail (36) | note (26), detailColor, bar, value, valueColor, dim, tooltip })` redraws every field; omitted ones clear.
  - Every `Set` first resets the icon's vertex colour, desaturation, rotation, texture coordinates and size, so nothing carries over in a pool.
  - `icon` is a `UI.Textures` name, `iconFile` a cropped game file, `done` the done check through `UI.Textures.ApplyDone`. `iconColor` (a `UI.Style.Color` name or `{ r, g, b }`) tints the icon.
  - `detailColor` colours line 2, grey again on the next `Set`. Colour names that are not strings are ignored.
  - `bar = { cur, max, color? | reaction? }` (36 px only; asserts on 26) shows a lazily made 4 px `UI.ProgressBar` (`row.progress`) at the text x, y -32 (flush with the row's bottom), as wide as line 2. Coloured by `color` (a name or rgb), else `ns.Reputation.Color(reaction)` read at call time, else the accent; hidden when absent.
  - A 36 px row with an empty line 2 anchors its title `LEFT` at the text x (centred), else `TOPLEFT` at -4.
  - `Set` resets dim but not the selection.
- The title and line 2 end 8 px before the value.
- `SetTools(list)` takes at most 3 16 px icon buttons parented to the row, right-aligned inside a 6 px edge. With `opts.toolSlots = n` (1 to 3, at most n tools) each tool keeps its own 16 px slot from the right edge whether shown or not, and the value sits left of all n slots, so values of rows with different tools form one column.
- A tool belongs to the row that last took it: the previous row drops it, unhovers and re-lays out. A tool the row drops is hidden, and shown again when a row takes it back.
- `SetSelected(on)`: accent wash at `UI.SELECTED_ALPHA` plus a 2 px accent bar. `SetDim(on)`: `row.content` at `UI.IDLE_ALPHA`, tools keep theirs.
- `SetRowWidth(w)` is the width protocol `Panel:Stack` uses; the row also re-fits on `OnSizeChanged`. `row:Layout()` re-fits after a tool is shown or hidden.
- Hover is a manual `UI.HoverWash`, also lit while a tool is hovered.
- The row owns its `OnHide` (callers use `HookScript`): hiding it clears hover, wash and tooltip, and its tools' hover flags.
- Tooltip: `tooltip` (lines, or a function returning them), else the cut title and line 2 in full.

Test: `ui_twolinerow_test.lua`.

### `UI.TableRow`

`UI.TableRow(parent, { columns, onClick(row, mouseButton) })` (`Core/UI/TableRow.lua`, walk kind `tableRow`) is the one-line 26 px (`HEADER_H`) table row, a raw button.

- A column is `{ key, width }` or `{ key, flex = true }` (one at most; it takes the rest), with `align = "RIGHT"`, `role = "body" | "small"`, `color` (a `UI.Style.Color` name) and `kind = "tool"` (a fixed slot for the done check or one 16 px icon button).
- Layout: a 20 px cropped icon at x 6; columns left to right from x 32 with 8 px gaps; the last ends 6 px from the edge.
- `row:Set({ icon | iconFile, cells, dim, tooltip })` redraws every field; omitted cells clear.
  - A text cell is `{ text, color?, icon?, iconTip? }`. `color` is a `UI.Style.Color` name or `{ r, g, b }` (such as an item quality colour), for that `Set` only, else the column's. `icon` is a 12 px `UI.Textures` name after the text.
  - `iconTip` (lines or a function of the row) makes that icon hoverable: `col.hit`, a 12 px Frame on the icon marked `cellHit` (walk kind `cellHit`), made on first use, shown and mouse-enabled (motion only; clicks go to the row) only while the icon shows with a tip. It keeps the row wash like a tool and shows `UI.ShowLinesTooltip`. `row:Retip()` rebuilds an open icon tooltip; `Set` calls it.
  - A tool cell is `{ done = true }` (the done check through `ApplyDone` at `SMALL_ICON`, `row.doneIcon`) or `{ tool = true }` (the 16 px `UI.IconButton` given once through `row:SetTool(key, tool)`).
- `Cell(key)` returns the font string or done texture, and the column. `ShowColumn(key, on)`: a hidden column gives its width to the flex column. `IsCut(key)`, `SetDim`, `SetRowWidth` (the `Panel:Stack` protocol).
- Hover: a manual `UI.HoverWash` that stays under a hovered tool.
- Tooltip: `tooltip` (lines or a function; `{}` = the owner shows its own, such as an item tooltip), else the gold first cell and every cut cell while one is cut.
- The row owns its `OnHide`.
- `UI.TableRights(columns)` gives each fixed column's distance from the row's right edge, for `panel:SetColumns`.

Test: `ui_tablerow_test.lua`.

### `UI.FilterButton`

`UI.FilterButton(parent, { label, choices, onPick(key), min?, max?, arrow?, detail(key)?, strict?, group? })` (`Core/UI/FilterButton.lua`) is the "Label: choice" 22 px stretch dropdown, marked `bandDropdown` (a title band counts it as a dropdown).

- `choices` is a list, or a function returning one, of `{ key, text, short?, button?, right?, disabled? }` (`right`: text at the menu row's right edge) and `{ divider = true }`.
- `b:SetState(key)` sets the text: `button` when the choice gives one, else the label and `short` or `text`. An unknown key takes the first choice, or with `opts.strict` none: the label alone.
- `b:Open(anchor)` opens the `UI.DropdownMenu` of full texts.
- Width: one width fitting the widest choice plus 24 px and the arrow, between `min` and `max`, measured on the hidden `b.measure`. `b:Needed()` is that unclamped width. Buttons given the same `group` table share the widest member's width; a `SetState` on one refits every member.
- `arrow = true` adds `b.arrow`, a 12 px `dropdownArrow` (pointing down, where the menu opens, as on the settings dropdowns) at `UI.IDLE_ALPHA` on the button face.
- Tooltip: gold label, grey the chosen text and the `detail`.
- Users: the Rep Finder's `R.UI.FilterButton` wraps it with "Show", at least the Rep Finder's `Layout.BAR_WIDTH` (180 px) and at most 220 px, growing with its widest choice; the search box follows its width through `OnSizeChanged`; the Crafting page's three dropdowns; the Boss Notes page's Raid and Boss. It is for Board pages only: a settings dropdown is the KLH dropdown field (`W.Dropdown`, see Options.md, Widgets).

Test: `ui_filterbutton_test.lua`.

### `UI.StatCell`

`UI.StatCell(parent, { width?, height?, first? })` (`Core/UI/StatCell.lua`) is a progress stat Button fed by a hub `Cell` through `cell:SetCell(c)`, `c = { title, value, valueColor?, cur?, max?, ticks?, detail?, detail2?, tip?, section?, target? }`.

| Part | Place |
|---|---|
| `label` (the title) | `small` grey at `LABEL_X`, -8 |
| `value` | `heading` at -22; `valueColor` a `UI.Style` colour name, white when missing, unknown or not a string |
| `bar` | a 6 px `UI.ProgressBar` at -44, shown only with numeric `cur` and `max`; `SetTicks` from `ticks` |
| `line1` (`detail`) | `small` white at -56 |
| `line2` (`detail2`) | `small` grey at -70 |
| `rule` | a 1 px full-height `UI.PaintRule` at x -4, hidden when `first` |

- `cell:SetCellSize(w, h)` re-fits text, bar and rule; `cell:SetFirst(on)` hides the rule. Pages place cells with `panel:Cells(cells)`, which calls both.
- With a `section` the cell has the hover wash, a data tooltip (gold title, white value and `detail`, grey `detail2` and `tip`, missing lines omitted) and a click that calls `ns.Hub.Open(section, target)` when the hub exists. A section cell with no value or detail text gets no gold-only tooltip and falls back to the inert rule below.
- Without a section, `cell.inert` is true: no wash, and a plain tooltip with the cut texts joined by newlines, only while one is cut.
- `SetCell` while hovered refreshes wash and tooltip.
- The cell owns its `OnHide` (clears hover, wash and tooltip); callers use `HookScript`.

Test: `ui_statcell_test.lua`.

### `UI.FactLine`

`UI.FactLine(parent)` (`Core/UI/FactLine.lua`) is a 22 px mouse-enabled Frame: `label` `small` grey at the left and `value` `body` right-justified at the right.

- `line:SetFact(label, value, colorName)`: white by default; an unknown name gives white.
- `line:SetLineWidth(w)` (aliased `SetRowWidth`, so `Stack` sizes it) limits the value to `w` less the label width less 8 (at least 1; unlimited until a width is set). The label is capped at half the line; the value takes the rest, at least 1 px.
- A plain tooltip with the cut label and value (newline-joined), only while one is cut, refreshed by `SetFact` and `SetLineWidth` while hovered.
- The line owns its `OnHide`; callers use `HookScript`.

Test: `ui_factline_test.lua`.

## Watcher

`UI.Watcher` (`Core/UI/Watcher.lua`) is the one movable text watcher that the Farm Tracker and the Rep Tracker share as modes. `UI.WatcherParts` (`Core/UI/WatcherParts.lua`) holds its pieces: `Setup`, `Draggable`, `MouseFrame`, `ItemLine`, `Cover`, `ActionTooltip`, `TooltipLines`, `DrawBar`, `SizeBar`, `DrawTitle`, `DrawHint`, `HeaderWidths`, `DrawHeader`.

The frame is MEDIUM strata, clamped to the screen, with a `UI.WATCHER_ALPHA` fill and a `UI.EDGE_ALPHA` border, and draggable from every part. Its position is `point` in the profile's `features.Watcher` settings, shared by both modes.

### Modes

`W.RegisterMode(key, mode)`. A mode has:

- `label`, `title()`, `view()`, `running()`, `paused()`, `pause()`, `stop()`, `pauseDetail` and `stopDetail`.
- Optional `tick()`, its per-second logic, which returns true when it changed what the mode shows.
- Optional `titleClick(button, mouseButton)` with `titleVerb` and `titleDetail` (a string or a list, one grey line each; `P.ActionTooltip(owner, verb, detail)` takes either). The title then registers left and right clicks and is a washed button whose tooltip is the gold verb and the grey detail lines. The Farm title opens the Today page; the Rep title opens the Reputation page on the tracked faction on a left click and the faction menu on a right click.
- Optional `legacyPointKey`: the feature key whose old `point` setting the watcher copies once into its own and clears, so a saved position survives the move.

### Ticker and API

- The watcher owns the one one-second `C_Timer.NewTicker` while any mode runs, started and cancelled in `W.Refresh`, which computes the running modes once. Each tick runs every running mode's `tick`, then one `W.Refresh`; the refresh is skipped while the shown mode is paused, unless a tick returned true.
- `W.Started(key)` shows that mode. `W.Refresh()` redraws the shown mode, else the first running one; none running hides the frame. `W.Place()` re-reads the position. `W.Frame()`, `W.Shown()`.

### Header

A stop icon (`stop.png`), a pause or play icon (`pause.png`, `play.png`: pause, resume) and, only while more than one mode runs, a switch icon (`switch.png`: show the other running mode; its session keeps running), each with an action tooltip. The text glyphs `x`, `||` / `>` and `<>` stand in only when the art is missing.

### View

`view()` returns `{ summary, rows, header?, hint?, bar? }`:

- `summary = { { label, value, color?, tooltip?, reserve?, indent?, labelColor? } }`: labels left and values right, ending one `PAD` (6 px) from the right edge like the bar, divider and cells. The header buttons never widen the value column.
  - `color`: a `UI.Style.Color` name, default white. `labelColor`: the same for the label, default gold.
  - `tooltip`: a list of `{ text, colorName }`.
  - `indent`: draws the label 10 px in (a sub-row); the label column is measured with the indent.
  - `reserve`: a template such as `00:00:00` measured on the hidden `frame.measure` string, so the value column is at least that wide.
- Then a divider.
- `header` (optional): one `small` grey label per cell column, right-aligned on the column edges; columns are then 8 px apart.
- `rows = { { name, cells, colors?, itemID?, tooltip? } }`: item rows whose cells are right-justified columns as wide as their widest cell or header. A row with `itemID` shows the game's item tooltip with its `tooltip` lines added.
- `bar = { cur, max, projected?, reaction, name, standingText }`: a 6 px `UI.ProgressBar` under the title in `ns.Reputation.Color(reaction)`, the track at `UI.TRACK_ALPHA` and `projected` as the lighter part. Tooltip: gold name, the standing text, "+N from held items" when projected exceeds cur.
- `hint = { text, tooltip }`: one small grey line under the summary.

The width only grows while a mode's session runs. It is kept per mode and resets on `W.Started`, when the shown mode changes and when the mode stops.

Test: `.tools/tests/ui_watcher_test.lua`, with the item row wash (white, `UI.HOVER_ALPHA`, full row, HIGHLIGHT layer) and a gold-title check of summary tooltips that a seeded white title must fail.
