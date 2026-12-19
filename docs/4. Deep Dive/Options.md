# Deep Dive: Options

`/klh settings` opens KLH's settings, a page of the KLH window. Its left sidebar lists the pages, flat, with no category level:

1. **General**: one group per shared choice: Waypoints ("Show waypoints with", "Route Waypoints"), Prices ("Take prices from", "TSM price source", "TSM usual price source") and Minimap Button ("Hide the minimap button"), then the summary of features whose addons are missing.
2. **One page per tool**, in the hub's order: Route, Reputation, Rep Tracker, Library Books, Writ & Crate Planner, Crafting, Farm Tracker. A tool without options still has its page with its help text and its Requires and optional-addon lines.
3. **QoL**: one page for the small helpers, each under a header line: Soulstone Reminder, Layer Change Prompt, Icon Search, TustUI Enhanced XP Bar, RestedXP Quest Sync. It is left out when the client has none.
4. **Profiles**.
5. **About**, last: what the addon is and the `/klh` help.

A feature picks its place with `page` in its spec: nothing for a page of its own (named by `pageTitle`, else `title`), `"qol"` for the QoL page, `"general"` for a group on General. `pageOrder` orders it among its kind; features without one follow in registration order. `ns.OptionsPageId(key)` is `general`, `qol` or the feature key. `ns.OpenFeatureOptions(key)` opens that page; for a feature on General or QoL it also passes the key on, `ns.OpenOptions(pageId, featureKey)` -> `ns.Hub.Open("settings", { page, feature })`, so the window scrolls the feature's header line to the top and tints it for three seconds. The settings are the hub's hidden `settings` section.

Each shared choice has exactly one control, on General. A feature that depends on one lists the general feature in `uses` and gets one grey description line, `uses_<key>`, on its page instead of a second control, for example "Waypoints: TomTom. Change it under General."; the text comes from the general feature's `current()`. A control that stores into another feature's settings names them in `arg = { feature, key }` (Route Waypoints stores `features.TurnInRoute.waypoints`), and `options_test.lua` fails when two controls write the same setting. The Blizzard Settings AddOns entry opens the same window after closing Settings.

`Core/Options.lua` builds the options tree, flat: `general` (one group per general feature by `pageOrder`, then the "unavailable" summary), one page per own-page feature, `qol` (left out while empty), `profiles` and `about` (last). It adds help and dependency messages, and registers profile callbacks and the Blizzard entry. Missing required addons disable the feature controls and prefix descriptions with the requirement. Profile switches apply live features, run their reset callbacks and request a refresh; other changed features require a reload.

