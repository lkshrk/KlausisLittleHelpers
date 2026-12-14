# Deep Dive: UI

## Overview

`Core/UI.lua` is the helper table `ns.UI`. The shared components in `Core/UI/` (one file each, all on `ns.UI`) and the optional EllesmereUI skin in `Core/Skin.lua` build on it. `Core/UI/WindowButton.lua` makes `ns.CreateWindowButton`, the small selectable button the options window uses.

The Quest Route window (`Features/TurnInRoute/RouteWindow.lua`, see [Route Planner](Route%20Planner.md)), the hub window `KLHHubWindow`, which holds the Rep Finder page (see [Core](<Core.md>) and [Rep Finder](<Rep Finder.md>)), and, as its Books and Writs pages, Library Books and the Writ & Crate Planner (see [Library Books](<Library Books.md>) and [Writ & Crate Planner](<Writ and Crate Planner.md>)) are built on `UI.Window` and the components below. A component starts in a feature's `UI/` folder and moves to `Core/UI/` when a second feature needs it. Windows and features use these components and menus, never EllesmereUI's directly.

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
- **`Core/UI/*.lua`**: the shared components (see below), in TOC order: `Palette`, `Textures`, `Style`, `Menu`, `Button`, `IconButton`, `ScrollArea`, `ProgressBar`, `ListRow`, `GroupHeader`, `ZoneHeader`, `HideToggle`, `EmptyState`, `MarkButton`, `Section`, `RequirementLine`, `Window`, `WindowButton`, `WatcherParts`, `Watcher`.
- **`Core/UI/WindowButton.lua`**: `ns.CreateWindowButton`.
- **`.tools/tests/ui_test.lua`**: tests `UI.Defer`, `UI.Accent` and `UI.SetArrowTexture`.
- **`.tools/tests/windowbutton_test.lua`**: tests `ns.CreateWindowButton` (click, selection mark, `SetActive`).

## Public Interface

### `ns.UI`

| Function | Behavior |
|---|---|
| `UI.Plural(n, one, many)` | `one` when `n` is 1, else `many` formatted with `n` (`"%d books to mark"`). |
| `UI.PaintRule(tex)` | The one rule paint: colours a texture with `UI.RuleColor()`. Every rule and divider uses it. |
| `UI.Layout` | The spacing feature windows share: `PAD` 14, `GROUP_GAP` 10, `ROW_GAP` 4, `BOTTOM` 10, `LABEL_X` 10, `HEADER_H` 26, `STATUS_ICON` 14, `SMALL_ICON` 12. The Rep Finder's `R.UI.Layout` copies these, and the Library Books and Writs pages use them directly. |
| `UI.FormatNumber(n)` | Rounds to the nearest integer and groups digits with commas. |
| `UI.FormatMoney(copper)` | Rounds copper; displays gold and rounded silver from 1g, silver and copper below, or copper alone. |
| `UI.Accent()` | Returns `0.05, 0.82, 0.62`, or EUI's accent while skinned. |
| `UI.RuleColor()`, `UI.CheckColor()` | Colour of every rule and check: the accent (rules at `UI.RULE_ALPHA`) while skinned, else the palette line or white. |
| `UI.HexCode(r, g, b)` | Six hex digits for colour codes. |
| `UI.TextWidth(fs)`, `UI.IsCut(fs, width)` | Unbounded text width, and whether a font string's text is wider than `width` (default its shown width; 0 or less counts as never cut). |
| `UI.HoverWash(frame, opts)` | The one hover wash: a white full-frame texture at `UI.HOVER_ALPHA` on the HIGHLIGHT layer, or with `manual = true` a hidden BACKGROUND one its owner shows. |
| `UI.SetArrowTexture(tex)` | Dropdown arrow: a skinned atlas, two dropdown atlases, then a file. |
| `UI.FontObject(size)` | The Blizzard font object for a size on the type scale: 10 `GameFontHighlightSmall`, 12 `GameFontHighlight`, 16 `GameFontNormalLarge`, 20 `GameFontNormalHuge`. Any other size errors. |
| `UI.Font(parent, size, r, g, b, a)` | Creates an OVERLAY font string with that size's font object and colour, re-fonted by EUI while skinned. Kept for the older windows; new code uses `UI.Style.Text`. |
| `UI.Solid(parent, layer, r, g, b, a)` | A colour texture. |
| `UI.Border(frame, r, g, b, a)` | Four 1 px edge textures. Returns an object with `SetColor`. |
| `UI.ShowTooltip(owner, text, anchor?)` / `UI.HideTooltip()` | `GameTooltip` with wrapped text, anchored at `anchor` (default `ANCHOR_RIGHT`). |
| `UI.ShowLinesTooltip(owner, lines, below?)` | `GameTooltip` from `{ left, right?, label?, header?, gold?, grey?, green?, warn?, rightColor? }` lines; `rightColor` names a `UI.Style.Color` for the right text, and a left-only line's `color` names one for its text. Scaled down when taller than 95% of the screen. `below` opens it under the owner. |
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

