# Deep Dive: Prices

## Overview

`ns.Prices` (`Core/Prices.lua`) is the one place KLH takes item prices from. Providers register with it, the Prices feature (`Features/Prices/Prices.lua`, key `Prices`, Forever, `alwaysOn`, a group on the General settings page, optional Auctionator and TradeSkillMaster) lets the player choose one, and features read the resolved provider at use time. The Writ & Crate Planner is the only user today. Craft Demand does not use it: its formulas are TradeSkillMaster strings, read through `ns.Tsm` directly.

## Load order

`Core/Tsm.lua` is listed in the TOC after `Core/Plain.lua`, `Core/Prices.lua` after `Core/Tsm.lua`, then `Core/Prices/Auctionator.lua` and `Core/Prices/Tsm.lua`. The feature lives in `Features/Prices/Prices.lua` (key `Prices`, titled "Prices", `"forever"` in `ns.FEATURE_CLIENTS`, `page = "general"`, `pageOrder = 2`: the "Prices" group of the General page; `current()` is the label of the provider in use). It has no hub entry, and its option getters read its own `ns.GetSettings("Prices")`.

## The option

| Setting | Default | Control |
|---|---|---|
| `provider` | `auto` | select "Take prices from" |
| `tsmPrice` | `dbminbuyout` | text "TSM price source" |
| `tsmUsual` | `dbmarket` | text "TSM usual price source" |


- "Take prices from": Automatic, Auctionator, TradeSkillMaster. An unavailable one reads "(not installed)" or "(not available)" and cannot be picked; its reason is in the description, with the fallback in use.
- Automatic takes the first available in order (Auctionator 1, TradeSkillMaster 2), so with exactly one present that one is used without a choice. A chosen but unavailable provider falls back the same way.
- "TSM price source" (default `dbminbuyout`) and "TSM usual price source" (default `dbmarket`): text fields, checked with `ns.Tsm.Valid` (`TSM_API.IsCustomPriceValid`) on set. An invalid one prints a chat line and keeps the old value; blank goes back to the default. Both are disabled with "TradeSkillMaster is not loaded." without it.
- `enable` seeds the resolution and calls `Pr.ProviderChanged()` on every `ADDON_LOADED`, so an addon that loads late takes over; a pick, a changed source and `onReset` (profile switch, copy, reset) call it too.

## `ns.Prices`

| Function | Purpose |
|---|---|
| `Pr.Register(spec)` | `key`, `label`, `order`, `available()` (returns `ok, reason, missing`), `price(itemID)`, `usual(itemID)`, `busy()`; optional `empty` and `usualFrom` texts, `history(itemIDs)`, `today(now)`, `listed(itemID)`. |
| `Pr.Providers()` | Rows `{ key, label, available, reason, missing }` in order. |
| `Pr.Provider()` | The chosen provider if available, else the first available, else nil. |
| `Pr.Chosen()` | The setting (`auto` for an unknown one) and whether it fell back. |
| `Pr.Get(key)` | A registered provider. |
| `Pr.Usable()` | True, or false with the reason: an installed provider's own (Auctionator's API changed), else "Needs Auctionator or TradeSkillMaster." |
| `Pr.Busy()` | Whether the resolved provider is busy. |
| `Pr.UsualPrices(prices, provider)` | The usual price per item; an item without one keeps its current price; nil when no item has one. |
| `Pr.OnProviderChanged(owner, fn(old, new))` | One change notice per owner, called under `pcall`. |
| `Pr.ProviderChanged(force)` | Re-resolves and notifies when the provider changed, or always with `force` (a TSM source text changed). The first call is silent. |
| `Pr.Source(field, default)`, `Pr.Positive(n)`, `Pr.Settings()` | Helpers for providers: a trimmed source setting, a positive number or nil, the feature's settings. |

`price` returns a positive copper price or nil; `usual` is the reference a verdict compares against, nil = none for that item.

## Providers

- `Core/Prices/Auctionator.lua` (`auctionator`, order 1): available with `Auctionator.API.v1.GetAuctionPriceByItemID`; installed without it reads "(not available)" with "Auctionator's API changed; update Auctionator or Klausi's Little Helpers.". `price` also returns the scan age. `history(itemIDs)` is `{ [itemID] = { [day] = low } }` from `Auctionator.Database:GetPriceHistory` (internal, under `pcall`), `today(now)` the Auctionator day number (`Constants.SCAN_DAY_0`, else 2020-01-01), `listed(itemID)` how many the last scan saw, `usual(itemID)` the median daily low of the last 14 days, `busy()` its full scan running (`State.IncrementalScanFrameRef.doingFullScan`, internal, guarded).
- `Core/Prices/Tsm.lua` (`tsm`, order 2): available while `ns.Tsm.Available()`. `price` and `usual` read the settings `tsmPrice` and `tsmUsual` through `ns.Tsm.Value` (`TSM_API.GetCustomPriceValue(source, "i:<id>")`). Never busy, no history.

## `ns.Tsm`

`Core/Tsm.lua` is the one reader of TradeSkillMaster's public API, used by the `tsm` price provider, Craft Demand and the Writ & Crate Planner. No other file names `TSM_API`.

| Function | Purpose |
|---|---|
| `Available()` | Whether TSM's API is there. |
| `AuctionVisible()` | `TSM_API.IsUIVisible("AUCTION")`; true only for a plain `true`. |
| `Value(source, itemID)` | `GetCustomPriceValue(source, "i:<id>")` under `pcall`, through `ns.Plain.Number`. |
| `Valid(source)` | `IsCustomPriceValid(source)`. |
| `Texts()` | TSM's saved custom source texts, read only. Nothing else of TSM's saved variables is read or written. |
| `Call` | The guarded call the functions above share. |

The test runner preloads it. Test: `tsm_core_test.lua`.

No file outside `Core/Prices/` reads Auctionator for prices; `prices_scan_test.lua` scans every TOC file and lists the two exceptions with reasons (`WritPlanList.lua`: the shopping list; `WritCrateDepth.lua`: scan due, scan start and search queue).

## Testing

- `prices_test.lua`: Automatic and the fallback for each combination of the two addons, both providers on stub APIs, the TSM sources, the feature's three options (values, labels, an unselectable pick, validation, disabled state, profile reset), late-loading addons and change notices.
- `prices_scan_test.lua`: the scan above, with seeded violations and stale exceptions failing.
- `tsm_core_test.lua`: `ns.Tsm`.
- The test runner preloads `Core/Tsm.lua`, `Core/Prices.lua` and both providers into every `ns`.

Live Auctionator and TradeSkillMaster calls are not tested.
