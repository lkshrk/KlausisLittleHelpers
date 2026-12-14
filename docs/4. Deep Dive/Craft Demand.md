# Craft Demand

## Overview

TradeSkillMaster Craft Demand (key `CraftDemand`, WoW Forever only) ranks every profession recipe by the gold it should earn a day. It shows the result on the Crafting page of the KLH window and as a block on item tooltips.

KLH holds no formula and no threshold. Every gate, the deposit loss, the units a day and the gold a day live in six TradeSkillMaster (TSM) custom sources that you create once in TSM. KLH only asks TSM for the value of those sources per item, so the page, the tooltips and your TSM crafting and auctioning operations judge a recipe by the same strings.

The feature needs TradeSkillMaster and no other addon. The recipes come from KLH's own data file. While a custom source is missing, the page and the tooltip block read "TSM setup needed".

## What the player sees

### The Crafting page

Open it from the KLH window (Tools, Crafting) or with `/klh demand`.

- The title line reads `12 pass` and `of 340 recipes` for the chosen professions and learned filter (the count on the rail follows both too), `Evaluating 400 of 2301 recipes` while it works, or `TSM setup needed` with the names of the missing sources.
- Three dropdown buttons at the right of the title line, each naming what it sets and its choice:
  - "Profile: High volume", "Regular" or "Premium". Each is judged by its own two TSM sources.
  - "My professions" (the character's own), "All professions", or one profession; the button shows the choice alone, without a "Profession:" prefix.
  - "Recipes: All", "Learned" or "Not learned". A recipe counts as learned when TSM has a crafting cost for its item.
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
- The footer reads "Prices and sales come from TradeSkillMaster.", or "Showing 200 of 717. Pick a profession to narrow." when the open sections hold more than 200 recipes.
- The rail shows the number of passing recipes of the chosen profile and professions once they are evaluated.

The page evaluates the whole recipe list for the chosen profile, 40 recipes a frame, when it is shown. The result is kept per profile; the three buttons and the section headers only filter it.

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

- A recipe none of your characters knows has no TSM `crafting` value. It is judged with its materials at TSM's `matprice` instead (see "Recipes TSM does not know"). That reads the custom source text TSM saves, which is not a public TSM API and may change with a TSM update; such rows then land in "No data" and nothing errors.
- A recipe with a cooldown of an hour or more (Mooncloth, transmutes) shows at most what one character can make a day: profit per item times the items one craft makes times 24 hours divided by the cooldown. This is the one number KLH computes itself, because a TSM string cannot see a recipe's cooldown; it only lowers the gold a day and never decides pass or fail. Your TSM operations still use the uncapped source. The cap is per recipe: the shared cooldown of the transmutes is not added up across them, and more characters with the recipe are not counted.
- When an item has a priced recipe without a cooldown too, nothing is capped. With several cooldown recipes the cheapest priced one counts.
- Recipes that share one cooldown in the game (Transmute: Arcanite and the elemental transmutes; the game's cooldown category, carried as `group` in `Data/Recipes.lua`) each keep their own gold a day, which reads "if you spend the cooldown on this". The clock's tooltip says "Shares its cooldown with N other recipes." and names up to three, and `/klh demand summary` lists only the best passing recipe of such a group, followed by "(or N others on the same cooldown)". The pass counts on the page and the rail still count recipes.
- The thresholds, the post caps and the one-fifth share are chosen values, not validated against real sales.
- The deposit rates assume the Classic rule of 15% of the vendor sell price per 12 hours (12 hour posts for High volume, 24 hour posts for the others). The rule is not published for WoW Forever.
- Sale rate and daily sales are TSM's regional averages, not your realm's.
- TSM gives no value for a result of exactly zero, so a profit that rounds to 0 copper lands in "No profit".
- An item without a regional sale rate has no profit value. It lands in "No data" with the status `no sales data`. A sale rate under 0.05% does the same, since TSM gives no value for zero.
- TSM's `crafting` and the profit are per crafted item, the cost as TSM prices it.
- The recipe list is the game client's own table (see `Data/Recipes.lua` below), not a verified list of obtainable recipes. It holds unused and test records. Those have no TSM sales data and sit in the folded "No data" section.
- Recipe names are the English spell names of the client data.
- A finished evaluation is kept until you press Refresh on the Crafting page or reload the interface. KLH does not notice new TSM prices by itself. Item tooltips ask TSM again after five seconds.
- "My professions" reads the character's professions from the game (`GetProfessions`, `GetProfessionInfo`). When the game gives none, the page lists all professions.
- The Recipe column's head is a search box ("Search recipes", `UI/SearchHead.lua` on the shared `UI.SearchBox`). Typing filters the rows after the shared 0.15 s delay (`UI.SEARCH_DELAY`): every word typed must be part of the recipe's name, in any case and order, as plain text. The section counts, the footer and the 200-row cap follow the search; the band's pass summary and the rail count stay the profile's totals. While a search is active every section with a match is open and its header cannot be folded; the saved folds are untouched and return when the search ends. A search that finds nothing shows "No recipe matches <text>.". Escape clears a non-empty search (in the box, or on the window, which then stays open), and so does the box's clear button. The text is kept for the session only (`D.Search`, `D.SetSearch`): it survives a redraw, a sort, a profile change and a relearn pass and is dropped when the window closes or another section opens. The box never takes the keyboard by itself and has no tooltip.
- A recipe's name takes the quality colour of the item it makes (`UI.Style.QualityColor`); a common item stays white. The quality comes from `Data/Recipes.lua` (`q`), else from the game (`C_Item.GetItemQualityByID`), white until the game knows the item (`GET_ITEM_INFO_RECEIVED` repaints the row).
- Click a column head (Profession, Sale rate, Sold/day, Profit, Gold/day) to sort by it; click it again to reverse. The sorted head is white and shows an arrow, up for ascending and down for descending. Numbers sort highest first on the first click, Profession A to Z. Sorting stays inside each section, a recipe without a value in that column comes last in both directions, and equal values keep the default order. The default is Gold/day, highest first (then profit, then name); click Gold/day to return to it. The choice is kept per character; a saved order by name, which older versions offered, falls back to the default. Sorting compares the values TradeSkillMaster returned with each other and reads only the finished evaluation.
- At most 200 rows are drawn after sorting, the sections in order; the footer says when the open sections hold more.

### Stored scans

- A finished scan is stored per character and profile (`ns.CharData("craftDemand").scans`), since TSM's prices belong to a realm and faction and the learned state to a character. Opening the page, `/klh demand`, the rail count and the tooltip use the stored scan; KLH scans only when a profile has none or you press Refresh. An unfinished scan is not stored.
- The footer starts with when the scan was made (`Scanned just now`, `5 min ago`, `2h ago`, `3 days ago`); hovering the band summary gives the date and time. The age updates once a minute while the page shows.
- A stored scan is outdated when it is older than 24 hours, when the text of the profile's two TSM sources (nested custom sources included) changed, or when KLH's recipe data changed. The band then reads `outdated` in orange, the footer and the Refresh icon turn orange and name the reason, and the rows stay as they are. KLH never rescans by itself.
- While the stored scan is outdated the item tooltip evaluates the item live (kept 5 seconds), as it does without a scan, so it never shows stale numbers.
- Learned flags follow without a rescan: each time the page is shown, and two seconds after the game reports a learned recipe or an updated profession list while it is shown, KLH reads only TSM's crafting cost for every item, 40 a frame, and updates the rows, the counts and the stored scan where a flag changed. Tiers and prices stay as scanned. TSM itself learns a new recipe only once the profession window was open.
- The record holds numbers only (tier, values, flags, the failing gate), about 85 KiB a profile for the full catalog; another format version or a malformed record counts as none.

### Recipes TSM does not know

TSM has a `crafting` value only for recipes one of your characters knows. When it has none, KLH judges the item with the buy price of its materials, still through your strings:

1. It takes the recipe's direct materials from `Data/Recipes.lua` (each an item and a count).
2. It asks TSM for the `matprice` of each material, which is your own default material cost in TSM. The cost is the sum of count times `matprice`, divided by the number of items one craft makes. A material is never priced through a crafting route. When several recipes make the item, the cheapest one that can be priced counts.
3. It reads the text of the profile's gold and profit sources from TSM's saved settings (the global `TradeSkillMasterDB`, key `g@ @userData@customPriceSources`). It only reads; it never writes there.
4. In that text it replaces every custom source name by that source's text in brackets (so the profit source inside the gold source, and `netprice`), and the whole word `crafting` by the cost in copper. `15%crafting` becomes `15%<cost>`; a name that merely contains "crafting" is left alone.
5. TSM evaluates the resulting string for the item.

Such an item shows "Learned: No" in its tooltip block.

If a material has no `matprice`, the item lands in "No data" (status `no cost`) and its tooltip names the material under "Missing price". If the saved settings, a source text, the material list or the output quantity is missing, a source names itself, or TSM rejects the built string, the item lands there too.

## Commands and options

- `/klh demand` opens the Crafting page.
- `/klh demand high|regular|premium` picks the profile.
- `/klh demand summary` prints for each profile how many recipes pass, the five best by gold a day (one line for recipes sharing a cooldown) and how many fail a gate, give no profit or are not in TSM. It evaluates the profiles that are not evaluated yet and prints when they are done.
- `/klh demand setup` checks the six custom sources.
- Options (the Crafting page): "Profile", the profile a character starts with, and "Show on item tooltips". A pick made on the page is kept per character.

## Recipe data

`Data/Recipes.lua` (`ns.Data.Recipes`, loaded on WoW Forever only) is generated by `scripts/recipes-data.py` from the client's DB2 tables; see "Data and Generators". It lists every spell of the nine crafting professions that creates an item and has at least one reagent: 2301 recipes in build 1.60.1.71346. It is the client's table, not a verified list of obtainable recipes.

## Architecture

| File | Job |
|---|---|
| `Features/CraftDemand/DemandConfig.lua` | The three profiles: a label and the names of the profit and gold source each. Nothing else. |
| `Features/CraftDemand/DemandStrings.lua` | Pure work on TSM custom string text: `WithCost(name, sources, cost)` builds a source's string with a given cost, `Gates(text)` parses the chain of checks, `Failed(name, sources, itemID, value, cost)` finds the first check that does not hold, `Tail(name, sources, cost)` is the result expression of a source and `Below(name, sources, itemID, value, cost)` how far below zero TSM values it. |
| `Features/CraftDemand/DemandCooldown.lua` | The cooldown cap: `Of(recipes, priced)` picks the cooldown that applies to an item, `PerDay(profit, quantity, seconds)` is the most one character makes a day. The only arithmetic on a TSM value in the feature. |
| `Features/CraftDemand/DemandLogic.lua` | Pure: `Eval(itemID, profile, value, ctx)` reads five values through the injected reader and derives the tier; `MaterialCost` and `Cheapest` price a data recipe at `matprice`; `Begin`, `Step` and `Ordered` evaluate a list in steps and order it; `Status(e)` and `Section(e)` (`pass`, `fail`, `loss`, `nodata`); `TipLines` (the tooltip block as lines of coloured segments), `SummaryLines`, `Missing`, `SetupText`. |
| `Features/CraftDemand/DemandFormat.lua` | The one place values become text: `Money` (the page's short form), `Coins` (the tooltip's coin form), `Percent`, `Count`, `Duration`, `NONE`. |
| `Features/CraftDemand/DemandState.lua` | Per-character profile, profession, learned filter and section folds (`Collapsed`, `SetCollapsed`) over the option defaults, and the session's search text (`Search`, `SetSearch`). |
| `Features/CraftDemand/DemandTsm.lua` | The TSM reader. `Available`, `Value`, `Valid` and `Texts` are `ns.Tsm`'s (`Core/Tsm.lua`, shared with the Writ & Crate Planner): `TSM_API.GetCustomPriceValue` and `IsCustomPriceValid` under `pcall`, numbers through `ns.Plain.Number`; TSM's saved custom source texts, read only. The file adds `Reader`, `Setup`, `ItemName`, `ItemLink` and `ItemIcon`. |
| `Features/CraftDemand/DemandCatalog.lua` | The recipe list as entries (one per recipe, each with every recipe of its item), the professions, and the character's professions from the game. |
| `Features/CraftDemand/DemandStore.lua` | The stored scan: one line of numbers per item (`Encode`, `Decode`), `Pack` and `Unpack` of a record, the source text fingerprint (`Signature`) and `Outdated`. |
| `Features/CraftDemand/DemandScan.lua` | The stepped evaluation per profile (`Start`, `Refresh`, `Info`, `Passed`, `OnChange`, `Outdated`), which stores a finished scan and reads a stored one, and the five-second tooltip cache (`Tip`). |
| `Features/CraftDemand/UI/SearchHead.lua` | The search box in the Recipe column's head: delay, Escape, clear button, `Sync` with the session's search. |
| `Features/CraftDemand/UI/TeachTool.lua` | The teaching item tool of a row: tooltip lines, Ctrl+click, source menu. |
| `Features/CraftDemand/DemandTooltip.lua` | The tooltip block and the item tooltip post call. |
| `Features/CraftDemand/DemandView.lua` | The page model: filter, counts, sections with their rows and cells, the rail count and the helper state. Reads only the cached scan. |
| `Features/CraftDemand/UI/Page.lua` | The Crafting page (hub section `crafting`), built from the shared Board parts: `UI.TitleBand` with three `UI.FilterButton`s, a `UI.Panel` with sortable column heads and the search head, `UI.ZoneHeader` sections and `UI.TableRow` rows. |
| `Features/CraftDemand/CraftDemand.lua` | Registration, options, `/klh demand`. |

Per item KLH asks TSM for: the profile's gold source, its profit source, `crafting`, `dbregionsalerate * 1000` and `dbregionsoldperday * 1000` (TSM rounds results to integers, so the two sales figures are scaled for display only). An item several recipes make is asked once.

A row without a profit gets one more read: KLH takes the result of your profit source (the last expression of its chain of checks, or the whole text when it has none), wraps it as `0 - (<text>)` and asks TSM for that. TSM gives no value below zero, so a value there is the loss (`e.loss`), shown as a negative profit; when that is empty too and `(<text>) + 1` is exactly 1 copper, the result is zero and the loss is 0. Anything else (a missing price, or a result above zero that one of the checks stopped) leaves the loss unknown. KLH only wraps your own text and shows TSM's answer with a minus sign; it holds no formula. The loss is stored with the scan (record format version 2; a record of version 1 counts as none, so the page scans once more after the update). A row that fails a gate always has a positive profit, so it never has a loss.

Tiers: `PASS` (gold has a value) > `FAIL` (profit has a value) > `LOSS` (the cost is known) > `UNKNOWN` > `SETUP` (the profile's sources are not valid in TSM, or there is no TSM).

The tooltip block is added from an item tooltip post call (`TooltipDataProcessor.AddTooltipPostCall`), once per tooltip: a tooltip that already has a line "KLH Demand" is left alone. `DemandLogic.lua` returns each line as a label and a list of segments (`{ text, color }` or `{ coins, color }`); `DemandTooltip.lua` turns them into one colour-coded string per value (`Tip.Text`), never nesting colour codes.

The rail count, the Helpers row state and every other hub function read only the cached scan and never call TSM (`hub_cheap_test.lua`, `crafting_page_test.lua`).

## Implementation Notes

- `craftdemand_config_test.lua` fails when a file of the feature holds a decimal number, a removed config field, a comparison of a sales, gold, profit or cost value with a number, or arithmetic on one. `DemandCooldown.lua` is the one listed exception and must hold exactly its one formula.
- Tests run against a stub `TSM_API` (`craftdemand_kit.lua`, `K.Tsm`): `craftdemand_logic_test.lua`, `craftdemand_feature_test.lua` (catalog, scan, tooltip, command, options), `crafting_page_test.lua` on `crafting_page_fixture.lua` (the page inside the real hub), `recipes_data_test.lua`.
- `crafting_page_guards.lua` runs the design walk, the tooltip shape guard and the layout guards over the page; `hub_grid_sections_test.lua` judges it on the grid.
- The three band buttons open a `UI.DropdownMenu` and are marked `bandDropdown`; the band guard (`G.Band`) allows at most three of those beside one other labelled button.
- The teaching item tool is one `UI.IconButton` per row (`row.teachTool`, `SetIconFile`), given to the row through `SetTools`; the page listens to `GET_ITEM_INFO_RECEIVED` while shown and repaints only the tools of that item. Its source lines come from `ns.ItemSources.Lines` (`Core/ItemSources.lua`, test `itemsources_test.lua`), computed on hover only.

## Not verified in game

Nothing of this feature has been run in the game. The custom source strings were checked against the TSM 4.15.12 source (function names, argument counts, money and number tokens), not by pasting them into TSM. The item tooltip post call, the profession API on WoW Forever and the speed of the evaluation with real TSM data are untested.
