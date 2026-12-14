# Deep Dive: Options

`/klh settings` opens KLH's settings, a page of the KLH window. Its left sidebar lists the pages, flat, with no category level:

1. **General**: one group per shared choice: Waypoints ("Show waypoints with", "Route Waypoints"), Prices ("Take prices from", "TSM price source", "TSM usual price source") and Minimap Button ("Hide the minimap button"), then the summary of features whose addons are missing.
2. **One page per tool**, in the hub's order: Route, Reputation, Rep Tracker, Library Books, Writ & Crate Planner, Crafting, Farm Tracker. A tool without options still has its page with its help text and its Requires and optional-addon lines.
3. **QoL**: one page for the small helpers, each under a header line: Soulstone Reminder, Layer Change Prompt, Icon Search, TustUI Enhanced XP Bar, RestedXP Quest Sync. It is left out when the client has none.
4. **Profiles**.
5. **About**, last: what the addon is and the `/klh` help.

A feature picks its place with `page` in its spec: nothing for a page of its own (named by `pageTitle`, else `title`), `"qol"` for the QoL page, `"general"` for a group on General. `pageOrder` orders it among its kind; features without one follow in registration order. `ns.OptionsPageId(key)` is `general`, `qol` or the feature key. `ns.OpenFeatureOptions(key)` opens that page; for a feature on General or QoL it also scrolls the feature's header line to the top and tints it for three seconds.

Each shared choice has exactly one control, on General. A feature that depends on one lists the general feature in `uses` and gets one grey line instead of a second control, for example "Waypoints: TomTom. Change it under General."; the text comes from the general feature's `current()`. A control that stores into another feature's settings names them in `arg = { feature, key }` (Route Waypoints stores `features.TurnInRoute.waypoints`), and `options_test.lua` fails when two controls write the same setting. The Blizzard Settings AddOns entry opens the same window after closing Settings.

`Core/Options.lua` builds the options tree, adds help and dependency messages, and registers profile callbacks and the Blizzard entry. Missing required addons disable the feature controls and prefix descriptions with the requirement. Profile switches apply live features, run their reset callbacks and request a refresh; other changed features require a reload.

`Core/OptionsModel.lua` translates the tree to sidebar entries and page controls. It honours the AceConfig-style group, toggle, range, select, input, execute, description and header fields used by KLH and AceDBOptions, including ordering, dynamic names and descriptions, hidden and disabled state, inherited handlers, get/set, values, range limits and confirmation. Disabled state is the OR of the control and each ancestor group, evaluated with the control's info. This deliberately differs from AceConfigDialog's nearest-declared value rule so a child cannot override Requires gating. The tree is not registered with an AceConfig library. Unsupported fields include `validate`, `dialogHidden`, `guiHidden`, `dialogDisabled`, `guiDisabled`, select style `radio`, `multiselect`, `color`, `keybinding` and `plugins`.

Each control carries a row class: `toggle`, `field` (select, range), `input` or `action` (execute). In a feature block of the QoL and General pages the model moves the block's executes to its end, hands the Enable toggle to the block's header (the window draws it as a switch there) and drops the "Requires" line, which the header shows as a note. The Profiles page from AceDBOptions keeps its own order, since moving its buttons would part them from their descriptions.

The model also holds the layout rules as pure functions. `ns.OptionsGrid(items, columns)` starts a new row when the columns run out or the class changes. `ns.OptionsModel.Stack(rows, top)` places rows by the pair they form:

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

`Core/OptionsWindow.lua` draws the sidebar (160 px, one 26 px line per page in the look of the hub rail: hover wash, the current page with a 2 px accent bar; it scrolls when the list is taller than the view, and a cut label shows in a tooltip) and, right of a 1 px rule, the page: a gold heading and the page's controls in a three-column grid (188 px columns, 16 px gaps). Row heights are the widgets' own: a header 26, text its string height plus 4, every control row 24, an input 42 with its label above. Descriptions and headers span the full row; a control whose label or "Label: value" does not fit one column takes two or three, and every control's tooltip starts with its full label. Actions flow from the left edge of their row, 8 px apart, each as wide as its text. A switchable feature's header carries its Enable switch at the right edge, and while it is off the block's controls are dimmed. Sidebar labels are grey, the current one white, a page whose addons are missing dimmed; a thin rule sets General and the Profiles and About pages apart. A page picked in the sidebar starts at the top; a page opened for one feature scrolls that feature's header to the top of the view and tints it for three seconds. Every set or execute refreshes existing widgets and schedules a rebuild on a later frame. Rebuilding waits while a slider is dragged, a menu is open, or an input has focus. Confirmation uses the widget kit's popup before a pending action or value is committed.

Sliders drag in `step` increments and use `bigStep` on the mouse wheel; their value boxes accept direct input. Inputs commit on Enter or the OK button.

`ns.NotifyOptionsChanged()` requests an update after changes made outside a control's setter. `ns.BuildOptionsTable` remains a pure builder; `ns.RegisterOptions()` sets up runtime callbacks and the Settings entry.
