# Craft Demand

## Overview

TradeSkillMaster Craft Demand (key `CraftDemand`, WoW Forever only) ranks every profession recipe by the gold it should earn a day. It shows the result on the Crafting page of the KLH window and as a block on item tooltips.

KLH holds no formula and no threshold. Every gate, the deposit loss, the units a day and the gold a day live in six TradeSkillMaster (TSM) custom sources that you create once in TSM. KLH only asks TSM for the value of those sources per item, so the page, the tooltips and your TSM crafting and auctioning operations judge a recipe by the same strings.

The feature needs TradeSkillMaster and no other addon. The recipes come from KLH's own data file. While a custom source is missing, the page and the tooltip block read "TSM setup needed".

## What the player sees

### The Crafting page

Open it from the KLH window (Tools, Crafting) or with `/klh demand`.

- The title line reads `12 pass` and `340 recipes`: the recipes the chosen professions and learned filter keep (the count on the rail follows both too), or `TSM setup needed` with the names of the missing sources. The scan always evaluates every recipe; while it runs the band counts what is evaluated so far and the footer shows the progress.
- Three dropdown buttons of one width (the widest of their choices) at the right of the title line, each naming what it sets and its choice:
  - "Profile: High volume", "Regular" or "Premium". Each is judged by its own two TSM sources.
  - "My professions" (the character's own), "All professions", or one profession; the button shows the choice alone, without a "Profession:" prefix.
  - "Recipes: All", "Learned" or "Not learned". A recipe counts as learned when TSM has a crafting cost for its item or this character's spellbook knows its spell (`C_SpellBook.IsSpellKnown`), so a recipe learned since TSM last saw the profession window counts at once.
- The Refresh icon right of them reads TSM's prices again. Nothing else starts a scan once a profile has a stored one.
- The list is a table, one line per recipe, with its column names in the fixed header:

| Column | Shows |
|---|---|
| Recipe | The item's icon and the recipe name. A clock after the name marks a recipe with a cooldown of an hour or more; hover it for the cooldown, when this character can craft it again and the recipes that share the cooldown. |
| (profession) | The profession, in grey. Left out while one profession is listed. |
| (learned) | A check when the recipe is learned. Else, for a recipe taught by an item (a pattern, formula, schematic, plans, recipe or manual), that item's icon: hover it for the item's own tooltip, followed by where it comes from: "Sold by <vendor> (<faction>, <standing>)" for a reputation reward KLH lists, and with Questie "Sold by <NPC> (<zone>)" (up to three, then "and N more"), "Dropped by <NPC> (<zone>)" (the one with the most spawns), "Contained in <object>" and "Quest reward: <quest>". With nothing known it reads "Source unknown.", or "Install Questie to see where it comes from." without Questie. These lines come from KLH's reputation catalog and Questie's database, which may miss WoW Forever's own vendors. With several teaching items it is the one with the lowest id. Ctrl+click it, or its row, to mark where it comes from on the map: one known place at once, several through a menu ("Sold by ...", "Dropped by ...", and "Mark all" when your waypoint addon can hold many); places come from Questie's spawns, vendors of the other side are left out, and without a known place the tooltip says so. The icon's tooltip and the row's item tooltip end with the hint. A plain click on the icon does nothing, Shift+click on the row still links the item, and Ctrl+click keeps the game's own meaning on a row without a known place. Trainer recipes show nothing here. A recipe with a cooldown carries a clock after its name; hover it for the cooldown and, for this character, "Ready in 1d 4h" or "Ready now". The time left is read from the game's spell cooldown when you hover, never during a scan and never stored, so recipes that share one cooldown in game (transmutes) show the shared time without KLH modelling it. "Not learned." shows only when TradeSkillMaster has no crafting cost for the recipe on the account; a secret or unreadable cooldown shows the cooldown length alone. The item tooltip's Cooldown line adds the same in a grey bracket, "3d 23h (ready in 1d 4h)". |
| Sale rate | TSM's regional sale rate, in whole percent. |
| Sold/day | TSM's regional sales a day: whole from 10, one decimal below, `<0.1` under 0.1. |
| Profit | The profit source's value per crafted item. |
| Gold/day | The gold source's value, in green, or less for a recipe with a cooldown (see Limits). A recipe that fails a gate shows in grey what it would earn if it passed: the innermost result of your gold source's `if` chain, valued by TSM. `-` without a profit, or when the gold source is no such chain. |

- Money is shortened to its size: `123g` from 100 gold, `9.7g` from 1 gold, `45s` under 1 gold, `12c` under 1 silver. A value TSM does not give is a grey `-`.
- The recipes are grouped in sections, each with its count. Click a section's header to fold or open it; the choice is kept per character.

| Section | Holds | At first |
|---|---|---|
| Pass | The profile's gold source has a value: every gate passes. | open |
| Fails a gate | The profit source has a value, the gold source has none: profitable, but a gate in TSM fails. The cell of the failing property is orange (the `5%` under Sale rate). A gate on another property changes nothing in the row; the tooltip names it. | folded |
| No profit | The cost is known and TSM has sales figures, but the profit source has no value. Profit reads the loss in red as a negative amount (`-1.2g`, `0c` at break-even), or a red `none` when TSM cannot value it. Rows order by the smallest loss first. | folded |
| No data | TSM has no regional sale rate for the item, or no crafting cost and no price for one of its materials, or the profile's sources are not set up. | folded |

- A section without recipes is left out. Inside a section: gold a day, then profit, then name.
- Hovering a row shows the game's tooltip of the item it makes, with the KLH Demand block. A plain click does nothing; a modified click does what the game does with an item link (Shift links it in chat, Ctrl shows it in the dressing room). The page never opens the Professions window.
- Without TradeSkillMaster the footer is empty. Otherwise it reads `TSM prices from 2026-12-20 04:42 (35 min ago), sales from 2026-12-20 00:43 (4h ago)`: the times TradeSkillMaster's AuctionDB data was downloaded (`Tsm.DataTimes`), not when KLH scanned; "Prices and sales come from TradeSkillMaster." when KLH heard no time. While the scan runs it starts with "Evaluating 400 of 1921 recipes".
- The rail shows the number of passing recipes of the chosen profile and professions once they are evaluated.

The page evaluates the whole recipe list for the chosen profile when it is shown, up to 200 recipes a frame, within the frame budget it shares with every `ns.Async` job, and pauses in combat. The result is kept per profile; the three buttons and the section headers only filter it.

Earlier versions had an eye button and an option "Hide failing recipes". Both are gone. A character or profile that had failing recipes shown finds "Fails a gate" open until it folds a section itself.

### The tooltip block

Every tooltip of an item a profession recipe makes (the game tooltip and the chat link tooltip) gets a block built like TradeSkillMaster's own lines: a gold heading, then indented white label and value pairs, money as coins (`28g 38s`, `45s 12c`) with TSM's coin colours on the unit letters. Only the status is coloured. The option "Show on item tooltips" switches it off. It uses the character's profile from the Crafting page.

| Line | Value |
|---|---|
| `KLH Demand` | The profile and, in brackets, the status: `Regular (passes)` in green, `(fails)` or `(no profit)` in red, `(no sales data)`, `(no cost)` or `(setup needed)` in grey. |
| `Gold per day` | The gold source's value, after the cooldown cap. On an item that fails a gate: what it would earn, followed by a grey `(if it passed)`. |
| `Crafting cost` | TSM's `crafting`, or the material cost of a recipe TSM does not know, then in brackets the profit in green: `10g (30g profit)`. Without a profit it reads `5g (-1g 20s profit)`, the bracket in red, and `5g (no profit)` when the loss is unknown. |
| `Profit` | Instead of `Crafting cost` when the profit gate fails: `40s (needs 1g)`, the value in red. |
| `Sale rate`, `Sold per day` | TSM's regional figures. A failing one is red and followed by what your string asks for: `8% (needs 30%)`. |
| (your expression) | A failing gate on any other property, as the last line: `dbminbuyout  50 (needs 40)`. |
| `Cooldown` | The recipe's cooldown: hours under two days (`23h`), else days and hours (`3d 23h`). Only for recipes with one. |
| `Missing price` | The material TSM has no `matprice` for. The only line of an item with the status `no cost`. |

A line whose value TSM does not give is left out. While a source is not valid the block is the heading alone, with `(setup needed)`.

The game shows an item tooltip after its tooltip handlers have run, so the block is part of the size the game fits; KLH does not show the tooltip a second time.

### Which gate fails

KLH holds no threshold, so it reads the gates from your own gold source. The saved text of the gold source is a chain `ifgte(A, B, <next>)` (with `ifgt`, `ifgte`, `iflt` or `iflte` at each level). For a failing item KLH asks TSM for `A` and `B` of each level in order, compares the two with that level's operator and names the first level that does not hold. `dbregionsalerate` is shown as "Sale rate", `dbregionsoldperday` as "Sold per day", the profile's profit source as "Profit"; any other expression is shown as written. A value TSM gives no number for counts as failing at 0. If the saved text is missing, is not such a chain, or a requirement has no value, the row reads "fails a gate".

## TSM setup

Create these six custom sources in TSM under Settings, Custom Sources. Names must match exactly. KLH never writes TSM settings.

```
hvprofit   = netprice - crafting - 0.15 * first(vendorsell, 0) * (1 - dbregionsalerate) / dbregionsalerate
regprofit  = netprice - crafting - 0.3 * first(vendorsell, 0) * (1 - dbregionsalerate) / dbregionsalerate
premprofit = same as regprofit
hvgold     = ifgte(dbregionsalerate, 0.4, ifgte(dbregionsoldperday, 20, ifgte(hvprofit, max(1c, 0.05 * crafting), max(1, hvprofit * min(10 * dbregionsalerate, 0.2 * dbregionsoldperday)))))
reggold    = ifgte(dbregionsalerate, 0.3, ifgte(dbregionsoldperday, 5, ifgte(regprofit, max(1g, 0.15 * crafting), max(1, regprofit * min(2 * dbregionsalerate, 0.2 * dbregionsoldperday)))))
premgold   = ifgte(dbregionsalerate, 0.2, ifgte(dbregionsoldperday, 0.5, ifgte(premprofit, max(20g, 0.1 * crafting), max(1, premprofit * min(dbregionsalerate, 0.2 * dbregionsoldperday)))))
```

"same as regprofit" means: paste the `regprofit` string again as the value of `premprofit` (or enter `regprofit`).

`netprice` is not built into TSM. It is your own custom source (for example `95%safeprice`, the sale price after the auction cut) and must exist before the profit sources are valid.

How the strings work in TSM 4.15.12:

- A custom string's result is rounded to whole copper. A negative, infinite or undefined result has no value.
- An `ifgte` without a false branch has no value when its condition fails, and so has any string that uses a source without a value.
- So `<profile>gold` has a value only when every gate passes, and the value is copper a day. `<profile>profit` has a value only when the profit after lost deposits is above zero.
- The deposit term is the vendor sell price times the deposit rate times the failed posts per sale, `(1 - sale rate) / sale rate`.
- The units a day are the lower of what your posts can sell (post cap times the sale rate, per auction duration) and a fifth of what sells in the region a day.

`/klh demand setup` lists the six names with "valid" or "missing or not valid" each.

### Operation strings

Use the same sources in your TSM operations, so crafting queues and auction posts follow the Crafting page.

| Setting | High volume | Regular | Premium |
|---|---|---|---|
| Crafting, maximum restock quantity | `first(ifgte(hvgold, 1, iflt(first(numexpires, 0), 15, 5, 0)), 0)` | `first(ifgte(reggold, 1, iflt(first(numexpires, 0), 6, 2, 0)), 0)` | `first(ifgte(premgold, 1, iflt(first(numexpires, 0), 3, 1, 0)), 0)` |
| Crafting, minimum profit | `max(1c, 5%crafting)` | `max(1g, 15%crafting)` | `max(20g, 10%crafting)` |
| Auctioning, minimum price | `(crafting + max(1c, 5%crafting)) / 0.95` | `(crafting + max(1g, 15%crafting)) / 0.95` | `(crafting + max(20g, 10%crafting)) / 0.95` |

Normal price, maximum price, duration and post cap stay as they are in your operations.

### Limits

- A recipe TSM has not seen in a profession window has no TSM `crafting` value. It is judged with its materials at TSM's `matprice`, or your TSM default material cost for a material TSM lists no `matprice` for (see "Recipes TSM does not know"). That reads the custom source and default material cost texts TSM saves, which is not a public TSM API and may change with a TSM update; such rows then land in "No data" and nothing errors.
- A recipe with a cooldown of an hour or more (Mooncloth, transmutes) shows at most what one character can make a day: profit per item times the items one craft makes times 24 hours divided by the cooldown. This is the one number KLH computes itself, because a TSM string cannot see a recipe's cooldown; it only lowers the gold a day and never decides pass or fail. Your TSM operations still use the uncapped source. The cap is per recipe: the shared cooldown of the transmutes is not added up across them, and more characters with the recipe are not counted.
- When an item has a priced recipe without a cooldown too, nothing is capped. With several cooldown recipes the cheapest priced one counts.
- Recipes that share one cooldown in the game (Transmute: Arcanite and the elemental transmutes; the game's cooldown category, carried as `group` in `Features/CraftDemand/Data/Recipes.lua`) each keep their own gold a day, which reads "if you spend the cooldown on this". The clock's tooltip says "Shares its cooldown with N other recipes." and names up to three, and `/klh demand summary` lists only the best passing recipe of such a group, followed by "(or N others on the same cooldown)". The pass counts on the page and the rail still count recipes.
- The thresholds, the post caps and the one-fifth share are chosen values, not validated against real sales.
- The deposit rates assume the Classic rule of 15% of the vendor sell price per 12 hours (12 hour posts for High volume, 24 hour posts for the others). The rule is not published for WoW Forever.
- Sale rate and daily sales are TSM's regional averages, not your realm's.
- TSM gives no value for a result of exactly zero, so a profit that rounds to 0 copper lands in "No profit".
- An item without a regional sale rate has no profit value. It lands in "No data" with the status `no sales data`. A sale rate under 0.05% does the same, since TSM gives no value for zero.
- TSM's `crafting` and the profit are per crafted item, the cost as TSM prices it.
- The recipe list is the game client's own table (see `Features/CraftDemand/Data/Recipes.lua` below), not a verified list of obtainable recipes. It holds unused and test records. Those have no TSM sales data and sit in the folded "No data" section.
- A recipe whose item binds on pickup or is a quest item (`bop` in `Features/CraftDemand/Data/Recipes.lua`) is left out: it is not scanned, listed, counted or given a tooltip block, since the item can never be sold. The binding of the 329 items without client data comes from ForeverDB.
- Recipe names are the English spell names of the client data.
- A finished evaluation is kept until you press Refresh on the Crafting page or reload the interface. KLH does not notice new TSM prices by itself. Item tooltips ask TSM again after five seconds.
- "My professions" reads the character's professions from the game (`GetProfessions`, `GetProfessionInfo`). When the game gives none, the page lists all professions.
- The Recipe column's head is a search box ("Search recipes", `UI/SearchHead.lua` on the shared `UI.SearchBox`). Typing filters the rows after the shared 0.15 s delay (`UI.SEARCH_DELAY`): every word typed must be part of the recipe's name, in any case and order, as plain text. The section counts, the footer and the 200-row cap follow the search; the band's pass summary and the rail count stay the profile's totals. While a search is active every section with a match is open and its header cannot be folded; the saved folds are untouched and return when the search ends. A search that finds nothing shows "No recipe matches <text>.". Escape clears a non-empty search (in the box, or on the window, which then stays open), and so does the box's clear button. The text is kept for the session only (`D.Search`, `D.SetSearch`): it survives a redraw, a sort, a profile change and a relearn pass and is dropped when the window closes or another section opens. The box never takes the keyboard by itself and has no tooltip.
- A recipe's name takes the quality colour of the item it makes (`UI.Style.QualityColor`); a common item stays white. The quality comes from `Features/CraftDemand/Data/Recipes.lua` (`q`), else from the game (`C_Item.GetItemQualityByID`), white until the game knows the item (`GET_ITEM_INFO_RECEIVED` repaints the row).
- Click a column head (Profession, Sale rate, Sold/day, Profit, Gold/day) to sort by it; click it again to reverse. The sorted head is white and shows an arrow, up for ascending and down for descending. Numbers sort highest first on the first click, Profession A to Z. Sorting stays inside each section, a recipe without a value in that column comes last in both directions, and equal values keep the default order. The default is Gold/day, highest first (then profit, then name); click Gold/day to return to it. The choice is kept per character; a saved order by name, which older versions offered, falls back to the default. Sorting compares the values TradeSkillMaster returned with each other and reads only the finished evaluation.
- Every recipe of an open section is listed; the list scrolls, and only the rows in view are drawn. The place in the list is kept while a scan redraws it or the game sends item data, and returns to the top after a change of filter, sort or search.

### Stored scans

- A finished scan is stored per character and profile (`ns.CharData("craftDemand").scans`), since TSM's prices belong to a realm and faction and the learned state to a character. Opening the page, `/klh demand`, the rail count and the tooltip use the stored scan; KLH scans only when a profile has none or you press Refresh. An unfinished scan is not stored.
- The footer dates TradeSkillMaster's own data, as a date and time with its age (`just now`, `2h ago`, `3 days ago`). Prices are the newest realm data (AuctionDB scan), sales the newest region data. TSM keeps these times private, so `Core/Tsm.lua` post-hooks `TSM_APPHELPER_LOAD_DATA`, the global AppHelper hands every dataset to, and reads `downloadTime` from the start of each, the way TSM does (realm: `AUCTIONDB_NON_COMMODITY_DATA` and `_SCAN_STAT` of the own realm, else any; region: `AUCTIONDB_REGION_STAT`, `_HISTORICAL`, `_SALE`). It works only when KLH loads before TradeSkillMaster_AppHelper, which it does by name: AppHelper hands the data over once, while it loads, through its private table, so when another addon loads AppHelper first the times cannot be recovered and the footer reads "Prices and sales come from TradeSkillMaster."; not checked in game. When the scan was made is in the band summary's tooltip. The age updates once a minute while the page shows.
- A stored scan is outdated when it is older than 24 hours, when the text of the profile's two TSM sources (nested custom sources included) changed, or when KLH's recipe data changed. The band then reads `outdated` in orange, the footer starts with "Outdated" and the reason, the footer and the Refresh icon turn orange, and the rows stay as they are. KLH never rescans by itself.
- While the stored scan is outdated the item tooltip evaluates the item live (kept 5 seconds), as it does without a scan, so it never shows stale numbers.
- Learned flags follow without a rescan: each time the page is shown, and two seconds after the game reports a learned recipe or an updated profession list while it is shown, KLH reads only TSM's crafting cost and the spellbook for every item, up to 200 a frame, and updates the rows, the counts and the stored scan where a flag changed. Tiers and prices stay as scanned. TSM itself learns a new recipe only once the profession window was open; the spellbook needs no window.
- The record holds numbers only (tier, values, flags, the failing gate), about 85 KiB a profile for the full catalog; another format version or a malformed record counts as none.

### Recipes TSM does not know

TSM has a `crafting` value only for recipes it has seen in one of your characters' profession windows. When it has none, KLH judges the item with the buy price of its materials, still through your strings:

1. It takes the recipe's direct materials from `Features/CraftDemand/Data/Recipes.lua` (each an item and a count).
2. It asks TSM for the `matprice` of each material, which is your own default material cost in TSM. TSM gives a `matprice` only for materials of recipes it has seen; for any other material KLH asks TSM for the value of your default material cost text itself (the global `TradeSkillMasterDB`, key `g@ @craftingOptions@defaultMatCostMethod`). The cost is the sum of count times `matprice`, divided by the number of items one craft makes. KLH hands this to TSM as an expression, `(3 * matprice(i:2589) + 1 * matprice(i:2592)) / 2`, and TSM does the sums; for a material without a `matprice` the default text is asked for that material (`min(vendorbuy(i:2589), ...)`), or, if TSM rejects that, put in as its value. The expression depends only on the recipe, so TSM parses each built string once a session and a second Refresh parses nothing new. KLH never prices a material through a crafting route of its own; only when your default material cost text names `crafting` does TSM price a craftable material by its recipe, as it would in its own crafting cost. When several recipes make the item, the cheapest one that can be priced counts (`min(...)` of their expressions).
3. It reads the text of the profile's gold and profit sources from TSM's saved settings (the global `TradeSkillMasterDB`, key `g@ @userData@customPriceSources`). It only reads; it never writes there.
4. In that text it replaces every custom source name by that source's text in brackets (so the profit source inside the gold source, and `netprice`), and the whole word `crafting` by the cost in copper. `15%crafting` becomes `15%<cost>`; a name that merely contains "crafting" is left alone.
5. TSM evaluates the resulting string for the item.

Such an item counts as learned only when this character's spellbook knows the recipe; otherwise it has no check in its row and the "Not learned" filter lists it. Its tooltip block has no line of its own for that.

A material that binds on pickup or is a quest item (`bound` in `Features/CraftDemand/Data/Recipes.lua`, 17 in build 1.60.1.71542, such as Demonic Rune and Blood of Heroes) is farmed, not bought: when it has no price, the cost is the sum of the other materials, and the tooltip names it under "Not counted" (binds when picked up, farm it). A recipe of farmed materials only has no cost. Any other material with neither a `matprice` nor a default material cost value puts the item in "No data" (status `no cost`) and its tooltip names the material under "Missing price". If the saved settings, a source text, the material list or the output quantity is missing, a source names itself, or TSM rejects the built string, the item lands there too.

## Commands and options

- `/klh demand` opens the Crafting page.
- `/klh demand high|regular|premium` picks the profile.
- `/klh demand summary` prints for each profile how many recipes pass, the five best by gold a day (one line for recipes sharing a cooldown) and how many fail a gate, give no profit or are not in TSM. It evaluates the profiles that are not evaluated yet and prints when they are done.
- `/klh demand setup` checks the six custom sources.
- Options (the Crafting page): "Profile", the profile a character starts with, and "Show on item tooltips". A pick made on the page is kept per character.

## Recipe data

`Features/CraftDemand/Data/Recipes.lua` (`ns.Data.Recipes`, loaded on WoW Forever only) is generated by `scripts/recipes-data.py` from the client's DB2 tables; see "Data and Generators". It lists every spell of the nine crafting professions that creates an item and has at least one reagent: 2307 recipes in build 1.60.1.71542, of which `Catalog` leaves out the 386 marked `bop`. Its `bound` table lists the materials that bind on pickup or are quest items; `Catalog.Bound(item)` reads it, and it is part of `Catalog.Mark()`, so a change marks saved scans outdated. It is the client's table, not a verified list of obtainable recipes.

## Architecture

| File | Job |
|---|---|
| `Features/CraftDemand/DemandConfig.lua` | The three profiles: a label and the names of the profit and gold source each. Nothing else. |
| `Features/CraftDemand/DemandStrings.lua` | Pure work on TSM custom string text: `WithCost(name, sources, cost)` builds a source's string with a given cost, `Gates(text)` parses the chain of checks, `Failed(name, sources, itemID, value, cost)` finds the first check that does not hold, `Tail(name, sources, cost)` is the result expression of a source and `Below(name, sources, itemID, value, cost)` how far below zero TSM values it. |
| `Features/CraftDemand/DemandCooldown.lua` | The cooldown cap: `Of(recipes, priced)` picks the cooldown that applies to an item, `PerDay(profit, quantity, seconds)` is the most one character makes a day. The only arithmetic on a TSM value in the feature. |
| `Features/CraftDemand/DemandMaterials.lua` | Pure: `Recipe`, `Cost`, `Price` and `ForItem` build the TSM expression of a data recipe's material cost (`matprice(i:<id>)`, else the default material cost text asked for that material), each material once per scan. |
| `Features/CraftDemand/DemandLogic.lua` | Pure: `Eval(itemID, profile, value, ctx)` reads five values through the injected reader and derives the tier; `Begin`, `Step` and `Ordered` evaluate a list in steps and order it; `Status(e)` and `Section(e)` (`pass`, `fail`, `loss`, `nodata`); `TipLines` (the tooltip block as lines of coloured segments), `SummaryLines`, `Missing`, `SetupText`. |
| `Features/CraftDemand/DemandFormat.lua` | The one place values become text: `Money` (the page's short form), `Coins` (the tooltip's coin form), `Percent`, `Count`, `Duration`, `NONE`. |
| `Features/CraftDemand/DemandState.lua` | Per-character profile, profession, learned filter and section folds (`Collapsed`, `SetCollapsed`) over the option defaults, and the session's search text (`Search`, `SetSearch`). |
| `Features/CraftDemand/DemandTsm.lua` | The TSM reader. `Available`, `Value`, `Valid` and `Texts` are `ns.Tsm`'s (`Core/Tsm.lua`, shared with the Writ & Crate Planner): `TSM_API.GetCustomPriceValue` and `IsCustomPriceValid` under `pcall`, numbers through `ns.Plain.Number`; TSM's saved custom source texts, read only. The file adds `Reader`, `Setup`, `ItemName`, `ItemLink` and `ItemIcon`. |
| `Features/CraftDemand/DemandCatalog.lua` | The recipe list as entries (one per recipe, each with every recipe of its item), the professions, and the character's professions from the game. |
| `Features/CraftDemand/DemandStore.lua` | The stored scan: one line of numbers per item (`Encode`, `Decode`), `Pack` and `Unpack` of a record, the source text fingerprint (`Signature`) and `Outdated`. |
| `Features/CraftDemand/DemandScan.lua` | The stepped evaluation per profile (`Start`, `Refresh`, `Info`, `Passed`, `OnChange`, `Outdated`), which stores a finished scan and reads a stored one, and the five-second tooltip cache (`Tip`). |
| `Features/CraftDemand/UI/SearchHead.lua` | The search box in the Recipe column's head: delay, Escape, clear button, `Sync` with the session's search. |
| `Features/CraftDemand/UI/RecipeList.lua` | The recipe list of the page: the `UI.ScrollList`, its header and row kinds, row fill, tooltips and clicks, in-place refills. |
| `Features/CraftDemand/UI/TeachTool.lua` | The teaching item tool of a row: tooltip lines, Ctrl+click, source menu. |
| `Features/CraftDemand/DemandTooltip.lua` | The tooltip block and the item tooltip post call. |
| `Features/CraftDemand/DemandView.lua` | The page model: filter, counts, sections with their rows and cells, the rail count and the helper state. Reads only the cached scan. |
| `Features/CraftDemand/UI/Page.lua` | The Crafting page (hub section `crafting`), built from the shared Board parts: `UI.TitleBand` with three `UI.FilterButton`s, a `UI.Panel` with sortable column heads and the search head, `UI.ZoneHeader` sections and `UI.TableRow` rows. |
| `Features/CraftDemand/CraftDemand.lua` | Registration, options, `/klh demand`. |

Per item KLH asks TSM for: the profile's gold source, its profit source, `crafting`, `dbregionsalerate * 1000` and `dbregionsoldperday * 1000` (TSM rounds results to integers, so the two sales figures are scaled for display only). An item several recipes make is asked once.

A row without a profit gets one more read: KLH takes the result of your profit source (the last expression of its chain of checks, or the whole text when it has none), wraps it as `0 - (<text>)` and asks TSM for that. TSM gives no value below zero, so a value there is the loss (`e.loss`), shown as a negative profit; when that is empty too and `(<text>) + 1` is exactly 1 copper, the result is zero and the loss is 0. Anything else (a missing price, or a result above zero that one of the checks stopped) leaves the loss unknown. KLH only wraps your own text and shows TSM's answer with a minus sign; it holds no formula. The loss is stored with the scan (record format version 2; a record of version 1 counts as none, so the page scans once more after the update). A row that fails a gate always has a positive profit, so it never has a loss.

Tiers: `PASS` (gold has a value) > `FAIL` (profit has a value) > `LOSS` (the loss or the cost is known) > `UNKNOWN` > `SETUP` (the profile's sources are not valid in TSM, or there is no TSM).

The tooltip block is added from an item tooltip post call (`TooltipDataProcessor.AddTooltipPostCall`), once per tooltip: a tooltip that already has a line "KLH Demand" is left alone. `DemandLogic.lua` returns each line as a label and a list of segments (`{ text, color }` or `{ coins, color }`); `DemandTooltip.lua` turns them into one colour-coded string per value (`Tip.Text`), never nesting colour codes.

The rail count, the Helpers row state and every other hub function read only the cached scan and never call TSM (`hub_cheap_test.lua`, which walks them with `TSM_API` poisoned, and `crafting_page_test.lua`).

## Reference

The TOC order of the feature is: `DemandConfig`, `DemandStrings`, `DemandCooldown`, `DemandFormat`, `DemandRemaining`, `DemandMaterials`, `DemandLogic`, `DemandState`, `DemandTsm`, `DemandCatalog`, `DemandStore`, `DemandScan`, `DemandTooltip`, `DemandView`, `UI/TeachTool`, `UI/SearchHead`, `UI/Page`, `CraftDemand`. So `DemandConfig.lua` is first, `DemandCooldown.lua` follows `DemandStrings.lua`, `DemandFormat.lua` comes before `DemandLogic.lua`, `DemandRemaining.lua` follows `DemandFormat.lua`, `DemandMaterials.lua` comes before `DemandLogic.lua` and `DemandStore.lua` comes before `DemandScan.lua`.

### Registration and saved data

- Key `CraftDemand`, `"forever"` in `ns.FEATURE_CLIENTS`, `alwaysOn`, its own options page titled "Crafting" (`pageTitle`, `pageOrder = 6`), `requires = { "TradeSkillMaster" }`. It never reads, copies or hooks ForeverRecipes or My Forever Recipe Book.
- `hub = { section = D.Page.HubSection, helper = { state = View.State } }`: no `today` line and no running entry.
- Profile settings: `profile` (default `regular`), `passOnly` (default true; the option "Hide failing recipes" is gone, the value only seeds the section folds, see `D.Collapsed`) and `tooltips` (default true, "Show on item tooltips"). `profile` and `passOnly` are the start values of a character that has made no choice.
- Per character in `ns.CharData("craftDemand")`: `sort` (the profile), `passOnly` (legacy), `profession` (`"mine"`, `"all"` or a skill line id), `learned`, `collapsed` (by section key), `order` (`{ key, dir }`) and `scans` (the stored scan per profile).
- `/klh demand` toggles the page (`ns.Hub.Toggle("crafting")`); `high`, `regular` and `premium` set the profile; `setup` checks the six sources; `summary` prints per profile through the cached scans, starting the missing ones and printing when they are done.

### The no-formula rule

`DemandConfig.lua` (`ns.CraftDemand.Config`) holds only `profiles.high|regular|premium = { label, profit, gold }`, the names of the user's TSM custom sources (`hvprofit`/`hvgold`, `regprofit`/`reggold`, `premprofit`/`premgold`).

`craftdemand_config_test.lua` scans every file of the feature and fails on a decimal number, a comparison of a sales, gold, profit, cost or loss value with a number, or arithmetic on one (`*`, `+`, `^`). Name such locals neutrally (`v`, `amount`). `0 - e.loss`, the sign for display and sorting, is seeded as allowed. The one listed exception is `DemandCooldown.lua`, which must hold exactly its one formula, since a cooldown is recipe data TSM cannot see.

### `DemandCooldown.lua` (`D.Cooldown`)

- `Of(recipes, priced)` -> seconds, quantity of the cooldown that applies to an item. Nil when no recipe has a cooldown of an hour or more, or when a priced recipe without a cooldown exists. Else the cheapest priced cooldown recipe, else the shortest cooldown.
- `PerDay(profit, quantity, seconds)` = `max(1, round(profit x quantity x 86400 / seconds))`.

### `DemandStrings.lua` (`D.Strings`)

Pure text work on TSM custom strings; text wrapping of the user's own string, never a KLH formula.

- `WithCost(name, sources, cost)` inlines the custom source names whose text reaches `crafting` (depth 6) and replaces the whole word `crafting` with the cost; a source that never reaches it keeps its name, so TSM reuses that source's compiled text instead of parsing a copy in every recipe's string.
- `Gates(text)` parses an `ifgt|ifgte|iflt|iflte(A, B, <next>)` chain and also returns what is left after the last gate.
- `Result(name, sources, cost)`: the innermost result of a source with at least one gate, inlined with the cost like `WithCost` when a cost is given, else as written.
- `Inlined(name, sources)`: the source text with every custom source inlined and `crafting` kept, so the signature changes when any source the profile names changes.
- `Failed(name, sources, itemID, value, cost, known)` -> `{ expression, op, value, needs }` of the first check that does not hold; a side named in `known` (`Eval` passes the profit source with the profit it already read) is taken from there instead of asked again.
- `Tail(name, sources, cost)`: the result expression of a source (the rest after its `Gates`, the whole text without any), names inlined and the cost put in when `cost` is given.
- `Below(name, sources, itemID, value, cost)`: how far below zero TSM values that result. The value of `0 - (<tail>)` when above 0, else 0 when `(<tail>) + 1` is exactly 1, else nil.

### `DemandFormat.lua` (`D.Format`)

The one place values become text, used by the page and the tooltip.

- `Money(copper)`: "123g" from 100g, "9.7g" from 1g, "45s", "12c"; never "0.0g".
- `Coins(copper, hex?)`: TSM's coin form, "28g 38s" / "45s 12c" (gold and silver from 1g, a zero lower part left out). The unit letters take `F.COINS` (ffd70a, c7c7cf, eda55f), the digits `hex` when given; no nested colour codes.
- `Percent`; `Count` (whole from 10, one decimal below, "<0.1"); `Duration(seconds)` ("23h" under 48 hours, else "3d 23h"); `Left(seconds)` ("N min" under an hour, rounded up, at least 1, else `Duration`); `NONE` ("-").
- `Ago` ("just now", "N min ago", "Nh ago", "N day(s) ago") and `Stamp` (local date and time) for the footer and the band tooltip.

### `DemandRemaining.lua` (`D.Remaining`)

Hover only, never in a scan, nothing stored.

- `Read(spell, now)` -> `"running", seconds` | `"ready"` | `"unknown"` | nil, from `C_Spell.GetSpellCooldown(spell)` (`startTime`, `duration` through `ns.Plain.Number`, under `pcall`). Nil when the API is missing, the spell is not found or a value is secret. Running only with a duration of `R.MIN` 60 seconds or more, so the global cooldown counts as none; a start after `now` is read back by the client clock's 2^32 ms wrap. `C_SpellBook.IsSpellKnown` gives ready only for a plain true.
- `Spell(recipes, seconds)`: the first recipe of an item with that cooldown.
- `Note(spell, now)`: "ready in <Left>" / "ready now" / nil.
- `Lines(name, seconds, spell, learned, now)`: the clock tooltip. "Not learned." shows only for `unknown` with the scan's learned flag false, since `IsSpellKnown` is unverified for recipe spells and TSM's flag is account-wide.
- `NAMED` 3: how many sharing recipes the clock tooltip names.

### `DemandMaterials.lua` (`D.Materials`)

- `ForItem(text, id)`: the text with every price source not followed by `(` or `:` (and never `baseitem`) given the item argument `(i:<id>)`; TSM resolves `source(i:<id>)` for built-in and custom sources alike. `convert(source)` gets the item as its second argument (`convert(source, i:<id>)`), a `convert` with its own item stays, and a text with an item link gives nil.
- `Price(id, value, fallback, prices, valid)`: `matprice(i:<id>)` when TSM has a `matprice`, else `(ForItem(fallback, id))` when the default text has a value (its value as a number when TSM rejects the rewritten text), else nil. Memoised in `prices` per scan, a missing one as `false`.
- `Recipe(recipe, value, fallback, prices, valid, bound)` -> `(c1 * P1 + c2 * P2)`, divided by the quantity when it is not 1, plus the first farmed material (`bound(id)` true and no price, left out of the sum); or nil and the first material without a price (the farmed one when nothing else is priced).
- `Cost(recipes, ..., bound)`: the one priced recipe's text, `min(...)` of several (TSM skips an argument without a value), and the first farmed material; or nil and the first missing material. `bound` is `Catalog.Bound`, passed through the scan context (`ctx.bound`); the eval keeps it as `e.farmed` (stored, field 16). `farmed` is named only when every priced recipe leaves out the same material.

### `DemandLogic.lua` (`D.Logic`)

- `TIER`: PASS > FAIL > LOSS > UNKNOWN > SETUP.
- `Eval(itemID, profile, value, ctx)` with `ctx = { texts, recipes, valid, matCost?, knows?, prices?, amount? }` -> `{ tier, gold, profit, cost, saleRate, soldPerDay, learned, missing, noSales, fail }`. Five TSM reads: gold, profit, `crafting`, `dbregionsalerate * 1000`, `dbregionsoldperday * 1000`. A LOSS row adds `loss` = `Strings.Below` of the profit source (one or two more reads, with the material cost for an unlearned recipe). A FAIL row has a profit by definition and never a loss. For a recipe priced from its materials the bare material cost text goes to TSM only when gold, profit and loss are all nil; otherwise `cost` stays nil until `ReadCost`. A built gold or profit text is checked with `valid` only when TSM gave it no value.
- `ReadCost(e, itemID, value, ctx)` -> cost: reads the material cost a scan left out (one TSM read, once per eval, marked `costRead`); the tooltip's `Crafting cost` line.
- `learned` = TSM has a `crafting` value, or `ctx.knows` (the scan passes `Catalog.Known(recipes)`: `C_SpellBook.IsSpellKnown` of any of the item's recipe spells, under `pcall`, through `ns.Plain.Flag`). A known recipe without a `crafting` value is still priced from its materials.
- `cooldown` = `Cooldown.Of`; for a passing item `gold` is the lower of TSM's value and `Cooldown.PerDay`, with `capped = true` when lowered. This never changes the tier.
- Without a `crafting` value the cost is the text `Materials.Cost(recipes, value, matCost, prices, valid)` (see `DemandMaterials.lua`), `e.cost` its TSM value rounded to copper; KLH adds no crafting route, the default text may name `crafting`. It is put into the user's saved source texts through `WithCost`, and into `Below`, `Failed` and `Result` the same way. `ctx.amount` (a number or a text) stands in for it in tests. A cooldown recipe is priced by the TSM value of its own `Materials.Recipe` text.
- `e.potential` (FAIL rows): TSM's value of `Strings.Result` of the gold source, capped by `Cooldown.PerDay` like a passing row's gold. The default order and the Gold/day sort use it after the tier.
- `L.Signed(e)`: the profit, else minus the loss, so the smallest loss comes first in "No profit" and an unknown one last. The Profit sort reads it.
- `Begin(rows, sort, reader)`, `Step(info, limit, clock, budget)` (stops once `clock()` passed `budget` since the step began, after at least one entry), `Ordered(info, keep, order)`: a stepped evaluation over entries `{ item, name, profession, recipes }`, evals kept per entry and per item in `info.byItem`. Default order: tier, gold, `L.Signed(e)`, name. With `order = { value(row, eval), desc }` rows compare by that value first, two rows' values only with each other, a row without one last in both directions, ties in the default order.
- `Sort`: `Begin` plus one full `Step`; it never reorders `rows`.
- `Status(e)`: "passes" green, "fails" and "no profit" red, "no sales data", "no cost" and "setup needed" grey.
- `Section(e)`: `pass`, `fail`, `loss` (LOSS with sales figures), `nodata` (everything else); `L.SECTIONS` is their order.
- `TipLines(profile, e, nameOf)`: lines `{ left, leftColor?, right = { { text, color? } | { coins, color? } } }`. The header `L.TIP_HEADER` "KLH Demand" in gold with "<profile> (<status>)", only the status coloured, then two-space indented white labels as in the tooltip table above. A fourth argument gives the grey Cooldown note (`D.Tooltip.Lines` passes `Remaining.Note` of `Remaining.Spell(recipes, e.cooldown)`). UNKNOWN is the header and at most "Missing price"; SETUP the header alone.
- `SummaryLines(info)`: of the passing recipes of one cooldown `group` only the best is listed, with " (or N others on the same cooldown)"; the pass counts stay per recipe.

### `DemandState.lua`

- `D.Sort`, `D.SetSort` (profile); `D.Profession`, `D.SetProfession`; `D.Learned` (`all`, `learned` or `unlearned`, `all` for anything else), `D.SetLearned`; `D.Tooltips`; `D.Forget(charField)`.
- `D.Collapsed(key)`: a section's fold from `collapsed[key]`. Unset: `pass` open, the rest folded, and `fail` open when the removed hide option was off (the character's old `passOnly == false`, else the profile's). `D.SetCollapsed(key, on)`.
- `D.ORDERS`: column key -> first direction (`profession` `asc`; `rate`, `sold`, `profit`, `gold` `desc`). `D.Order()` -> key, dir from `order`; an unknown key gives `gold`, `desc` (the default), an unknown dir the column's first. `D.SetOrder(key)`: the same column flips, another takes its first direction. `name` is no order any more; a saved one falls back to the default.
- `D.Search()`, `D.SetSearch(text)`: the recipe search, trimmed, a Lua local for the session; `SetSearch` returns whether it changed.

### `DemandTsm.lua` (`D.Tsm`)

The feature's one TSM reader. It never names `TSM_API` itself: `Available`, `Value(source, itemID)`, `Valid(source)` and `Texts()` are aliases of `ns.Tsm`'s functions (`Core/Tsm.lua`, the only file that names `TSM_API`, else `TSMAPI_FOUR`; under `pcall`, numbers through `ns.Plain.Number`); its own item reads run `C_Item` calls through `ns.Tsm.Call`. `Texts()` is the global `TradeSkillMasterDB["g@ @userData@customPriceSources"]`, read only and type-checked, never written. The file adds `Reader()`, `Setup()`, `ItemName`, `ItemLink` (the second return of `C_Item.GetItemInfo` under `pcall`), `ItemIcon` and `ItemQuality` (`C_Item.GetItemQualityByID` through `ns.Plain.Number`).

### `DemandCatalog.lua` (`D.Catalog`)

`Entries()` gives one entry per recipe of `ns.Data.Recipes`, each carrying every recipe of its item and `teach` (the first teaching item). Also `Recipes(item)`, `Professions()`, `ProfessionName(id)`, `Mine()` (the set of the character's skill lines from `GetProfessions` and the seventh return of `GetProfessionInfo` through `ns.Plain`; nil when the game gives none), `Mark()` (recipe count and id sum, for the stored scan), `Sharing(entry)` (the recipes sharing its cooldown category, from the data row's `group`) and `Reset()`.

### `DemandStore.lua` (`D.Store`)

Pure.

- `VERSION` 2 (part 15 of a line is `loss`; a version 1 record is no record), `MAX_AGE` 86400 seconds, `REASONS` by `age`, `sources`, `data`.
- `Encode(e, words)` / `Decode(text, words)`: one `;`-joined line of numbers per eval: tier, gold, profit, cost, saleRate, soldPerDay, cooldown, flags (`l` learned, `c` capped, `n` noSales), missing; then for a failing row the index of its "key,kind,label" phrase in `words`, op, value (left out when it equals the eval's own field), needs; `potential` is field 14; trailing empties are cut.
- `Pack(info)` -> `{ v, at, sig, data, words, items = chunks of 100 "<item>:<line>" lines }`.
- `Unpack(record, rows, sort)` -> a complete info (`stored = true`, counts rebuilt, an item the record lacks UNKNOWN), or nil for another version, a bad time or any line that does not decode.
- `Signature(sort, texts, matCost)`: length and hash of the profile's two source texts through `Strings.Inlined`, plus the default material cost text when there is one (nil without texts).
- `Outdated(info, now, sig, mark)` -> `"data"`, `"sources"`, `"age"` or nil, checked in that order.
- About 85 KiB a profile for the full catalog; `craftdemand_store_test.lua` bounds three profiles at 300 KiB for a mixed scan.

### `DemandScan.lua` (`D.Scan`)

- `Start(sort, onDone, fresh)` evaluates the whole catalog for a profile, at most `Scan.STEP` 200 entries per `Scan.Later` call (a `C_Timer.After(0)`; the page fixture holds it), stopping early once what `ns.Async.Left("KLH_CraftDemandScan")` gives it of the shared frame budget is spent (at least a fair share, so a heavy job cannot slow it to one entry a frame), after at least one entry; each slice charges its time with `ns.Async.Spend` under the same name, and the scan releases its share when it ends. In combat the next slice waits for its end (`ns.UI.Defer`, key `KLH_CraftDemandScan_<profile>`), as a job does. It is not an `ns.Async` job: one step and one redraw a frame, and the page fixture steps it through `Scan.Later`. Each recipe priced from its materials gives TSM new texts with its cost in them, and TSM parses every new text once, so such a recipe costs far more than one with a TSM crafting cost. It skips the stored record with `fresh` (Refresh), so it never rescans a profile that has one otherwise.
- A finished, not failed, not setup scan is stored in `scans[sort]` with `time()`, the signature and `Catalog.Mark()`. `Info(sort)` reads the stored record once per profile until `Refresh(sort)`; a scan is kept per profile until `Refresh` or a reload.
- `Passed(sort)` (nil unless complete), `OnChange(owner, fn)`, `Outdated(sort, now)`.
- `Tip(item, sort, now)`: the per item and profile eval, kept `TIP_SECONDS` 5. It uses the finished scan only while that is not outdated, else its own live eval. A row of tier LOSS or better without a `cost` gets it there through `L.ReadCost`, once.
- `Relearn(sort, alive)` re-reads only `crafting` and `Catalog.Known` for every item of a complete scan, at most `Scan.STEP` items per `Scan.Later` call on the same shared budget, waiting out combat under `KLH_CraftDemandRelearn`, stopping when `alive()` is false or the scan was replaced. A changed flag bumps `info.flags`, repacks the stored record with its old time and notifies; tiers never change. The page starts it on every show and 2 seconds after `NEW_RECIPE_LEARNED` or `TRADE_SKILL_LIST_UPDATE` while shown; an event during a pass queues one more.

### `DemandTooltip.lua` (`D.Tooltip`)

- `Lines(item, now)`: nil for an item no recipe makes.
- `Text(segments)`: one string per value, each coloured segment in its own `|cff..|r`, coins through `Format.Coins`.
- `AddBlock(tip, item)`: a blank line and one `AddDoubleLine` per line (left in its colour, right white), once per tooltip (a left line "KLH Demand" already there stops it). It never calls `tip:Show()`, since the game shows the tooltip after its post calls (`TooltipDataHandler.lua`).
- `Watch()` registers one `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, ...)` that acts only while the feature runs, `D.Tooltips()` is on and the tooltip is `GameTooltip` or `ItemRefTooltip`, under `pcall`.

### `DemandView.lua` (`D.View`)

Reads only the cached scan, never TSM.

- `Filter()` -> choice, skill line set or nil, label ("My professions" falls back to "All professions" while `Mine()` is nil).
- `Choices()`: `{ key, text, short?, button?, disabled? }` and a divider: "My professions", "All professions" and each profession, each with `button` = its own text.
- `View.PROFILES`; `View.LEARNED` ("All recipes" short "All", "Learned", "Not learned"; learned = `e.learned`). The learned filter applies to rows, `matched`, `passed`, `Passed()` and so the rail count.
- `Cells(e)` -> `{ rate, sold, profit, gold }`, each `{ text, color? }`: a missing value grey `NONE`, the failing property's cell `warn`, gold green only for PASS, a failing row's `e.potential` in grey, a row with `e.loss` shows `F.Money(L.Signed(e))` in red ("-1.2g", "0c"), a `loss` row without one red "none".
- `Row(entry, e)` -> `{ item, name, cooldown, profession, learned, teach, cells }`; a row carries `quality` from the catalog entry. The page calls it only for rows in view.
- `Model()` -> `{ state = "notsm"|"idle"|"setup"|"scanning"|"ready", sections = { { key, title, count, collapsed, rows } }, single, matched, passed, listed, done, total, missing, label, choice, learned, sort, profile, order = { key, dir }, search, found }`. Section titles "Pass", "Fails a gate", "No profit", "No data", in `L.SECTIONS` order, empty ones left out, rows only while open, every one of them. A row is a light ref `{ kind = "row", entry, e }` (catalog entry and its eval), also the list item. `single` = one profession listed; `listed` = rows of the open sections; `found` = rows of every section after the search.
- `L.Ordered` runs once per change: its per-section lists are kept while `info`, `info.done`, `info.flags`, the profession set, the learned choice, the order key and direction and the search words stay the same (one memo in `DemandView.lua`).
- Rows are sorted inside each section by the chosen column's raw eval value: name, profession name, `saleRate`, `soldPerDay`, `profit`, or `gold` of a passing row. Gold/day descending reproduces the default order, so it is the default and shows its arrow from the start. A saved `profession` order while one profession is listed is shown and sorted as the default.
- Search: `View.Words(text)` lowercases and splits; `View.Named(name, words)` is true when every word is a plain substring of the name. The search filters rows, section counts and `listed`, never `matched`, `passed`, `Passed()` or `Count()`. While searching every section is open and carries `locked = true` (the page hands it to `ZoneHeader:SetLocked`), and the saved folds are not read or written.
- `Passed()`; `Count()` (the passing recipes of the chosen profile, professions and learned filter, green; nil before the scan is complete); `State()` ("N recipes pass" or "Open Crafting to evaluate recipes").

### `UI/Page.lua` (`D.Page`)

- `HubSection = { id = "crafting", group = "track", order = 15, title = "Crafting", icon = "hubCrafting", build, show, count = View.Count, refresh }`. `show` starts the scan of the chosen profile. `Page.OnScan(sort)` (registered through `Scan.OnChange` in `enable`) updates the band every step, redraws the rows when the scan completes, every 400 entries, and every 100 while no row shows (the first step at once), and calls `ns.Hub.Refresh()` on completion. A click calls `ns.Hub.Refresh()` before `Page.Update()`, so the page draws once.
- `page.band` (`UI.TitleBand`, title "Crafting"): summary "<n> pass" + "<m> recipes" (empty while a scan has evaluated nothing yet), "TSM setup needed" + the missing source names, or "No TradeSkillMaster prices" (then every action, the search box and the column heads are hidden). Actions, right to left: `band.refresh` (a 16 px `UI.IconButton`, "Refresh", `Scan.Refresh`, shown with a scan; `Draw` calls `band:Layout()`), `band.learned` ("Recipes"), `band.profession` ("Profession") and `band.profile` ("Profile"): three `UI.FilterButton`s with `arrow = true` (also `band.dropdowns`), set through `SetState`. The profile's tooltip adds "Judged by your TSM sources <profit> and <gold>."
- `page.panel` (`gridName` `recipes`, slot `{ 0, 12, 0, 6 }`, footer, no title, no count; its body holds one `UI.ScrollList`, `panel.list`). `panel:SetColumns` runs on every draw, with the search head in the Recipe column's place (`{ key = "name", frame = page.search, left = 0, width }`, at most `SearchHead.WIDTH` 200 and ending `GUTTER` before the Profession column) and the sortable heads "Profession" (over its column, left out while `m.single`), "Sale rate", "Sold/day", "Profit", "Gold/day" at `UI.TableRights(COLUMNS)`, moved in by the list's scroll bar so they sit over the rows' columns. Each `onClick` is `D.SetOrder(key)` then `Page.Update`; `sort` comes from `m.order`.
- `UI/RecipeList.lua` (`D.RecipeList`: `COLUMNS`, `Create(panel)`, `Fill(panel, m, keep)`, `ForEachRow`, `ItemInfo`) owns the list, the rows and their tooltips and clicks; `Page` calls `panel:Stack({ panel.list })` and `list:SetListHeight(panel:BodyHeight())`. The list's items are one header per section (kind `first` for the top one, else `header`, a `UI.ZoneHeader`; a click calls `D.SetCollapsed` and `Page.Update`) followed by one `row` item per recipe ref (a `UI.TableRow` built once per frame in `setup`, filled in `init` through `View.Row`, so only rows in view are built). Extents put `ROW_GAP` between rows and `GROUP_GAP` before a header. Row items are the model's own refs (`{ kind = "row", entry, e }`, memoised with the order) and header items are reused per position, so an unchanged redraw allocates only the item array. A redraw with the same view (profile, profession, learned, order, search) keeps the scroll offset; when every section hands over the same rows table as the last draw (the memo hit; a folded section shares one empty table), `list:Refill` updates the items in place and re-inits the frames in view, so a row under the mouse keeps its frame and hover. Otherwise (a scan step adds rows, a fold, a memo miss such as a relearn, which would leave copies in the old tables) `SetItems` lays the list out again, and a row that was hovered before re-runs `OnEnter` on the row or teaching tool now under the mouse. Columns: `name` flex, `profession` 90 small grey (hidden through `ShowColumn` while `m.single`), `learned` a 20 px tool slot, `rate` 64, `sold` 64, `profit` 84, `gold` 90 green; the last four right-aligned.
- A row: the item icon (`itemUnknown` without one); the name, in `{ UI.Style.QualityColor(quality) }` for a quality other than 1 (the quality from the data, else `D.Tsm.ItemQuality`; a row still unrated repaints on `GET_ITEM_INFO_RECEIVED` for its item); the inline `upcoming` clock for a cooldown recipe, hoverable through `iconTip`: `D.Remaining.Lines`, gold "<recipe> cooldown", white "Cooldown: <Duration>", then white "Ready in <Left>", green "Ready now" or grey "Not learned.", then for a shared category grey "Shares its cooldown with N other recipes." and a grey line naming up to 3 ("A, B, C and 2 more"); the page's minute tick calls `row:Retip()` on every row in view. The done check when learned. A row passes `tooltip = {}`; its `OnEnter` hook shows `UI.ShowItemTooltip(row, item, name only while cut)`, again after a redraw under the mouse. A click does nothing unless `IsModifiedClick()`, then `HandleModifiedItemClick(D.Tsm.ItemLink(item))`.
- `row.teachTool` (`UI/TeachTool.lua`, `D.TeachTool`: `Create`, `Set`, `Tip`, `Lines`, `Hint`, `Click`, `CloseMenu`): a 16 px `UI.IconButton` idle at `UI.IDLE_ALPHA`, put into the `learned` slot once through `row:SetTool` and shown only while `View.Row` sets `teach`. Its icon is the teaching item's through `SetIconFile` (`itemUnknown` while `C_Item.GetItemIconByID` gives none); the page listens to `GET_ITEM_INFO_RECEIVED` while shown and repaints only the tools of that item. Its `OnEnter` hook shows `UI.ShowItemTooltip(tool, item, ns.ItemSources.Lines(item))`, again after a redraw under the mouse. Its tooltip, and the item tooltip of its row, ends with a grey "Ctrl+click: mark on the map.", "Ctrl+click: choose a source to mark." (plus "Runs after combat." in combat) or "No map location known." from `ns.ItemSources.Points`; nothing while Questie is not ready. Only a Ctrl+click acts (`IsControlKeyDown` through `ns.Plain.Flag`), on the tool or anywhere on its row, where it is tried before `HandleModifiedItemClick` and passed on when no point is located. It marks the one point through `ns.Waypoints.Show` (title "<NPC> (<teaching item>)", defer key `KLH_CraftSource`) or opens a `UI.DropdownMenu` of the points' texts plus a divider and "Mark all" (`Wp.AddAll`, defer key `KLH_CraftSources_<item id>`, one per teaching item so a second item's Mark all never cuts the first one short, only while `Wp.Can("marks")`). Hiding the page closes that menu.
- `UI/SearchHead.lua` (`D.SearchHead.Create(parent, onChange)`): a 200x22 `UI.SearchBox` "Search recipes", 40 letters. A typed change applies after `UI.SEARCH_DELAY` (an emptied box at once); Escape clears a non-empty box; the clear button clears; `host:Sync()` follows `D.Search()` unless a change is waiting; `host:Clear()`. No tooltip, never focused by the page. The page's `OnHide` clears the search once the hub is closed or shows another section, checked again after `C_Timer.After(0)` like the Rep Finder's view; `HubSection.onEscape` clears a non-empty search and returns true, so the first Escape keeps the hub open.
- Footer (small grey): "Evaluating <done> of <total> recipes" + SEP while scanning, then the TSM data line (`Dated` over `D.Tsm.DataTimes()`, else "Prices and sales come from TradeSkillMaster."). While `m.outdated` it is warn and starts with "Outdated" + SEP + the reason; the band summary's rest is then a warn "outdated" instead of the recipe count, `band:SetSummaryTip` gives gold "Scan", the plain summary, "Scanned <ago>", `Format.Stamp`, a warn reason and a grey Refresh hint, and `band.refresh` idles in warn at alpha 1 (`SetIdle`) with the reason as its first grey line. Between redraws `Page.OnScan` sets only the footer's progress. The page's `OnUpdate` checks once a minute while shown and calls `Page.Update` only when the data line or the outdated state changed.
- `SetEmpty`: "Evaluating <done> of <total> recipes.", "No recipe matches these filters." (only while nothing matches), "No recipe matches <search>." (the filters match but the search finds none), "Create the TSM custom sources first: <names>.". While TradeSkillMaster is loaded but its API does not answer: "TradeSkillMaster gives no prices." Without the addon this file is not loaded; `Features/Modules.lua` draws the info screen itself: heading "Crafting needs TradeSkillMaster.", text "This page ranks every profession recipe by the gold it should earn a day. It reads TradeSkillMaster's regional sales data. After you install TradeSkillMaster, create the six custom sources that /klh demand setup lists." The section has `listMissing = true`, so the hub lists Crafting while TradeSkillMaster is missing although the feature never runs (no `/klh demand`, no scan, no tooltip block, no `D.Scan.OnChange`; the rail shows no count).

## Implementation Notes

- `craftdemand_config_test.lua` fails when a file of the feature holds a decimal number, a removed config field, a comparison of a sales, gold, profit or cost value with a number, or arithmetic on one. `DemandCooldown.lua` is the one listed exception and must hold exactly its one formula.
- Tests run against a stub `TSM_API` (`craftdemand_kit.lua`: `K.Tsm` a stub `TSM_API`, `K.Build`, `K.Tip` a stub tooltip): `craftdemand_logic_test.lua`, `craftdemand_loss_test.lua` (`Strings.Tail`/`Below`, `e.loss`, order, tooltip line, storage; the page side in `crafting_teach_test.lua`), `craftdemand_feature_test.lua` (catalog, scan, tooltip, command, options), `craftdemand_store_test.lua`, `craftdemand_materials_test.lua`, `recipes_data_test.lua`.
- `crafting_page_test.lua` on `crafting_page_fixture.lua` (the page inside the real hub; `Build({ atlases, skinned, realWidths, state })` with the states typical (every section open), passing (the default folds), mine, single (one profession), unlearned, one, none (nothing matches), folded, full, huge (2300 recipes, every section open), long, scanning (the scan held after one step; `fx.StepScan()`), setup and notsm; `enable = false` builds without running `enable`; `fx.SetState`, `fx.tsm`). Rows are read through `crafting_list.lua` (`List.Frames` the frames in view, `List.Each` and `List.Find` scroll through every item). `hub_listmissing_test.lua` covers the listing rule.
- `crafting_store_page_test.lua` and `crafting_cooldown_test.lua` (the clock tooltip and the Demand block bracket against a stubbed spell cooldown); `crafting_teach_test.lua` (fixture opts `charData`, `keepScans`; `fx.clock`, `fx.SetG`, state `outdated`); `crafting_search_test.lua` (the recipe search and the name's quality colour; fixture state `coloured`).
- `crafting_page_guards.lua` (run from `hub_pages_guards.lua`) runs the design walk, the tooltip shape guard and the layout guards over the page. Tooltip shapes take `tableRow` and `iconButton` (the teaching item tool) as the item tooltip entries, and `done:tableRow.doneIcon` is in the meaning list. Layout: `G.Judge`, `PanelProblems`, `ListProblems` (rows in view on their slots, `ROW_GAP`/`GROUP_GAP` apart, at the list's content width, no more frames than fit; seeded with a row 3 px down), the band with its actions (four, three without a scan), the column labels on their columns' right edges, the search head (`LEFT` on the header at `INSET`, 22 high, at most 200 wide, clear of the next column; seeded 4 px off and 320 wide; `clearButton` and the `SearchBoxTemplate` art are listed with reasons, and the box is in the guard's `QUIET` set since it has no tooltip), the empty state centred on the body, cut text shown in full on hover at real widths, each state on a fresh build and after a transition, with seeded violations.
- `hub_grid_sections_test.lua` judges the page on the grid (no exemption).
- The three band buttons open a `UI.DropdownMenu` and are marked `bandDropdown`; the band guard (`G.Band`) allows at most three of those beside one other labelled button.
- The teaching item tool is one `UI.IconButton` per row (`row.teachTool`, `SetIconFile`), given to the row through `SetTools`; the page listens to `GET_ITEM_INFO_RECEIVED` while shown and repaints only the tools of that item. Its source lines come from `ns.ItemSources.Lines` (`Core/ItemSources.lua`, test `itemsources_test.lua`), computed on hover only.

## Not verified in game

Nothing of this feature has been run in the game. The custom source strings were checked against the TSM 4.15.12 source (function names, argument counts, money and number tokens), not by pasting them into TSM. The item tooltip post call, the profession API on WoW Forever and the speed of the evaluation with real TSM data are untested.
