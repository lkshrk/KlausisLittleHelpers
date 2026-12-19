# Deep Dive: Minimap Button

## Overview

`Features/MinimapButton/MinimapButton.lua` adds a minimap button on retail and Forever. Left-click opens the hub window (the bare `/klh` path, `ns.RunCommand("")`, so the one-time intro line shows there too); right-click opens the settings; drag moves the button. The addon compartment entry offers the same clicks. There is no menu.

## Files

- **`Features/MinimapButton/MinimapButton.lua`**: LibDataBroker launcher, LibDBIcon registration, tooltip, click handlers and options.
- **`Core/Core.lua`**: the bare `/klh` handler the left-click shares.
- **`KlausisLittleHelpers.toc`**: addon compartment callbacks.
- **`.tools/tests/minimapbutton_test.lua`**: button, click, settings and compartment tests.

## Implementation

The always-on `MinimapButton` feature registers a LibDataBroker-1.1 launcher named `KlausisLittleHelpers` with the Mechanical Squirrel icon, then registers it with LibDBIcon-1.0. Both libraries are looked up silently through LibStub; if either is missing, the feature does nothing. EllesmereUI's minimap module can collect LibDBIcon buttons into its flyout.

The button and the compartment entry share one click handler: `LeftButton` calls `ns.RunCommand("")`, `RightButton` calls `ns.OpenOptions()`. The tooltip reads "Left-click: open", "Right-click: settings" and "Drag: move". Helper entries (Farm Tracker, Turn-in Route, Writ & Crate Planner, Rep Finder, Library Books) live on the hub's Helpers page; a feature's `launcher` is only that page's default Open.

## Options and settings

The button is shown by default. "Hide the minimap button", the one setting, sits in the "Minimap Button" group of the General page (`page = "general"`, `pageOrder = 3`). It writes LibDBIcon's `hide` flag (default `false`), and its `set` calls LibDBIcon's `Refresh`, so the icon updates at once; `/klh`, the key binding and the addon compartment entry keep working while it is hidden. LibDBIcon stores `minimapPos` in the feature's profile settings. On a profile switch, copy or reset, `onReset` refreshes the icon with the current settings.

## Testing in game

- Left-click the button and compartment entry to open the hub window; right-click each to open settings.
- Drag the button, then switch profiles to check its position.
- Check the Helpers page: a running helper offers Open, Start or Stop and its gear, one that is off reads "Off" with only its gear, and one missing an addon reads "Requires: ...".