`Core/OptionsModel.lua` translates the tree to flat sidebar entries `{ id, label, description, gated }` (no levels or headings; `gated` = the page's feature misses an addon) and page controls. It honours the AceConfig-style group, toggle, range, select, input, execute, description and header fields used by KLH and AceDBOptions, including ordering, dynamic names and descriptions, hidden and disabled state, inherited handlers, get/set, values, range limits and confirmation. Disabled state is the OR of the control and each ancestor group, evaluated with the control's info. This deliberately differs from AceConfigDialog's nearest-declared value rule so a child cannot override Requires gating. The tree is not registered with an AceConfig library. Unsupported fields include `validate`, `dialogHidden`, `guiHidden`, `dialogDisabled`, `guiDisabled`, select style `radio`, `multiselect`, `color`, `keybinding` and `plugins`.

Each control carries a row class, `class`: `toggle`, `field` (select, range), `input` or `action` (execute); headers and descriptions have none. In a block marked `feature = true` in the tree (a feature block of the QoL and General pages) `M.Page` moves the block's executes to its end, hands the Enable toggle to the block's header as `header.toggle` (the window draws it as a switch there) instead of listing it, and drops the "Requires" line, which the header shows as `header.note`. The Profiles page from AceDBOptions keeps its own order, since moving its buttons would part them from their descriptions.

The model also holds the layout rules as pure functions. `ns.OptionsGrid(items, columns)` takes spans or `{ span, class }` items and starts a new row when the columns run out or the class changes. `M.RowKind(control)` is `header`, `text`, `action` or `control` (nil for an empty description). `M.RowGap(prev, kind)` gives the gap for a pair, and `ns.OptionsModel.Stack(rows, top)` sets each row's `top` and returns the bottom, 10 px under the last row:

| From | To | Gap |
|---|---|---|
| header | first content | 8 |
| text | text | 0 |
| text | control or action row | 8 |
| control row | control row | 4 |
| control row | text | 8 |
| control or action row | action row | 10 |
| any row | next header | 24 |
| last row | content bottom | 10 |

An empty full-width description is a zero-height break: it ends the grid row and takes no gap.

## The window

`Core/OptionsWindow.lua` is the settings page inside the hub: `Win.Build(host, w, h)` and `Win.Show(_, { page, feature })`, the `build` and `show` of the hub's `settings` section (`Core/Hub/Settings.lua`).

It draws the sidebar, `Win.sidebar` (a `UI.ScrollArea`, 160 px, one `HEADER_H` 26 px line per page stacked with no gap, label at `LABEL_X`, in the look of the hub rail: the shared hover wash, the current page with a 2 px accent bar `b.bar` at its left edge; it scrolls when the list is taller than the view, the selected line is scrolled into view, and a cut label shows in a plain tooltip) and, right of a 1 px `UI.PaintRule` divider (`Win.divider`), the page: the title (`heading` gold, 28 px) and the page's controls in a three-column grid (598 px content, 188 px columns, 16 px gaps), placed by `ns.OptionsGrid` and `ns.OptionsModel.Stack`.

Row heights are the widgets' own: a header 26, text its string height plus 4, every control row 24, an input 42 with its label above. Descriptions and headers span the full row; toggles, fields (dropdowns and sliders), inputs and actions each get rows of their own; a control whose label or "Label: value" does not fit one column takes two, then three (`widget:LabelCut()`), and every control's tooltip starts with its full label. Actions flow from the left edge of their row, 8 px apart, each as wide as its text. A header with `control.toggle` carries the feature's Enable switch at the right edge, and while it is off every control down to the next header is dimmed (`SetDim`).

Sidebar labels are `body` grey, the current one white, a gated page's at `UI.DISABLED_ALPHA`. Two 1 px `UI.PaintRule` rules (`Win.dividers`) sit under General and above Profiles (above About when there is no Profiles page), each in 9 px of extra room.

A page picked in the sidebar starts at scroll 0. `Win.focus` (set by `Win.Show` from `target.feature`) names the feature whose header (`<key>` on General, `<key>_header` on QoL) is scrolled to the top of the viewport (scroll 0 when it is the page's first row, clamped to the page) and tinted by `Win.mark` (accent at `UI.SELECTED_ALPHA`) for 3 seconds or until another page is picked.

Every set or execute refreshes existing widgets and schedules a rebuild on a later frame. Rebuilding waits while a slider is dragged, a menu is open, or an input has focus. Confirmation uses the widget kit's popup before a pending action or value is committed.

Sliders drag in `step` increments and use `bigStep` on the mouse wheel; their value boxes accept direct input. Inputs commit on Enter or the OK button.

`ns.NotifyOptionsChanged()` requests an update after changes made outside a control's setter. `ns.BuildOptionsTable` remains a pure builder; `ns.RegisterOptions()` sets up runtime callbacks and the Settings entry.

## Widgets

`Core/Widgets.lua` and `Core/Widgets/` (`Checkbox`, `Dropdown`, `Slider`, `Action`, `Input`, listed in the TOC after `Core/Widgets.lua`) are `ns.Widgets`, the settings controls. They are built from the shared text roles and parts: no `UI.Font`, no colour or alpha literal. The literals, typescale and button-contract scans cover them. The names `Action` and `Paragraph` keep those scans from reading the constructors as `Style.Button` and `Style.Text` calls.

`W.Kit` (`K`) is what the files share: `ROW_H` 24, `LABEL_H` 18, `New`, `Label`, `Desc`, `Ask` (confirmation through `UI.Confirm`, popup key `KLH_OPTIONS_CONFIRM`), `TipLines` (gold label, white desc), `AddTooltip`, `Finish`, `Surface(frame)` (the one input surface: raise fill at `UI.TILE_ALPHA` and a 1 px `UI.RuleColor()` edge repainted on looks changes, both in `UI.SkinReplaces`) and `EditBox(parent)` (`body` text on that surface, `UI.SkinEditBox`).

Every widget has `frame`, `SetWidth`, `Width()` (the drawn width, for the action row), `Height()`, `SetEnabled`, `SetDim` (its block is switched off), `Refresh`, `LabelCut()`, `HasFocus` and `Commit(value, opts)`. A disabled or dimmed widget is its frame at `UI.DISABLED_ALPHA`.

| Widget | Shape |
|---|---|
| `W.Header` | 26 px: `label` (`body` gold at `LABEL_X`), `rule` (a `UI.PaintRule` on the last pixel row), `note` (`small` grey right of the title for `opts.note`, "Requires: <addons>"; the title is grey then), `switch` (only with `opts.toggle`: a 16 px `UI.IconButton` at the right edge, `toggleOn` at alpha 1 or `toggleOff` at `UI.IDLE_ALPHA`, never accent-tinted; tooltip gold "Switch on <title>" / "Switch off <title>", grey "It is on." / "It is off." and the toggle's desc; off: the title is grey). |
| `W.Paragraph` | Grey text, `body` for `fontSize` medium or large, else `small`; height = string height + 4, 0 for an empty label. |
| `W.Checkbox` | 24 px row: `box` 14 px on the surface, `check` the `checkmark` texture at `SMALL_ICON` in `UI.CheckColor()`, `label` `body` white, `hit` the one raw Button over box and label with the manual hover wash, `checked`. |
| `W.Dropdown` | A `UI.FilterButton` with `arrow` and `strict`, "Label: value", 150 px up to its cell; `LabelCut` while `button:Needed()` exceeds the cell; its menu commits to the options it opened with. |
| `W.Slider` | 24 px row: inline `label`, a 4 px `track` in the accent at `UI.TRACK_ALPHA`, `fill` at 1 up to the 8x14 `thumb`, a 48 px value box; `step` on drag, `bigStep` on the wheel. |
| `W.Action` | A 22 px stretch `UI.Style.Button`, text + 24 wide, at least 96, at most its cell; `LabelCut` asks for a second column. |
| `W.Input` | Label above, 18 + 24 high, with the OK stretch button while the text differs. |

## Tests

- `optionsmodel_test.lua`: the model, grid and gap rules.
- `widgets_test.lua`, `uisurfaces_test.lua`: the widgets and the input surface.
- `optionswindow_test.lua`: the window.
- `options_test.lua`: every sidebar line and control label of the real pages fits at real widths (an action label within a two-column button), every real page's row tops follow the gap table (with a seeded 2 px violation), a feature's actions form its last row; the coverage inventory of every option; two controls writing one setting key fail (seeded), and so does a feature that resolves to no page.