## Potential Improvements

- A scroll area's thumb cannot be dragged; only the mouse wheel scrolls.

## Settings widgets

`Core/Widgets.lua` and the files in `Core/Widgets/` expose `ns.Widgets`, the settings controls used by the options window: `Header`, `Paragraph`, `Checkbox`, `Dropdown`, `Slider`, `Action` and `Input`. They are built from the shared parts, so the settings look like the other pages: text through the `UI.Style` roles, the dropdown is a `UI.FilterButton`, buttons are 22 px stretch buttons, the header switch is a `UI.IconButton`, rules use `UI.PaintRule`, and inputs, value boxes and the checkbox box share one surface (`W.Kit.Surface`: the raise colour at `UI.TILE_ALPHA` with a 1 px edge in `UI.RuleColor()`, replaced by EUI's edit box border while skinned). A disabled control, and every control of a switched-off feature, is drawn at `UI.DISABLED_ALPHA`. The kit provides in-place refresh and confirmation handling (`UI.Confirm`) without an external GUI library.

Button labels: `UI.Style.Button` gives every KLH button its own font objects (`KLHButtonFont`, `KLHButtonDisabledFont`, copies of `GameFontHighlight` and `GameFontDisable` passed through `UI.SkinFont`), so labels are white and take EUI's font while skinned. EUI's button skin leaves the label font alone, and a font set on the label's font string is lost on the next button state change, which is why the font objects are ours.

## Alpha constants

`Core/UI.lua` defines every alpha the shared UI uses; no file keeps its own alpha literal (`repfinder_literals_test.lua` scans `Core/UI.lua`, `Core/UI/`, the settings widgets and page and the feature UI files for them).

| Constant | Value | Use |
|---|---|---|
| `UI.HOVER_ALPHA` | 0.06 | The white hover wash of rows, headers and menu rows (`UI.HoverWash`). |
| `UI.RULE_ALPHA` | 0.5 | Accent rules and dividers while skinned. |
| `UI.IDLE_ALPHA` | 0.6 | Idle icons and dimmed content. |
| `UI.DISABLED_ALPHA` | 0.35 | Disabled controls and the desaturated empty-state icon. |
| `UI.TILE_ALPHA` | 0.6 | The raise-colour fill of flat tiles. |
| `UI.TRACK_ALPHA` | 0.25 | Standing bar tracks. |
| `UI.SELECTED_ALPHA` | 0.15 | A selected row's tint. |
| `UI.WATCHER_ALPHA` | 0.7 | The watcher's background and title strip. |
| `UI.EDGE_ALPHA` | 0.8 | The watcher's border and rules. |

## Shared components (`Core/UI/`)

| File | Provides |
|---|---|
| `Palette.lua` | `UI.Palette` (`bg`, `panel`, `raise`, `line`, `lineSoft`, `text`, `text2`, `text3`, `good`, `red`, `warn` #ff8700, `gold`, `repeatable`) and `UI.Hex("#rrggbb")`. |
| `Textures.lua` | `UI.Textures`: one named table of every texture (`NAMES`). An entry may give an EUI media path, a Blizzard atlas with its native size (`atlasNative` or `atlasDims`), a file fallback and its tint, rotation or desaturation, and a glyph centre. `Apply(tex, name)` uses EUI media while skinned, else the atlas when the client has it, else the file, and returns false when none applies. `ApplyOrDot`, `Dot`, `ApplyDone` (the done check), `DrawSize`, `DrawDims`, `Resolve`, `Asset`, `AtlasInfo`, `CropIcon` and `GlyphOffset` build on it. An atlas is never drawn above its native size. The Writs page's price check chevrons are the names `writCheap`, `writHigh` and `writDontBuy` (our own `Media/` PNGs, tinted in code). The Board's icons are the names `hubToday`, `hubRoute`, `hubReputation`, `hubWrits`, `hubCrafting`, `add`, `refresh`, `skip` and `reset` (our own white 32x32 `Media/` PNGs, tinted in code), and `hubBooks`, which is the same table as `loreBook`. No feature hard-codes a texture path or file id. |
| `Style.lua` | `UI.Style`: the only place fonts are set. Five text roles, `title` (GameFontNormalHuge, 20), `heading` (GameFontNormalLarge, 16), `body` (GameFontHighlight, 12), `small` (GameFontHighlightSmall, 10) and `count` (NumberFontNormal, 14, item counts only); colours `gold`, `white`, `grey`, `green`, `red`, `warn` (`UI.Palette.warn`) and `accent`. `Text`, `SetText`, `MatchFont`, `Color`, `DifficultyColor`, `QualityColor`, `ButtonFace` (a child frame for a button's icons that survives EUI restrips) and `Button` (template buttons, `tab = true` for an EUI tab). `Text` and `SetText` error on an unknown role or colour name, while `UI.Style.Color(name)` itself falls back to white for one. |
| `Menu.lua` | `UI.DropdownMenu(anchor, items)`, `UI.ContextMenu(owner, items)`, `UI.CloseMenus`, `UI.IsMenuOpen`, `UI.OnMenuClosed`. A dropdown toggles closed for the same owner, shows at most 20 rows at once and is as wide as its anchor or, when wider is needed, as its widest label plus right text or check (`ui_menu_width_test.lua`). An entry is `{ text, right?, isActive?, checked?, disabled?, onClick }` or `{ divider = true }`: `disabled` draws the text and `right` at `UI.DISABLED_ALPHA`, takes no mouse, ignores a click and leaves the menu open; `isActive` is a radio choice that closes the menu, `checked` a check entry that toggles in place and keeps the menu open. The fallback menu sits on `FULLSCREEN_DIALOG` and hides on a mouse down outside it or on Escape. |
| `Button.lua` | `UI.Button(parent, opts)`: a flat `plain` or `primary` button (`text`, `width`, `height`, `icon`, `fill`, `hoverBorder`, `tooltip`, `onClick`) with `SetActive`, `SetPressed` and `SetSelected`. |
| `IconButton.lua` | `UI.IconButton(parent, opts)`: an icon-only control (`icon`, `size`, `iconSize`, `skin`, `idleColor`, `idleAlpha`, `tooltip` as text, lines or a function, `dot` for a plain dot fallback) that idles at `UI.IDLE_ALPHA` and lights on hover; `SetIcon`, `SetActive`, `SetPressed`, `SetIconSize`, `SetColor`. `UI.SettingsButton(parent, size, onClick)` is the shared gear. |
| `ScrollArea.lua` | `UI.ScrollArea(parent, opts)`: a scroll frame with a content child, a thumb in its gutter on a mouse-enabled track (`area.track`: a press on the thumb drags it, a press above or below pages by one view; hidden with the thumb), mouse wheel steps and pooled children (`Acquire`, `ReleaseAll`, `SetContentHeight`, `SetScroll`, `ScrollToTop`). |
| `ProgressBar.lua` | `UI.ProgressBar(parent, opts)`: a bar with a track (`SetValue`, `SetColor`, `SetBarWidth`). `bar:SetTicks(fractions)` draws 1 px, bar-high marks in `UI.Palette.text2` at alpha 1 (the line colour is the track's own, so it would vanish on the unfilled part) at x = floor(f * width), capped at width - 1; values outside 0..1 and non-numbers are skipped, nil or `{}` hides all, and `SetBarWidth` re-places them. A bar never given ticks owns none. |
| `ListRow.lua` | `UI.ListRow(parent, opts)`: an icon, title and subtitle row with selection, inert and off states. |
| `GroupHeader.lua` | `UI.GroupHeader(parent, opts)`, a collapsible header with a count, and `UI.Divider(parent, opts)`. |
| `Section.lua` | `UI.Section(parent, opts)`: a titled block with a text or a body frame (`SetContentWidth`, `SetTitle`, `SetText`, `Body`, `Layout`). |
| `ZoneHeader.lua` | `UI.ZoneHeader(parent, onToggle)`: the 26 px collapsible group header (`Set(key, text, count, collapsed)`, `SetStatus(name)`, `SetLocked(on)`). Blizzard look with the `options_listexpand` 3-slice, else a flat header with a rule. The Rep Finder's zone and kind groups and the Library Books continents use it. |
| `HideToggle.lua` | `UI.HideToggle(parent, { title, shownText, hiddenText, onToggle })`: a 22 px stretch button with an eye icon (open while shown, crossed out while hidden); `SetState(on)`. Used by the Rep Finder (Hide completed) and Library Books (Hide handed in). |
| `EmptyState.lua` | `UI.EmptyState(parent, width)`: a centred icon at 48, desaturated at `UI.DISABLED_ALPHA`, with a gold heading as wide as `width` (default 360; a panel passes its body width); `Set({ icon, heading })`. The caller anchors and shows it. |
| `SearchBox.lua` | `UI.SearchBox(parent, width, height, placeholder)`: a raw host button holding a `SearchBoxTemplate` edit box (`host.box`, inset 6/2/1) with its magnifier, clear button and placeholder, both at `body`. A click on the host focuses the box and hovering the box lights the host. With EllesmereUI the host takes the button skin and the template caps hide. Used by the Rep Finder (Search factions), Icon Search (Search icons) and the Crafting page (Search recipes); callers hook the box, never replace its scripts. `UI.SEARCH_DELAY` (0.15 s) is the wait after the last keystroke that Icon Search and the Crafting page share. |
| `Grid.lua` | `UI.Grid`, pure numbers (`ui_grid_test.lua`): the Board's 12 columns of 57 px with 8 px gutters from `PAD`, 6 tracks of 62 px with 8 px gaps from `TOP` 48, plus `BAND_TOP` 8, `BAND_H` 32 and `INSET` 6. `X(c)`, `Width(span)`, `Y(r)`, `Height(n)` and `Rect(c, span, r, n)` give the pixels (the last column ends at x 786, the last track at y 460). `Place(frame, page, c, span, r, n)` asserts a whole slot inside the grid, anchors `TOPLEFT`, sizes the frame and stamps `frame.gridSlot = { c, span, r, n }`, which the grid guard reads. |
| `TitleBand.lua` | `UI.TitleBand(page)`: the 32 px band at the top of a Board page, `Grid.Width(12)` wide at (`PAD`, -`BAND_TOP`). `band.title` (`title` role, gold; `SetTitle`; capped at the band width less the shown actions and 120 px of summary room), `band.summary` (one `body` white line 12 px after the title, no wrap; `SetSummary(main, rest)` with `rest` after `UI.Style.SEP` in grey, nil or "" for `main` only), `SetActions(list)` (frames anchored `RIGHT` to left from the band's right edge, 8 px apart; a frame given before and missing now is hidden, nil or `{}` hides all) and `Layout()`, which re-anchors the shown actions and sets the summary width (at least 1) to end 8 px before the leftmost one; `SetTitle` and `SetActions` call it, and a page calls it after showing or hiding an action itself. `SetSummaryTip(lines)` makes the summary's hover a `UI.ShowLinesTooltip`, else it shows the plain full text of a cut title and a cut summary. The summary hit keeps a hover flag: `SetTitle`, `SetSummary`, `SetSummaryTip` and `SetActions` re-tip it while hovered, and hiding the band clears the tooltip. The band registers through `UI.OnLooksChanged` and re-runs `Layout()` on a looks change, so widths follow EUI's font. |
| `Panel.lua` | `UI.Panel(page, { slot, title?, count?, note?, footer?, scroll? })`: a raise-coloured tile (`UI.PanelFill` at `UI.TILE_ALPHA`) placed with `Grid.Place`. A `HEADER_H` header holds the title (`body`, gold, capped so the count, note and tools keep their room), an optional grey count (capped at half the room left of the tools) and a small grey note (cut to its room, dropped when none is left); the title's hover shows, in plain text, whichever of the title, count and note is cut or hidden, re-tips when a setter changes them while hovered and clears when the panel hides, and up to three tool buttons (`AddTool(key, button)`, `ShowTool(key, on)`; right-aligned `ROW_GAP` apart, a tool handed over hidden stays hidden). The header's last pixel row is its rule and the footer's first pixel row is the footer's rule (`footer = true`, `SetFooter(text, colorName)`), so the body runs from y 26 to the footer top. With `scroll = true` the body is a `UI.ScrollArea` from `INSET` to the panel's right edge. `Body()`, `BodyWidth()` and `BodyHeight()` give the body frame and size; page code reads widths from `BodyWidth()`, never literals (a 6-column scrolling panel's body is 368 px, a plain one 370). `Stack(frames, opts)` is the one way rows enter a body: it re-parents each frame to `Body()`, fills `opts.columns` columns (default 1) row-major, each `floor((BodyWidth() - (n - 1) * Grid.GUTTER) / n)` wide with `Grid.GUTTER` between, and in each column puts the first frame at y 0, `ROW_GAP` between frames and `GROUP_GAP` before a `ZoneHeader` that is not first in its column. A frame's `stackX` indents it (for example `LABEL_X - INSET` for a label) and narrows it by as much. `SetRowWidth(w)` is the one width protocol: `Stack` sizes a frame with it when it has one, else with `SetWidth`. It shows the frames it stacks, hides and unanchors those it no longer lists, sets a scroll area's content height to the tallest column (no `BOTTOM` pad, so nine 36 px rows in 6 tracks do not scroll) and returns that height. `Cells(cells)` places stat cells across the body: re-parented to `Body()`, each `floor((BodyWidth() - (n - 1) * Grid.GUTTER) / n)` wide and `BodyHeight()` high, `Grid.GUTTER` apart from the body's left edge, the first without its rule; cells it no longer lists are hidden. A panel re-runs its header layout on a looks change. `SetEmpty(spec)` swaps the body for a `UI.EmptyState` as wide as the body; nil brings the body back. `SetColumns({ { key?, text, right | left, onClick?, sort? } })` puts one `UI.ColumnHeader` per entry into the header (an entry `{ key?, frame, left, width }` puts the caller's frame there instead, such as a search box: re-parented to the header, anchored `LEFT` at the body's left edge plus `left`, `width` wide at its own height, hidden when a later list drops it; its slot's head stays hidden and `panel.columnFrames` holds the placed frames) (`Core/UI/ColumnHeader.lua`, a `HEADER_H` Button, walk kind `columnHeader`; `panel.columnLabels[i]` is its small label and `label.columnHead` the head): with `right` the label's right edge sits `right` px before the right edge of a body-wide row, with `left` its left edge `left` px after the body's left edge; label and arrow are anchored by their own edges and the label is as wide as its text, never placed by justification. With `onClick(key)` the head takes the mouse, shows the shared hover wash and an action tooltip (gold "Sort by <text>", grey "Click to reverse." on the sorted column, else "Click again to reverse.") and reserves 14 px for its arrow; `sort = "asc"` or `"desc"` draws the label white with the 12 px `sortAsc` (up) or `sortDesc` (down) arrow outside the label (left of a right-aligned label, right of a left one), any other value grey without one (`UI.TableRights` gives the offsets of a table row's columns); the title ends before the leftmost head, and nil removes them. |
| `TwoLineRow.lua` | `UI.TwoLineRow(parent, { height?, iconSize?, onClick?, toolSlots? })` (`toolSlots = n`, 1 to 3, reserves n tool slots at the right edge whether a tool shows or not, so values of rows with different tools line up): a raw button row, 36 px (title over a grey detail line) or 26 px (`height = 26`: title with a grey note after it), icon 14, 16 or 20 px. `Set({ icon?, iconFile?, done?, iconColor?, title, titleColor?, detail? or note?, detailColor?, bar?, value?, valueColor?, tooltip?, dim? })` (an icon is a `UI.Textures` name, an `iconFile` a cropped game file, `done = true` the done check through `UI.Textures.ApplyDone`; `iconColor` tints it, a `UI.Style.Color` name or an `{ r, g, b }` table; every `Set` first resets the icon's vertex colour, desaturation, rotation, texture coordinates and size, so nothing carries over in a pool; `detailColor` colours line 2, grey again on the next `Set`; colour names that are not strings are ignored; `bar = { cur, max, color? | reaction? }` shows a 4 px `UI.ProgressBar` under line 2 at the text x, as wide as line 2, coloured by `color` (a name or rgb), else `ns.Reputation.Color(reaction)`, else the accent, hidden when absent, 36 px rows only; a 36 px row without line 2 centres its title; `Set` resets `dim` but not the selection), `SetSelected(on)` (accent wash at `UI.SELECTED_ALPHA` and a 2 px accent bar), `SetDim(on)` (content at `UI.IDLE_ALPHA`), `SetRowWidth(w)` and `Layout()`. The hover is a manual `UI.HoverWash`, also lit while the mouse is on one of its tools. `SetTools(list)` takes at most three tool buttons, right-aligned inside a 6 px edge; a tool that belongs to another row moves over (the old row unhovers and re-lays out), and a tool the row drops is hidden, and shown again when a row takes it back. The row owns its `OnHide` (hover and tooltip clear). A tooltip is `tooltip` (lines, or a function returning them), else the full title and detail while any of them is cut. |
| `TableRow.lua` | `UI.TableRow(parent, { columns, onClick? })`: a raw button row of one 26 px line for tables. A column is `{ key, width }` or `{ key, flex = true }` (one at most; it takes the rest), with `align = "RIGHT"`, `role` (`body` or `small`), `color` (a `UI.Style.Color` name) and `kind = "tool"` (a fixed slot for the done check or one 16 px icon button). A 20 px cropped icon sits at x 6, columns run left to right 8 px apart, the last ends 6 px from the edge. `Set({ icon?, iconFile?, cells, dim?, tooltip? })` redraws every field: a text cell is `{ text, color?, icon? }` (`color` a `UI.Style.Color` name or `{ r, g, b }`, such as an item quality colour, for this `Set` only; `icon` a 12 px `UI.Textures` name after the text), a tool cell `{ done = true }` or `{ tool = true }`; omitted cells clear. `SetTool(key, button)` gives a tool column its button once, `ShowColumn(key, on)` hides a column and hands its width to the flex column, `Cell(key)` returns the font string or done texture and the column, `IsCut(key)`, `SetDim`, `SetRowWidth` (the `Panel:Stack` protocol). Hover is the shared wash, kept while a tool is hovered; the tooltip is `tooltip` (lines or a function; `{}` when the owner shows its own, such as an item tooltip), else the first cell in gold and every cut cell while one is cut. The row owns its `OnHide`. `UI.TableRights(columns)` returns each fixed column's distance from the row's right edge. A text cell's `iconTip` (lines or a function of the row) makes its inline icon hoverable through a small hit frame that keeps the row's wash; `row:Retip()` rebuilds an open one. |
| `FilterButton.lua` | `UI.FilterButton(parent, { label, choices, onPick, min?, max?, arrow?, detail? })`: the "Label: choice" dropdown, a 22 px stretch button a title band counts as a dropdown (`bandDropdown`). `choices` is a list, or a function returning one, of `{ key, text, short?, button?, disabled? }` and `{ divider = true }`. `SetState(key)` sets the button text (`button` when the choice gives one, else the label and `short` or `text`); the menu and the tooltip (gold label, grey choice, grey `detail(key)`) use the full `text`. The button keeps one width, fitting its widest choice, between `min` and `max`. `arrow = true` adds a 12 px fold arrow at the right at `UI.IDLE_ALPHA`. The Rep Finder's "Show: <filter>" button and the Crafting page's three dropdowns use it. |
| `StatCell.lua` | `UI.StatCell(parent, { width?, height?, first? })`: a progress cell with a 1 px rule on its left edge (hidden for `first`). `SetCellSize(w, h)` re-fits its text and bar, `SetFirst(on)` hides the rule; a page places cells with `panel:Cells(cells)`, which calls both. `SetCell({ title, value, valueColor?, cur?, max?, ticks?, detail?, detail2?, section?, target? })` fills the grey `small` label, the `heading` value, an optional 6 px `UI.ProgressBar` (shown only when `cur` and `max` are numbers; `ticks` go to `SetTicks`) and two `small` lines (white, then grey). A cell with a `section` is a washed button that opens it through `ns.Hub.Open(section, target)`; without one it is inert, with no wash. Tooltip: a linked cell with a title and a value or detail shows the gold title, white value and detail and the grey second detail; otherwise only cut text is shown in full. |
| `FactLine.lua` | `UI.FactLine(parent)`: a 22 px label and value line, grey `small` label left and white `body` value right (`SetFact(label, value, colorName?)`). `SetLineWidth(w)` (also `SetRowWidth`, the width protocol `Stack` uses) caps the label at half the line and the value at the rest, each cut at its room; the tooltip shows whichever of the two is cut. |
| `MarkButton.lua` | `UI.MarkButton(parent, { state, onClick })`: the 52 px mark-all stretch button (map pin and target count). `state()` returns `active, tooltipLine, count`; `Refresh()` repaints. Its tooltip is the gold "Mark all on the map" and the grey count or reason. |
| `RequirementLine.lua` | `UI.RequirementLine(parent, opts)`: one requirement with the done check when met, or the lock and red text when not (`Set`, `SetLineWidth`, `SetEndRoom`). `opts.icon` names a `UI.Textures` entry drawn instead of the check or lock, with white text; the Library Books hint lines use it for their map pin. |
| `Watcher.lua`, `WatcherParts.lua` | `UI.Watcher`: the one movable text watcher shared by the Farm Tracker and the Rep Tracker as modes (`RegisterMode`, `Started`, `Refresh`, `Place`), with header buttons for stop, pause and the mode switch, summary lines, item rows, an optional standing bar and hint line; `UI.WatcherParts` holds its pieces. See the Farm Tracker and Rep Tracker deep dives. |
| `Window.lua` | `UI.Window(opts)`: a movable window (`name`, `title`, `width`, `height`, `titleHeight` default 40, `settingsKey` for the saved position, `defaultPoint`, `onSettings` for a gear left of the close button, `closeTooltip`, `keyboard = false` to skip Escape handling, `onEscape`, `onShow`, `onHide`). Strata `MEDIUM` with `SetToplevel`, so the world map stays above it. `RestorePosition`, `Toggle`, `SetTitle`. |

`UI.Style.SEP` is the middle dot separator (`" \194\183 "`) for sub-lines such as "Zone . hint".

Tooltip shapes follow one rule across the UI: an action control shows a gold verb title and grey detail lines ("Mark on the map" and the NPC); data on hover shows a gold subject title, white data lines and grey secondary lines. A plain `UI.ShowTooltip` is only for cut text shown in full or a single state word.

## EllesmereUI skin (`Core/Skin.lua`)

When EllesmereUI is loaded and has `RegisterSkin`, `Core/Skin.lua` registers "KlausisLittleHelpers" with it. Frames skinned before EUI calls back are queued and skinned then. Without EUI every function here does nothing, and `Core/Skin.lua` is, with `Features/TustUIXPBar/TustUIXPBar.lua`, the only file allowed to name EllesmereUI (`standalone_test.lua`).

- `UI.Accent`, `UI.Skinned`, `UI.SkinMedia(rel)` (EUI's media path while skinned) and `UI.SkinFont(fs)` (EUI's UI font at the string's own size and flags; strings made before the skin registers are re-fonted then).
- `UI.SkinWindow`, `UI.SkinButton`, `UI.SkinEditBox`, `UI.SkinPanel(frame, opts)`, `UI.SkinInset`, `UI.SkinPageButton(button, "<" or ">")`, `UI.SkinBarFill(statusBar, flat)`, `UI.SkinCloseButton`, `UI.SkinCheckbox` and `UI.SkinDropdown` apply EUI's matching skins in `pcall`. A frame's `OnSkinned` method runs after its skin.
- `UI.SkinTab(button)` skins a button as an EUI tab, falling back to the button skin when EUI has no tab skin or it errors; `UI.SetTabSelected` and `UI.IsSkinnedTab` go with it.
- `UI.SkinReplaces(frame, ...)` names a frame's own fill and border, which hide once an EUI skin that borders the frame applies.
- `UI.PanelColor()` and `UI.PanelFill(parent, layer, fallback, alpha)` give EUI's panel colour while skinned, else the palette.
- `UI.OnLooksChanged(target)` registers a function, or a table with an `OnLooksChanged` method, that runs when the skin registers and on every EUI looks change, so accent-coloured parts repaint.

### Confirmation dialogs

`UI.Confirm(key, spec)` shows a shared StaticPopup confirmation. `spec` has `text`, `accept`, optional `cancel`, `button1` and `button2`; it returns whether the dialog was shown. Settings widgets and the route Stop action use it. The route confirmation guards against stopping a replacement route.

### Copy-text popup

`UI.CopyText(key, spec)` (`Core/UI/CopyText.lua`) shows a StaticPopup with an edit box holding `spec.value`, focused and fully selected for Ctrl+C, under the line `spec.text`; one button (`spec.button`, default `CLOSE`), Enter and Escape close it, no length limit. It returns whether the popup was shown. The Writ & Crate Planner's "Copy TSM search" uses it. Test: `ui_copytext_test.lua` (stub dialog; the client's own popup is not tested).
