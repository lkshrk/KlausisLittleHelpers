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
- **Scroll areas**: `UI.ScrollArea` has an 8 px gutter, scrolls 40 px a mouse-wheel step and shows a thumb for the position.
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

`Core/Widgets.lua` exposes `ns.Widgets`, the reusable settings controls used by the options window. The kit provides controls, in-place refresh and confirmation handling without an external GUI library.

## Alpha constants

`Core/UI.lua` defines every alpha the shared UI uses; no file keeps its own alpha literal (`repfinder_literals_test.lua` scans `Core/UI.lua`, `Core/UI/` and the Rep Finder UI for them).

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
| `Textures.lua` | `UI.Textures`: one named table of every texture (`NAMES`). An entry may give an EUI media path, a Blizzard atlas with its native size (`atlasNative` or `atlasDims`), a file fallback and its tint, rotation or desaturation, and a glyph centre. `Apply(tex, name)` uses EUI media while skinned, else the atlas when the client has it, else the file, and returns false when none applies. `ApplyOrDot`, `Dot`, `ApplyDone` (the done check), `DrawSize`, `DrawDims`, `Resolve`, `Asset`, `AtlasInfo`, `CropIcon` and `GlyphOffset` build on it. An atlas is never drawn above its native size. The Writs page's price check chevrons are the names `writCheap`, `writHigh` and `writDontBuy` (our own `Media/` PNGs, tinted in code). No feature hard-codes a texture path or file id. |
| `Style.lua` | `UI.Style`: the only place fonts are set. Five text roles, `title` (GameFontNormalHuge, 20), `heading` (GameFontNormalLarge, 16), `body` (GameFontHighlight, 12), `small` (GameFontHighlightSmall, 10) and `count` (NumberFontNormal, 14, item counts only); colours `gold`, `white`, `grey`, `green`, `red`, `accent`. `Text`, `SetText`, `MatchFont`, `Color`, `DifficultyColor`, `QualityColor`, `ButtonFace` (a child frame for a button's icons that survives EUI restrips) and `Button` (template buttons, `tab = true` for an EUI tab). `Text` and `SetText` error on an unknown role or colour name, while `UI.Style.Color(name)` itself falls back to white for one. |
| `Menu.lua` | `UI.DropdownMenu(anchor, items)`, `UI.ContextMenu(owner, items)`, `UI.CloseMenus`, `UI.IsMenuOpen`, `UI.OnMenuClosed`. A dropdown toggles closed for the same owner, shows at most 20 rows at once and is as wide as its anchor or, when wider is needed, as its widest label plus right text or check (`ui_menu_width_test.lua`). An entry is `{ text, right?, isActive?, checked?, disabled?, onClick }` or `{ divider = true }`: `disabled` draws the text and `right` at `UI.DISABLED_ALPHA`, takes no mouse, ignores a click and leaves the menu open; `isActive` is a radio choice that closes the menu, `checked` a check entry that toggles in place and keeps the menu open. The fallback menu sits on `FULLSCREEN_DIALOG` and hides on a mouse down outside it or on Escape. |
| `Button.lua` | `UI.Button(parent, opts)`: a flat `plain` or `primary` button (`text`, `width`, `height`, `icon`, `fill`, `hoverBorder`, `tooltip`, `onClick`) with `SetActive`, `SetPressed` and `SetSelected`. |
| `IconButton.lua` | `UI.IconButton(parent, opts)`: an icon-only control (`icon`, `size`, `iconSize`, `skin`, `idleColor`, `idleAlpha`, `tooltip` as text, lines or a function, `dot` for a plain dot fallback) that idles at `UI.IDLE_ALPHA` and lights on hover; `SetIcon`, `SetActive`, `SetPressed`, `SetIconSize`, `SetColor`. `UI.SettingsButton(parent, size, onClick)` is the shared gear. |
| `ScrollArea.lua` | `UI.ScrollArea(parent, opts)`: a scroll frame with a content child, a thumb in its gutter, mouse wheel steps and pooled children (`Acquire`, `ReleaseAll`, `SetContentHeight`, `SetScroll`, `ScrollToTop`). |
| `ProgressBar.lua` | `UI.ProgressBar(parent, opts)`: a bar with a track (`SetValue`, `SetColor`, `SetBarWidth`). |
| `ListRow.lua` | `UI.ListRow(parent, opts)`: an icon, title and subtitle row with selection, inert and off states. |
| `GroupHeader.lua` | `UI.GroupHeader(parent, opts)`, a collapsible header with a count, and `UI.Divider(parent, opts)`. |
| `Section.lua` | `UI.Section(parent, opts)`: a titled block with a text or a body frame (`SetContentWidth`, `SetTitle`, `SetText`, `Body`, `Layout`). |
| `ZoneHeader.lua` | `UI.ZoneHeader(parent, onToggle)`: the 26 px collapsible group header (`Set(key, text, count, collapsed)`, `SetStatus(name)`, `SetLocked(on)`). Blizzard look with the `options_listexpand` 3-slice, else a flat header with a rule. The Rep Finder's zone and kind groups and the Library Books continents use it. |
| `HideToggle.lua` | `UI.HideToggle(parent, { title, shownText, hiddenText, onToggle })`: a 22 px stretch button with an eye icon (open while shown, crossed out while hidden); `SetState(on)`. Used by the Rep Finder (Hide completed) and Library Books (Hide handed in). |
| `EmptyState.lua` | `UI.EmptyState(parent)`: a centred icon at 48, desaturated at `UI.DISABLED_ALPHA`, with a gold heading; `Set({ icon, heading })`. The caller anchors and shows it. |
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
