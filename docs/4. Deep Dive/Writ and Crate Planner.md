# Deep Dive: Writ & Crate Planner

## Overview

The Writ & Crate Planner (feature key `WritCratePlanner`, Forever only, needs Auctionator) plans the cheapest set of Craftsman's Writs, Waylaid Crates and Forged Delivery Receipts that reaches a trade camp reputation or Merchant's Favor target. Prices come from the player's Auctionator scan. Since the hotfix of 2026-12-08 every writ is a one-time quest worth 175 (Journeyman), 225 (Expert, level 20) or 300 (Artisan, level 35) reputation, so the planner offers each writ once per character and shows no reset time; the one-time quests "You're Hired!" and "Special Deliveries" are not planned. It is the Writs page of the hub window (`KLHHubWindow`, section `writs`) and has these files in `Features/WritCrate/`, plus its data:

- `WritCrateSearch.lua`: pure search, `ns.WritSearch` (`S`).
- `WritCrateQuests.lua`: the two one-time camp quests, `ns.WritQuests` (`Q`).
- `WritCrateState.lua`: candidate building, observation logic, the `Learner` that turns game events into observations, bag and price snapshot, `ns.WritState` (`W`).
- `WritCrateDepth.lua`: AH price depth, `ns.WritDepth` (`D`): pure cost math plus the `C_AuctionHouse` query queue.
- `WritCrateUse.lua`: the receipt and crate-fill secure buttons and their macros, `ns.WritUse` (`U`).
- `WritCrateHistory.lua`: pure price history math for the price check, `ns.WritHistory` (`H`).
- `WritCratePlanner.lua`: the feature registration, its options, `/klh writs` and `enable`, on `ns.WritPlanner` (`P`).
- The planner proper, all on `ns.WritPlanner` (`P`), one job per file: `WritPlanCore.lua` (pure helpers: amounts, money, standings, owned mats, shopping terms, repricing), `WritPlanOptions.lua` (`P.Calculate`, the rep and Favor options, option selection), `WritPlanPrice.lua` (price check and market index), `WritPlanRows.lua` (groups, receipt steps, the page's entries), `WritPlanText.lua` (summary, option labels, tooltip lines, market text), `WritPlanRun.lua` (the controller and the view seam), `WritPlanDepth.lua` (the live listing run), `WritPlanList.lua` (the Auctionator shopping list) and `WritPlanEvents.lua` (observers, AH, bank and settings events).
- `UI/`, the page, on `ns.WritPage` (`WP`): `Layout.lua`, `OptionRow.lua`, `LineRow.lua`, `Controls.lua`, `PlanPane.lua`, `Page.lua` and `AHButton.lua`.
- Data: `ns.Data.Writs` (150 rows), `ns.Data.WaylaidCrates` (30 rows), `SealedCrates`, `UnlabeledCrate`, `DeliveryReceipt`, `CampFaction`.

## Responsibilities

- Find the cheapest cover of a rep or Favor target (bounded and unbounded knapsack).
- Combine writs with Forged Delivery Receipts (50 rep for 15 Favor and one empty crate).
- Offer options that visit fewer zones for a little more gold (travel tiebreak), and one that needs the fewest items to buy.
- Read prices, bag and bank contents, quest state and standing from the game.
- Say whether the plan is cheap, OK, high or not worth buying compared with the usual price from Auctionator's history.
- Create an Auctionator shopping list for what is still missing.
- Make macros that put receipts on empty crates and fill labeled crates, one press per item.
- Learn real writ rep and crate Favor values from the player's turn-ins.

## Architecture

```mermaid
graph TB
    PL["WritCratePlanner: feature, options, /klh writs"]
    RUN["WritPlanRun: controller, view seam"]
    PG["WritPage: UI/Page and components"]
    HUB["Hub: section writs"]
    AB["UI/AHButton: AH button, market"]
    ST["WritCrateState: Snapshot, BuildCandidates, Observe"]
    SE["WritCrateSearch: Cover, RepPlan, FavorPlan, Tiebreak"]
    DT["Data.Writs and Data.WaylaidCrates"]
    AU["Auctionator API v1"]
    CD["db.char.WritCratePlanner"]

    DE["WritCrateDepth: Cost, EffectivePrices, PlanCost, NewQueue"]
    AH["C_AuctionHouse"]
    US["WritCrateUse: secure buttons, macros"]

    PL --> RUN
    PL --> HUB
    HUB --> PG
    PG -->|"P.SetView, P.Pick, P.Search"| RUN
    RUN -->|"view.Draw(r, ds)"| PG
    AB --> HUB
    RUN --> ST
    RUN --> SE
    RUN --> DE
    DE --> AH
    PL --> US
    ST --> DT
    ST --> AU
    ST --> CD
    RUN --> AU
```

The controller never touches a frame: it draws through the view the page registers with `P.SetView(view)` (`Ready`, `IsShown`, `TargetText`, `SetTargetText`, `Draw(r, ds)`), where `ds` is the display state `P.DrawState(r)` builds (summary, mode, status line, Create and Search states and tips, option rows, group and line rows, whether an option is picked). Tests drive the planner with their own view.

## Key Files

- **`Features/WritCrate/WritCrateSearch.lua`**: the algorithms.
- **`Features/WritCrate/WritCrateState.lua`**: data shaping and observation rules.
- **`Features/WritCrate/WritCrateDepth.lua`**: AH listing costs and the listing query queue.
- **`Features/WritCrate/WritCrateUse.lua`**: receipt and crate-fill buttons, `/klh writs macros`.
- **`Features/WritCrate/WritCrateHistory.lua`**: history reading, medians, verdict tiers, `TIER_ICON` (tier to `UI.Textures` name: `writCheap`, `writHigh`, `writDontBuy`) and `TIER_COLOR`.
- **`Media/*.png`**: the chevron icons of the price check (SVG sources in `scripts/media/`), named in `Core/UI/Textures.lua`.
- **`Features/WritCrate/WritCratePlanner.lua`**: registration, options, `/klh writs`, `enable`; its `hub` entry is the page's section.
- **`Features/WritCrate/WritPlan*.lua`**: the planner on `ns.WritPlanner`; see Public Interface for who owns what.
- **`Features/WritCrate/UI/*.lua`**: the Writs page and its AH button on `ns.WritPage`.
- **`Features/RepFinder/UI/WritLink.lua`**: the "Plan writs" action on the Merchant's Favor faction pages (below).
- **`Data/Writs.lua`**, **`Data/WaylaidCrates.lua`**: row data (see [Data and Generators](<Data and Generators.md>)).

## Public Interface

### `ns.WritSearch`

| Function | Purpose |
|---|---|
| `S.Cover(items, target, step)` | Min-cost cover. Items are `{ cost, gain, unbounded? }`. Returns `{ picks, cost, gain, short }`. |
| `S.CoverTable(items, target, step)` | The cost table `dp[k]` (cheapest cost for at least `k * step` gain), made non-decreasing from the top. |
| `S.FavorPlan(crates, target)` | Plan of crate lines for a Favor target. Owned crates are bounded items (cost = fill cost), buyable crates unbounded (buy + fill). |
| `S.RepPlan(writs, target, receipts)` | Plan for a rep target. |
| `Q.RepPlan(S, writs, target, receipts, pending, crates)`, `Q.FavorPlan(S, crates, target, pending, writs)` | The same plans with the open camp quests counted (see Camp quests). |
| `S.Tiebreak(plan, writs, threshold)` | Swap writs to reduce zones within `cheapest * (1 + threshold)`; sets `plan.cheapestCost` (the plan's cost before swaps) as that base. |

Steps used: rep 25, Favor 5. A receipt gives 50 rep (`RECEIPT_REP`) and costs 15 Favor (`RECEIPT_FAVOR`).

### `ns.WritState`

| Function | Purpose |
|---|---|
| `W.Snapshot(settings)` | Reads game state into `input`: `prices`, `owned` (bags plus, with `countBank`, the saved bank scan), `bags` (bag counts alone), `bankAt` (when the bank was scanned), `done`, `onQuest`, `faction`, `level`, and `observed`. A price older than the newest price age was not listed in the last scan, so it is dropped and writs and crates needing it are left out. |
| `W.BuildCandidates(input)` | Returns `{ writs, crates, unpriced, lowLevel, needLevel, done }` (`needLevel`: the lowest level that opens a writ still to do, `done`: how many of the side's writs are completed). |
| `W.Standing()` | Camp faction standing and the Favor currency (ID 3402). |
| `W.BagCounts()`, `W.SealedCounts(sealed)`, `W.ScanBank()`, `W.ContainerIDs(env)` | Item counting (`SealedCounts` counts only the sealed crate IDs). |
| `W.Api()` | The Auctionator API table or nil. `W.CALLER` is the caller name, `W.FAVOR_CURRENCY` the currency ID 3402. |
| `W.Learner.New({ data, observed })` | Event-driven learner with `OnQuestComplete(questID, standing)`, `OnTurnedIn(questID, now)`, `OnFaction(standing)`, `Tick(now, standing)`, `OnCurrency(id, change, now)` and `OnBags(counts, now)`. Each returns the observations to record (`OnTurnedIn` also returns the time its 5 s window ends). `standing` may be a function. |
| `W.Observe(store, event)`, `W.Record(event)`, `W.Observed()` | Store observations. |
| `W.SettleWrit`, `W.CrateFavor`, `W.DepartedCrate`, `W.SealedRow`, `W.SealedKey` | Observation rules (pure). |

### `ns.WritDepth`

| Function | Purpose |
|---|---|
| `D.Cost(listings, n)` | Buys `n` up from the cheapest of `{ {unitPrice, quantity}, ... }`. Returns the total (nil when fewer than `n` are listed) and the listed quantity. |
| `D.Needs(plan, owned, bundleOf, onQuest)` | `{ [itemID] = count }` still to buy, from `P.ShoppingTerms`. |
| `D.EffectivePrices(needs, listings, scanPrices)` | Scan prices with each fetched item replaced by its depth total / count. Marks `{ live, short }` per needed item. |
| `D.PlanCost(plan, owned, listings, scanPrices, bundleOf, onQuest)` | Real cost of a plan under those prices: the items still to buy at their effective prices plus the owned mats it uses (`P.OwnedMats`) at the same prices. |
| `D.ShortAtScan(needs, available)`, `D.ScanAvailable(needs)` | Items needing more than Auctionator's last scan listed (`Auctionator.Database:GetPriceHistory(tostring(itemID))[1].available`, internal, pcall-guarded). |
| `D.AuctionatorScanning()`, `D.ScanOutdated()`, `D.StartScan()` | Auctionator's full scan: running, due under its autoscan interval, start it (internal, pcall-guarded). |
| `D.NewQueue(api)`, `D.LiveApi()` | One-at-a-time listing queries; `q:Run(ids, onProgress, onDone)`, `q:Cancel()`, `q:OnEvent(event, arg)`. `LiveApi` wraps `C_AuctionHouse` and `C_Timer`, or returns nil. |

### `ns.WritHistory`

| Function | Purpose |
|---|---|
| `H.ReadHistory(itemIDs)` | `{ [itemID] = { [day] = low } }` from `Auctionator.Database:GetPriceHistory(tostring(itemID))` under `pcall` (internal). Empty when it is missing. |
| `H.Today(now)` | The current Auctionator day number (`Auctionator.Constants.SCAN_DAY_0`, else 2020-01-01). |
| `H.Median(list)` | Median of numbers, nil for an empty list. |
| `H.TypicalPrices(history, today, windowDays, fallback)` | Each item's median daily low in the window (the scan price when it has none), and the number of days with any low. |
| `H.DaysCovered(history, itemIDs, today, windowDays)` | Number of distinct days in the window (today left out) on which any of `itemIDs` has a low. |
| `H.DayPrices(history, today, windowDays, fallback)` | One price set per day that has a low, each item at its low that day or its last earlier low. |
| `H.Verdict(todayUnit, usualUnit, s)` | `{ tier, pct }` or nil; the difference is rounded to a whole percent once, the tier judges that value and `pct` is it divided by 100, so the shown percent and the tier always agree. `TIER_LABEL`, `TIER_COLOR` and `TIER_ICON` belong to the tiers `cheap`, `ok`, `high`, `dontbuy`. |

### `ns.WritPlanner`

Pure helpers, by file:

- `WritPlanCore.lua`: `P.GainTo(standing, target)`, `P.ParseAmount`, `P.CleanAmount`, `P.FormatNumber`, `P.FormatMoney`, `P.ShortMoney`, `P.ItemLabel`, `P.WritName`, `P.CrateName`, `P.StandingName`, `P.ShoppingTerms(plan, owned, bundleOf, onQuest)`, `P.OwnedMats`, `P.BankText`, `P.BankAge(scannedAt, now)`, `P.CostSplit(plan)`, `P.RepriceLines(plan, prices, input, bundleOf)`, `P.EmptyCrates(input)`, `P.NeutralInput`, `P.Frontier(options)`, `P.SwitchMode(state, mode)`, `P.RestoreState(state, saved)`.
- `WritPlanOptions.lua`: `P.Calculate(prices, base, mode, targetText, pick)` (the result `r`), `P.FewestBuys`, `P.CheapestAt(r, prices, settings)`, `P.SelectOption`, `P.SetOptions`, `P.MarksOf`, `P.BundlesOf`, `P.Unit`.
- `WritPlanPrice.lua`: `P.PriceCheck(r, settings, history)`, `P.RejudgeAtScan`, `P.MarketIndex(input, settings, history, today)`, `P.TopMean`.
- `WritPlanRows.lua`: `P.Groups(plan, mode)`, `P.ReceiptHowTo(g, r)`, `P.ReceiptSteps(g, r)`, `P.GroupTitle`, `P.GroupExtra`, `P.Plural`, `P.Entries(r, view)`.
- `WritPlanText.lua`: `P.Planned(r)`, `P.Summary(r)`, `P.OptionLabel(r, i)`, `P.OptionRows(r)`, `P.PlanLines(r, o, title)`, `P.PricePct(pc, level)`, `P.YoungNote(pc)`, `P.MarketPart(m)`, `P.MarketLines(mi)`.
- `WritPlanList.lua`: `P.Usable()` (the Auctionator API check, with the reason when it fails), `P.MissingNames(terms)`, `P.CreateList(retried)`, `P.OpenShoppingList(name)`, `P.CancelNames()`.
- `WritPlanDepth.lua`: `P.StartDepth(r)`, `P.StopDepth()`, `P.NeedIDs`.

Controller, `WritPlanRun.lua`: the one place that holds the session (`P.state`: mode, pick, which groups are closed; `P.depth`: AH open flag, the queue and the running lookup; the last and the last completed result). `P.SetView(v)` registers the view and returns the old one, `P.InitView()` restores the saved mode and amount, `P.DrawState(r)` builds the display state and `P.Show(r)` draws it. The actions the page calls are `P.Open`, `P.Search`, `P.SearchClick` (Cancel while a search runs), `P.Cancel`, `P.Pick(i or { group })`, `P.SetMode`, `P.Reset`, `P.StandingItems()` and `P.StopAll`; `P.Tick` follows Auctionator's scan flag. `P.OnAHOpened` and `P.OnAHClosed` are the AH side. `WritPlanEvents.lua`: `P.RegisterObservers()`, `P.WatchEvents(usable)` and `P.SettingsChanged()`. `UI/AHButton.lua` adds `P.ShowAHButton`, `P.SyncAHButton`, `P.HideAHButton`, `P.RefreshMarket`, `P.MarketResult()`, `P.PaintMarket`, `P.ForgetMarket` and `P.WatchScan`.

### `ns.WritPage`

`WP.CreatePage(host, width, height)` builds the page once, `WP.Show(page, target)` runs on every open, `WP.Count()` is the rail count and `WP.HubSection` is the section record (`id = "writs"`, `group = "tools"`, `order = 10`, title "Writs"). The components are `WP.UI.Layout` (`COLUMN_W` 378, `COLUMN_GAP` 16, `LINE_PAD` 2; `OPTION_H` and `INDENT` read `UI.Layout.HEADER_H` and `LABEL_X`), `WP.UI.Columns(entries)` (the widest right and extra text, so rows share their columns), `WP.UI.OptionRow`, `WP.UI.LineRow`, `WP.UI.Controls` (the header) and `WP.UI.PlanPane`.

### `ns.WritUse`

| Function | Purpose |
|---|---|
| `U.ReceiptPlan(items, skip)` | From bag items: receipts, empty crates (labeled or unlabeled), uses and the first target crate. `skip` holds crate itemIDs that refused a receipt. |
| `U.FillPlan(items, skip)` | Labeled crates that one stack can fill with one of their bundles: uses, the first crate and its stack. |
| `U.MacroBody(kind)` | The macro text for `receipt` or `fill`. |
| `U.ScanBags()` | Bag items as `{ bag, slot, itemID, count }`. |
| `U.Init()`, `U.MakeMacros()` | Build the buttons (deferred out of combat); create or update both macros and open the macro window. |

## Implementation Notes

### Search (WritCrateSearch)

`solve(items, target, step)` is a knapsack over gain quantised to `step`. Each item has a gain rounded to steps. Unbounded items loop upward, bounded items downward. The state `K = ceil(target / step)` is the first state that meets the target, and gains beyond it are clamped to `K`. A `layers` table records the choice so `Cover` can rebuild the picks.

`RepPlan` loops over the number of receipts `r` from 0 to `ceil(target / 50)`. For each `r` it adds the writ cost for the rest of the target, the cost of buying empty crates (`max(0, r - ownedEmpty)` at `crateCost`), and the Favor cost of the remaining Favor after the Favor balance (when `useBalance`). Feasible plans beat infeasible ones, then lower cost wins. If no plan reaches the target the one with the most gain is used and `short` is reported. Empty crates that the Favor plan would itself use are removed from the pool (`withoutEmpties`), crates with the lowest Favor per fill cost first. `writCap` limits the rep that writs may give, used when the player is past Friendly and writs give nothing more.

`Tiebreak` keeps the plan's non-writ lines, then repeatedly swaps one writ for an unused writ when the new total stays within the limit, the gain still meets the target, and the zone count drops. It picks the swap with the smallest cost increase. It sets `plan.cheapestCost` first; the threshold is measured from it.

### Candidates (WritCrateState)

- Camp quests (hotfix of 2026-12-08, ids and rewards from Blizzard's notes, WarcraftDB and the installed ForeverDB data): "You're Hired!" (100360 Alliance, 100361 Horde; needs "Shipping Label" 98247/98248; 3 stocked crates; 3,000 rep, 25 Favor) and then "Special Deliveries" (100362/100363; 3 fulfilled writs; 4,000 rep, 30 Favor). `Q.Read(faction)` (called by `W.Snapshot` into `input.quests`) lists the open ones in chain order; "You're Hired!" is offered only once "Shipping Label" is done or the quest is in the log, and a quest in the log lowers its `need` by the objective's progress (writs fulfilled before taking "Special Deliveries" count in game but cannot be read, so the planner assumes none). `Q.RepPlan` and `Q.FavorPlan` try each prefix of the chain: the target is lowered by the quests' rep or Favor, the base plan is searched for the rest, and the cheapest missing crates (owned first) or writs are added until the quest's count is met; the plan keeps the caller's `target`, its `gain` includes the credit and `plan.quests` lists the quests taken. A feasible plan beats a short one, then the lower cost wins, so a small target is planned without the quests. The sealed writ rewards are not counted. The price check runs the same search at the history prices, so both sides include the quests.
- Writs: each writ is a one-time quest (hotfix of 2026-12-08), so a completed one (`input.done`, from `C_QuestLog.IsQuestFlaggedCompleted`) is never offered again. Also skipped when the faction does not match (`friendly` holds `A`, `H` or `AH`), the character is below level 10 (`lowLevel`), or below the tier's level: Expert 20, Artisan 35 (`TIER_LEVEL`; the lowest such level still open is `needLevel`). An unknown level gates nothing. Cost = writ price (0 if the writ or its quest is already held) + price x missing item count. If either price is missing the writ goes to `unpriced`. Rep = the observed rep for its tier (rounded down to a multiple of 25) when it was learned against the row's current table value (`writRep[tier].base == row.rep`, so readings from before a rep change are ignored), else the table value: 175, 225 or 300.
- Crates: the cheapest priced bundle fills the crate. A crate is a candidate when owned or buyable. Favor = observed value for `<tier>:<kind>`, else the bundle value, else the row value. `confirmed` is true when observed or when the row is confirmed.

### Observations

See workflow 6 in the [Workflow Overview](<../3. Workflow Overview.md>). The planner's event frame (`RegisterObservers`) only forwards `QUEST_COMPLETE`, `QUEST_TURNED_IN`, `UPDATE_FACTION`, `CURRENCY_DISPLAY_UPDATE` and `BAG_UPDATE_DELAYED` to a `W.Learner` and records what it returns with `W.Record`. `W.Observed()` also clears an obsolete `crateFavor` key. `W.CrateFavor(row, gain, known)` accepts a gain equal to the known value, twice the known value for confirmed crates (returns the single value), or a multiple of 5 between 5 and 80 for unconfirmed crates.

### The Writs page and events

- The page is the hub section `writs` (`Features/WritCrate/UI/Page.lua`): 800x470 in the hub's page host, no window of its own, no title bar and no position of its own; the hub's gear is the settings entry point and the page's own gear opens the planner's options (`ns.OpenFeatureOptions`). The feature's `hub` entry is `{ section = ns.WritPage.HubSection }`: the Helpers page lists it with Open going to the section, and it adds no Today line and no running entry. `/klh writs` and the launcher share one `Open()` that reads `P.Usable()` at call time: it calls `ns.Hub.Toggle("writs")`, else prints the reason. The hub builds the page once and calls `WP.Show` on every open.
- `WP.Show`: without a usable Auctionator API the page body is hidden and `UI.EmptyState` shows the reason as its heading. Otherwise the first show after a real open calls `P.Open` (the last result, or the idle view) and a repeated show while the page stays open redraws the last result, so a running lookup keeps running. The page's `OnHide` clears the amount box focus and calls `P.StopAll`, which stops the lookups, a waiting search and a shopping list still waiting for item names; a search interrupted that way is dropped, so reopening shows the last completed result, or the idle view when there is none. The scan watcher keeps running until the auction house closes. A 0.5 s `OnUpdate` on the page calls `P.Tick`: it redraws when Auctionator's scan starts or ends (and runs a waiting search once the scan is done) and when a completed result goes stale.
- Layout: a header across the page at `UI.Layout.PAD`, a rule `ROW_GAP` below it, a left column and a right plan pane, each `WP.UI.Layout.COLUMN_W` (378 px) wide, 16 px apart, with `BOTTOM` under them. The header (`UI/Controls.lua`): a status line, then the Rep and Favor stretch buttons (the current mode pressed, no EUI tabs), the amount box, Search and the settings gear. The status line reads the standing name with "current / max" and "Favor N" (`StatusLine` in `WritPlanRun.lua`); it is a button (`statusHit`, with a hover wash). The page resolves the link once per draw (`SyncLink`): when the standing's faction is known (`ns.WritState.Standing().factionID`) and `ns.Hub.HasSection("reputation")`, `SetLink(true, ns.Reputation.FactionName(id))` makes a left click call `ns.Hub.Open("reputation", { faction = id })`, and the tooltip is the gold "Open in Reputation", the faction name in grey (the grey line "The trade camp faction." when no name is known) and, when the line is cut, its full text in grey. Without a link a cut line shows the plain tooltip.
- The amount box is a skinned host button holding an edit box. It keeps digits only (`P.CleanAmount`: every non-digit stripped, at most 9 digits), Enter runs Search, and in rep mode a dropdown arrow inside it (`UI.SetArrowTexture`) opens `UI.DropdownMenu` below the box listing Friendly to Exalted with the rep still needed right-aligned (`P.StandingItems`, step sizes 3000, 6000, 12000, 21000); picking one only writes that number into the box.
- Left column (a `UI.ScrollArea`): one `OptionRow` per option, always listed, in a column of its own width (`WP.UI.Columns`), the picked one selected (accent at `UI.SELECTED_ALPHA`) and the others washed on hover. Once an option is picked, its groups follow the option rows as `UI.ZoneHeader` headers (open unless `state.view.closed` names them; a click folds one through `P.Pick({ group })`; the count, cost and rep show on the header like its rows) with the buy lines (`LineRow`, indented under a header) below each. An option row's hover tooltip is its cost breakdown (`entry.tooltipLines`, from `P.PlanLines`): the option name as title, then Cost, Gain, Zones (rep mode), Items to buy, the Favor rows and Price check rows as label/value rows, then one line per group (`P.Groups`: "Name (count)" with cost and gain); a cut label without breakdown shows in full. A tooltip taller than 95% of the screen is scaled down. The scroll goes back to the top when another option is picked.
- Right pane (`UI/PlanPane.lua`, a `UI.ScrollArea`): the summary text (`P.Summary`), then the picked option's plan lines (the same `P.PlanLines` without its title line, or the grey "Pick an option to see its plan." when a plan exists and none is picked; nothing while a lookup runs), and at the bottom the Reset and Create Auctionator list stretch buttons. Create is inactive with a grey reason line until an option is picked, while listings are still being added and when the result is stale.
- Outdated prices: a search at the AH first asks Auctionator's scan frame whether a new scan is due under its own autoscan interval (`D.ScanOutdated`: `IncrementalScanFrameRef:IsAutoscanReady()`) and, if so, starts it (`D.StartScan`: `InitiateScan()`, what Auctionator's Scan button does); both internal, under pcall. The summary reads "Refreshing outdated Auctionator prices first..." and the search runs when the scan ends. Away from the AH nothing can be refreshed.
- While a search runs (adding up listings or waiting for Auctionator's scan) the Search button reads Cancel and stays clickable (`P.Cancel`): it stops the lookups at once and shows the options at Auctionator's cheapest prices, or goes idle when it was still waiting.
- Calculating only happens on Search (or Enter), and only while the AH is open (`P.Search` does nothing without it). Opening the page shows the last result, or an idle summary ("Press Search to plan +X rep.") when there is none; opening, switching Rep/Favor and Reset never calculate, and switching mode or Reset also stops a running lookup and goes idle; away from the AH, with a completed result to browse, both are ignored. Settings changes, "Add up listings from" included, apply on the next Search. Each search saves its goal (`db.char.WritCratePlanner.plan.goal`: current rep total or Favor plus the target). On open the box is set to the goal minus the current value, cleared when reached, and the last result is dropped when the rep or Favor changed since it was made (`r.stamp`; the daily reset does not matter, writs do not come back). A completed result shows its calculation time and warns that prices may have changed once the AH state changed, and that progress changed once the stamp no longer matches.
- The AH button (`UI/AHButton.lua`): a "Writ Planner" stretch button (210 px, label on the left, `ns.Hub.Open("writs")` on click) attached to the top right of `AuctionHouseFrame` (else `AuctionFrame`) on `AUCTION_HOUSE_SHOW`, with one retry on the next frame and a deferral in combat. It shows while the AH is open and the Writs page is not shown (`P.SyncAHButton`, run on the AH events and by the page's `OnShow` and `OnHide`), so opening the page hides it and leaving the page brings it back. Closing the AH hides only the button: `P.OnAHClosed` cancels a running search, shows the last completed result again and redraws the page, but never hides the hub. The button also carries the market index (below).
- The rail count (`WP.Count`) is the market change of the cached `P.MarketResult()`: the rep market's, else the Favor market's, as "+27%", only when it has a verdict; it is empty until the market was computed at the AH, and `P.ForgetMarket` and `P.RefreshMarket` refresh the hub.
- Plan writs: the two Merchant's Favor faction pages of the Reputation page show a "Plan writs" nav action (`Features/RepFinder/UI/WritLink.lua`, action slot 3; shown only on `group = "writs"` faction pages, never the currency page, while the planner runs and `ns.Hub.HasSection("writs")`) that calls `ns.Hub.Open("writs")`.
- Options: rep mode builds the cheapest plan once (`S.RepPlan`), then a `S.Tiebreak` copy for each level in `LEVELS` (`{ 0, 0.05, 0.1, 0.2, 0.4 }`). `P.Frontier` keeps the cheapest, then only plans with fewer zones than every cheaper one. A "Fewest buys (N items)" option is added when it needs fewer Auctionator list items than every other option: `P.FewestBuys` runs `S.RepPlan` with a 1000g penalty per writ (so the solver minimises the writ count first, then cost) and takes the penalty back off the lines. Favor mode has one option. Every option's cost comes from `P.RepriceLines`, which prices each line and draws owned items from one pool across all lines (like `P.ShoppingTerms`), so owned writs, writ items and crate bundle materials are not charged and not counted twice; it runs for every option and again after the listing lookup. The list shows one row per option (`P.OptionRows`): "Cheapest", then "-N zones, +Xg YYs" against the cheapest (`P.OptionLabel`, `P.ShortMoney`), with cost and zones (Favor in Favor mode) on the right. Nothing is selected after a search: there is no plan pane content and Create Auctionator list stays inactive ("Pick an option first: click one of the results.") until a row is clicked (`state.pick`, the option's level; Search and Reset clear it). Picking an option keeps the option rows at the top of the list, the picked one selected, and shows that option's groups and lines (`P.Entries`) below them. Search and picking reset the folded groups.
- While a depth run fetches listings the summary reads "Adding up AH listings..." with "N of M items", the rows show the scan-priced options without picking, Search reads Cancel, and Create Auctionator list is inactive ("Still adding up AH listings."). While Auctionator runs a full scan (`D.AuctionatorScanning`: `Auctionator.State.IncrementalScanFrameRef.doingFullScan`, internal, read under pcall) nothing is calculated: a Search shows "Waiting for Auctionator..." and stops any running depth run, and the depth queue counts the scan as busy. Without a waiting search, Search is inactive during the scan with an explaining tooltip.
- Mode, the target text and the goal are saved per character in `db.char.WritCratePlanner.plan` (`mode`, `target`, `goal`) on each Search and on Reset, and restored when the page is built (`P.InitView`, `P.RestoreState`).
- Summary: `P.Summary` shows the waiting and loading states, the idle prompt, the reason for an empty plan ("Writs need level 10.", "Every writ is done. A writ can be fulfilled only once." or, while a higher tier is still level-gated, "Every writ for your level is done. More writs need level N.", "Nothing priced to plan with. Scan the AH with Auctionator first." or "Nothing to plan with: no writs or crates are available."), or, for the picked option, the Favor it uses and the orange shortfall (cost, gain and zones are on the option's row). The prompt for no target reads "Type a target amount, or pick a standing." in rep mode and "Type a target amount." in Favor mode, which has no standing arrow. `P.Entries` groups a plan's writs under zone headers in plan order, each row the name with owned and listing notes and cost and gain. In rep mode the crates and receipts come last as the "Receipts (N)" group; in Favor mode the crates are the only group and have no header.
- Item tooltips: hovering a writ row shows the writ's item tooltip, a crate row (and the receipt steps' fill and buy rows) the crate's, with the planner's hint (bundle, turn-in NPC) below it.
- Bank scan: on `BANKFRAME_OPENED` and while it stays open, `W.ScanBank` saves counts and a timestamp to `db.char.WritCratePlanner.bank`. If no slots are readable the old scan stays.
- Owned items: mats (a writ's requested items and crate fill items) always count at their AH price, owned or not, so every option is compared at full value; only owned writ scrolls, owned crates and owned empty crates are free. An owned mat without a price is free rather than unplannable. `P.RepriceLines` draws owned items from one pool across lines, bags first, then the bank: each line keeps `fromBank` (shown as an orange "(N from bank)"), and the plan keeps `ownValue` (owned mats used, at their price) and `fromBank` (itemID -> count). Owned labeled crates and the owned empty crates receipts go on draw from the same pool: owned crate lines first, then the empties (`count - bought` of a receipt line) over the crate types `P.EmptyCrates` counts (labeled crates in data order, then the unlabeled crate), bags of every type before the bank; their banked part lands in `fromBank`, `bankNames` and the line's `fromBank` (the "Nx empty crates you have" row shows it). Their cost stays 0. The pinned summary (reading `bundleOf` and `onQuest` of the round the shown option came from, `r.view`) then says "Get from your bank first: 9 Dream Dust, 4 Small Brilliant Shard" (plus " (bank seen N days ago)" when the scan is a day old) and "Cost X: buy Y, your mats Z"; the option tooltip adds "To buy", "Your mats" and the bank line. The Auctionator list still holds only what to buy.
- Settings: "Count bank items", "Spend my Favor on receipts" and "Add up listings from" (2 to 100, default 10) in one row, then the "Create macros" button in its own row. Defaults: `countBank = false` (bank items you have not taken out made plans short at the AH), `useFavorForReceipts = false`, `liveMinQty = 10`. Changes apply on the next Search. The price check has its own settings, see Price check.
- Receipt and crate macros (`Features/WritCrate/WritCrateUse.lua`, `ns.WritUse`): two hidden secure buttons are made at login (out of combat), `KLHApplyReceiptButton` and `KLHFillCrateButton` (`SecureActionButtonTemplate`, `useOnKeyDown = false`). Each item use needs a real click or key, so an account-wide (General) macro `/click`s them: "KLH Receipt" (`#showtooltip item:262902`) and "KLH Fill Crate", both made or updated by the settings button Create macros or `/klh writs macros` (`U.MakeMacros`: `CreateMacro`/`EditMacro`, not in combat), which removes older character copies (`DeleteMacro`), closes our settings window and Blizzard's settings panel (`ns.CloseOptions`) so nothing covers it, and opens Blizzard's macro window on the General tab with KLH Fill Crate selected (`ShowMacroFrame`, `MacroFrame:ChangeTab(1)`, `SelectMacro`). KLH Fill Crate has no `#showtooltip` and uses the labeled crate's own icon (`C_Item.GetItemIconByID(248682)`) to drag them from. The buttons use Blizzard's item action with item targeting (`type = "item"` plus `target-bag`/`target-slot`, which `SecureActionButtonTemplate` applies with `C_Container.UseContainerItem` when the item's spell can target an item). They are re-armed out of combat before each press, on bag changes and when combat ends: the receipt button uses `item:262902` on the first empty Waylaid Crate (labeled or unlabeled, `U.ReceiptPlan`); the fill button uses the first labeled crate (`item = "<bag> <slot>"`) on a single stack that covers one of its bundles (`U.FillPlan`; unlabeled crates need their label read first and are skipped). A press that works prints nothing. After one, further presses are ignored (the button is disarmed in `PreClick`) until `BAG_UPDATE_DELAYED` shows the result, `UNIT_SPELLCAST_FAILED`/`INTERRUPTED` ends it, or 3 s pass, and while the player casts or channels; so spamming cannot aim twice at the same crate before the bags update. If the game refuses a target, the targeting cursor is still up in `PostClick`, so the button cancels it (`SpellStopTargeting`), remembers that crate kind as refused for the session, prints why ("A receipt could not go on <crate>: the game refused it as a target..." or "<crate> could not be filled from <stack>..."), and the next press tries another crate. With nothing to do a press prints that.
- Receipts: in rep mode the crates and receipts of a plan form a "Receipts (N)" group (N receipts; its rep is the receipts' rep), listed as items like the Favor view (`P.ReceiptSteps`): one row per crate to fill ("77x Journeyman Textiles", cost and Favor, tooltip names the bundle), the empty crates to buy ("62x Waylaid Crate (empty)") or "Nx empty crates you have", and "Nx Forged Delivery Receipt" (rep; tooltip: the Scribe, the Favor it costs). Each item row shows the game's item tooltip on hover. A last grey row, without a right column so it wraps, explains the flow in one sentence written from the plan (`P.ReceiptHowTo`): "Fill the Journeyman Textiles crates and turn them in for Favor. Buy 62 receipts at the Scribe with that and your own Favor. Put one on each empty Waylaid Crate and turn it in." (it names the bought crate type only when every receipt goes on a bought empty, else "empty crate"); its tooltip adds the Scribe and the KLH Fill Crate and KLH Receipt macros.
- Names: every item label is the game's full item name through `P.ItemLabel(itemID, fallback)`, `P.WritName(ref)` ("Craftsman's Writ: ...") and `P.CrateName(ref)` ("Waylaid Crate: ...", or "Waylaid Crate" for the unlabeled one); our data's full name is only the fallback until the game has the item cached. No row abbreviates names; a wrapped line grows its row.
- Money: `P.FormatNumber` and `P.FormatMoney` delegate to the shared `ns.UI` helpers. `P.FormatMoney` shows gold and silver from 1g up (copper rounded into silver) and silver and copper below; `P.ShortMoney` is the same format, so rows, headers and option labels match.
- Receipts: from Friendly on, `S.RepPlan` always weighs receipts against writs. "Spend my Favor on receipts" (`useBalance`) only decides whether the Favor you have pays first: on, your balance is spent, then crates are filled for the rest; off, all the Favor comes from filled crates and your own is kept. A plan with receipts carries `plan.favor = { need, fromBalance, fromCrates }`; the option popup has "Favor for receipts", "Paid with your Favor" (only when spent) and "From crates" rows.
- Shopping list: `ConvertToSearchString(CALLER, { searchString, isExact = true, quantity })` per term, then `CreateShoppingList(CALLER, "KLH Writs" or "KLH Crates", terms)`. `CALLER` is "KlausisLittleHelpers".
- With the AH open, Create Auctionator list then switches to Auctionator's Shopping tab (`AuctionatorTabs_Shopping:Click()`, the same call Auctionator's own `MultiSearch` API makes) and fires `Auctionator.Shopping.Tab.Events.ListSearchRequested` with the new list on `Auctionator.EventBus`, which opens and searches it (`P.OpenShoppingList`; the event part is internal, under pcall, so only the tab switch remains if it changes).
- The feature is `alwaysOn` and registers `/klh writs` even when Auctionator lacks the needed API (the command then prints that it needs Auctionator).

### Price check

The check tells whether the plan's cost per rep (rep mode) or per Favor (Favor mode) is a good deal against the usual cost for the same target and mode. It never judges single items. The only price data is Auctionator's saved daily history (`H.ReadHistory`).

- `P.PriceCheck(r, settings)` runs in the Search path right after `Calculate`, before the result is shown, on the scan-price options, and `FinishDepth` keeps its usual unit, method and days and judges the options it ends with again (`P.RejudgeAtScan`): each final option's plan is repriced at the scan prices (`RepriceLines(o.plan, run.scan, ...)`) and its unit compared with the kept `usualUnit`, so the verdict describes the plan shown, with no extra planner run. Today's side is each option's `plan.cost / plan.gain` at scan prices; `P.PriceCheck` and `P.RejudgeAtScan` share the per-level judging (`JudgeLevels`).
- `P.CheapestAt(r, prices, settings)` builds the usual plan with the same pipeline as today's plan (`BuildCandidates`, then `RepPlan` or `FavorPlan`, then `RepriceLines`) and the same owned items, done-today writs, standing and target. Only the prices are swapped. The cheapest plan is used, with no tie-break or zone options.
- "Usual price from" (`priceMethod`): Typical prices (`typical`, default) prices each item at its exponentially time-weighted median daily low over the last `historyDays` days before today and plans once. Past days (`days`) plans once per past day (`H.DayPrices`) and takes the time-weighted median of unit costs; it costs up to 21 planner runs per Search, done once. Weight halves over the configured half-life in actual elapsed days, not sample positions; missing history falls back to the current price.
- Trend estimate: the planner and market tooltips fit a straight line to log daily unit costs against calendar days and display the implied percentage change per day. A day qualifies only when at least 80% of its cost is observed or carried at most three days, and at least 20% is observed on that day; fallback prices do not count toward either threshold. At least five distinct qualified days spanning seven days are required, the latest must be at most three days old, and every leave-one-out slope must agree in direction with the full slope. Otherwise the tooltip says insufficient reliable history. This is a descriptive estimate, not statistical confidence or a forecast: sparse scans, changing cheapest plans or market selections, carried prices and fallback costs can distort it. Live scan repricing retains the historical estimate.
- Verdict (`H.Verdict`): `pct = round(100 * (today / usual - 1)) / 100`. Cheap when `pct <= -cheapBelow`, Don't buy when `pct > dontBuyAbove`, High when `pct > highAbove`, else OK. The result is `r.priceCheck.byLevel[option level] = { tier, pct, unit }`, plus `method`, `days` and `usualUnit`.
- No verdict, `r.priceCheck.reason`: `none` ("No price history"), `few` ("Not enough price history (N days)", fewer than `minDays` days, capped at `historyDays`, have price history for the items of today's cheapest plan: its writs, writ items, crates and bundle items, as `H.DaysCovered` counts them; `days` in the result is that count), `empty` and `short` (both "No usual price for this target": the usual plan is empty, or reaches less of the target than today's plan).
- Settings (planner options, "Price check" header, below the toggles):

  | Setting | Key | Values | Default |
  |---|---|---|---|
  | Usual price from | `priceMethod` | Typical prices / Past days | Typical prices |
  | History days | `historyDays` | 3 to 21 | 14 |
  | Minimum days | `minDays` | 2 to 14 | 5 |
  | Cheap below (%) | `cheapBelow` | 5 to 50 | 15 |
  | High above (%) | `highAbove` | 5 to 100 | 15 |
  | Don't buy above (%) | `dontBuyAbove` | 20 to 200 | 50 |

  Auctionator keeps 21 days by default, so a longer window adds nothing. Coverage counts the union of days with history for any selected item, not days complete for every item. Past days carries a prior historical price forward before falling back to the current scan price. Thresholds apply after rounding the percentage to a whole number; Don't buy takes precedence if its threshold overlaps High.

  Changing planner settings or switching profiles clears an existing plan and asks for Search again; it also recalculates the AH market indicator without starting a scan or live listing queries. During combat the refresh is deferred.
- Display:
  - Each option row gets a tinted chevron before its cost (`OptionRow` draws `UI.Textures` name `ns.WritHistory.TIER_ICON[tier]` with `ApplyOrDot` and tints it with `TIER_COLOR[tier]`; see [UI](<UI.md>)): Cheap `writCheap`, one chevron down, green; OK none; High `writHigh`, one chevron up, orange; Don't buy `writDontBuy`, two chevrons up, red. The shapes differ so it reads without colour vision.
  - The summary has no price line: the chevron on the option row is the verdict at a glance.
  - The option's hover tooltip gets a "Price check" row like Cost and Gain: the change against usual right aligned in the tier colour (`P.PricePct`, e.g. "+44%"), or the reason, followed by "Per rep" (or "Per Favor") and "Usual" rows with the two costs per unit.
  - While the history has fewer than 10 days, the tooltip row adds a grey "(N days)" (`P.YoungNote`), so a verdict from a short history reads as a rough one. No prices ship with the addon: Auctionator's history is per realm and faction, so baked-in values would judge other auction houses wrongly and go stale.
  - Without a verdict the option tooltip's "Price check" row gives the reason.
- Icons are our own white 32x32 RGBA PNGs in `Media/`, drawn as SVG in `scripts/media/` and tinted in code with `SetVertexColor`. Inline `|A:...|a` and `|T:...|t` markup does not render on Forever (tested in game in a tooltip and in chat), which is why the icon is a texture on the row. The files are our own `Media/` PNGs named by the three `UI.Textures` entries.
- The chevron PNGs load and show in game (checked on Forever); whether a newly added `Media` file needs a client restart rather than a `/reload` was not determined, so restart once if a new icon does not appear.

### AH price depth

- At the AH (`AUCTION_HOUSE_SHOW` until `AUCTION_HOUSE_CLOSED`), each Search first plans from scan prices, then queries live listings only for items the options need at least "Add up listings from" of (setting `liveMinQty`, 2 to 100, default 10; owned items are subtracted first). Writs and their items are mostly needed a few at a time and keep the scan price, whose lowest listing already covers a small buy; crate fills and empty crates for receipts usually pass the limit, since large buys run through many listings. With nothing to check, the plan stays on scan prices with the "(only K listed at last scan)" hints. The summary shows "Adding up AH listings..." with "N of M items".
- The queue sends one `SendSearchQuery(itemKey, {{ sortOrder = Price }}, false)` at a time, 0.3 s apart. It waits while `IsThrottledMessageSystemReady()` is false or Auctionator's own search queue (`Auctionator.AH.Queue.queue`, internal) is not empty, retrying on a timer and on `AUCTION_HOUSE_THROTTLED_SYSTEM_READY` (events never cut the 0.3 s gap short). It waits for `GetItemKeyInfo` before searching (queries for uncached keys are ignored, as Auctionator found), up to 20 timer steps (about 6 s), retries a query after 5 s without results up to 3 times, then skips the item (it keeps its scan price).
- The result path follows the event: `COMMODITY_SEARCH_RESULTS_UPDATED` reads `GetCommoditySearchResultInfo` (`unitPrice`, `quantity`), `ITEM_SEARCH_RESULTS_UPDATED` reads `GetItemSearchResultInfo` (`buyoutAmount / quantity`; `buyoutAmount` is the whole auction's price, and bid-only auctions are skipped). `GetItemCommodityStatus` takes an `ItemLocation`, so it cannot classify items by ID.
- Results are cached per item until the AH closes; Search clears the cache and fetches again. A new Search cancels the run; closing the AH stops it and uses the partial results.
- Replanning: effective prices for the needed quantities feed `W.BuildCandidates` and the search again, up to 3 rounds, fetching items new to the plan (an item that failed is not asked for again in the same run). Needed quantities are the union over all options (the largest count per item). For each option level the lowest `D.PlanCost` across rounds wins (each keeps the round it came from for its crate bundles). Its lines are then re-priced with the same effective prices (`P.RepriceLines`, on copies, since options share crate and receipt lines, with owned items drawn from one pool), and its total becomes the sum of its lines, so the option row, the group headers and the lines always agree. The frontier of those live-priced options is shown. Favor-mode options show no zones.
- Too few listed: the listed part costs its listings and the rest the higher of the dearest listing and the scan price. The line is marked "(only K listed)".
- None listed: the item has no price, so writs and crates needing it are left out and `D.PlanCost` of a plan that needs it is nil, so that plan is never chosen. Fetched items outside the current needs are priced at their cheapest listing.
- Away from the AH, lines needing more than Auctionator's last scan saw are marked "(only K listed at last scan)"; this hint is off if Auctionator's internals change.
- Listing marks live only on the options (`o.marks`: `{ live, short }` from `D.EffectivePrices`, or `{ short, atScan = true }` for the last-scan hint). An option view keeps a reference to its option (`OptionView`, field `option`) and reads them live through `MarksOf`, so each option's popup shows its own notes. Code layout: `Calculate` builds the result, `RepOptions` the rep options (`ReceiptInput` for the receipts input), `SetOptions` (frontier, Fewest buys, selection) is shared with `FinishDepth`; `P.Show` draws through the view, and `P.DrawState` sets the Search/Cancel and Create states.
- Not yet checked in game: whether Forever trade goods are commodities, the real throttle behaviour, and whether the first commodity result page is enough (more pages are not requested).

### Market index

The market index builds candidates once per price set. Errors during its update are reported through `geterrorhandler`.

The "Writ Planner" button at the auction house carries a chevron for the market as a whole, without a target: is now a time to buy?

- `P.MarketIndex(input, settings, history, today)` builds candidates from a neutral copy of the snapshot (`P.NeutralInput`: no owned items, bags, done-today writs, accepted writs or level), so it reads the same for every player on this auction house and does not drift as the player buys or turns in.
- Rep: every available writ's cost per rep (writ plus its requested items). Favor: every buyable crate's cost per Favor (crate plus its cheapest fill bundle). Each index is the mean of the cheapest `marketShare` percent of those sources (`P.TopMean`, at least one source; setting "Market index share (%)", 5 to 100, default 25).
- The usual index is the same top share at usual prices, with the price check's method, history days, minimum days and tiers. The minimum days count over the item IDs of today's cheapest sources. Reasons without a verdict: `none`, `few`, `empty`.
- The button (210 px, label on the left) shows both markets like the tooltip rows, writs first, then a thin vertical separator, then crates: each its chevron and change, "+27%" in the tier colour (`P.MarketPart`). OK shows its grey change without a chevron; a market without a verdict is left out, and the separator only shows when both have one. Its popup (`P.MarketLines`) has a block per market ("Writs, cheapest 25%", "Crates, cheapest 25%"): the change in the tier colour (plus the young-history note), the verdict in words, "Per rep" or "Per Favor", "Usual", "Last N days" (lowest and highest daily index in the window), "Counted" (how many of the available writs or crates the share takes) and the three cheapest sources by full name with their cost per unit, then a note on what is compared. The index result carries `count`, `total`, `best`, `low`, `high` and `window` for this.
- Refresh: on `AUCTION_HOUSE_SHOW` (next frame), and while the AH is open an `OnUpdate` watcher polls Auctionator's scan flag every 0.5 s and recomputes when a scan finishes; nothing is computed while Auctionator scans. The watcher stops on `AUCTION_HOUSE_CLOSED`. Auctionator's API v1 has no "database updated" callback, so the scan flag is the trigger.

## Dependencies

- Internal: `ns.UI` (and `UI.Textures`, `UI.ScrollArea`, `UI.ZoneHeader`, `UI.EmptyState`, `UI.DropdownMenu`), `ns.Hub`, `ns.GetSettings`, `ns.OpenFeatureOptions`, `ns.RegisterSlashCommand`, `ns.Data`.
- External: Auctionator API v1 (`GetAuctionPriceByItemID`, `GetAuctionAgeByItemID`, `ConvertToSearchString`, `CreateShoppingList`), Auctionator internals (`Database:GetPriceHistory`, `AH.Queue`, guarded), `C_AuctionHouse`, `C_Timer`, `C_Container`, `C_QuestLog`, `C_Reputation`, `C_CurrencyInfo`, `C_DateAndTime`, `C_Item`.

## Testing

- `cover_test.lua`: `Cover` and `CoverTable`.
- `plan_test.lua`: `FavorPlan` and `RepPlan` with owned and bought crates, receipts and caps.
- `optimal_test.lua`: compares `S.RepPlan` and `S.FavorPlan` with a brute force that tries every writ subset, receipt count, crate count and split of owned crates between filling and receipts, on 650 seeded random cases (writs only, with receipts and bought crates, with owned crates). Any plan dearer than the true cheapest fails the test.
- `tiebreak_test.lua`: `Tiebreak` with 5 percent and 1 percent thresholds.
- `writuse_test.lua`: `U.ReceiptPlan` (receipts across stacks, labeled and unlabeled crates, refused crate kinds), `U.FillPlan` (one stack per bundle, unlabeled crates skipped, refused kinds) and `U.MacroBody`.
- `candidates_test.lua`: `BuildCandidates` (done writs, the level gates, unpriced, faction, bank container IDs).
- `observe_test.lua`: `Observe`, `SettleWrit`, `CrateFavor`, `DepartedCrate`, `SealedRow`, and candidates using observed values.
- `writhistory_test.lua`: `H.Median`, `TypicalPrices`, `DaysCovered`, `DayPrices`, `Verdict` thresholds and rounding, and `ReadHistory` with a stubbed Auctionator database (non-table internals and rows ignored).
- `market_test.lua`: `P.NeutralInput`, `P.TopMean`, `P.MarketIndex` (rep and Favor, share, both methods, reasons), `P.MarketPart`, `P.MarketLines`; `writdepthwiring_test.lua` also checks the refresh on AH open and after a scan, and that the watcher stops on close.
- `pricecheck_test.lua`: `P.CheapestAt`, `P.PriceCheck` (both methods, each reason, minimum days over the plan's items only), `P.RejudgeAtScan` and the display helpers (`P.PricePct`, `P.YoungNote`, the tooltip rows).
- `plannerevents_test.lua`: the planner's event frames and view wiring with mocked frames and Auctionator.
- `writdepth_test.lua`: `Cost` (single and many tiers, too few, none), `Needs` with owned items, `EffectivePrices`, `PlanCost` (owned mats valued), `ShortAtScan`.
- `writdepthqueue_test.lua`: the queue with a stubbed API: commodity and item paths, throttle and Auctionator waits, key info wait, stale runs, AH close, cache, timeouts.
- `writdepthwiring_test.lua`: planner wiring with stubbed `C_AuctionHouse` and Auctionator: scan hint, replanning onto the really cheaper writ, live marks and info lines, the verdict of the live-priced options, cache reuse, AH closed mid-run.
- `planner_test.lua`: `GainTo`, `ParseAmount`, `CleanAmount`, `FormatNumber`, `FormatMoney`, `ShortMoney`, `ResetText`, `ShoppingTerms`, `RepriceLines`, `MissingNames`, `EmptyCrates`, `SwitchMode`, `RestoreState`, `FewestBuys`, `Frontier`, `NeedIDs`, `OptionLabel`, `OptionRows`, `PlanLines`, `Entries`, `Summary`. It stubs `ns.RegisterFeature` so the module loads.
- `data_test.lua`: row counts (150 writs, 30 crates), a known writ, sealed crate rows, and that most rows have turn-in data.
- `writsnapshot_test.lua`: `WritState.Snapshot` keeps only prices from the newest Auctionator scan.
- `writmode_tabs_test.lua`, `writtarget_skin_test.lua`: the Rep/Favor stretch buttons with and without EllesmereUI, and the skinned amount box.
- `writs_page_fixture.lua` builds the page inside the real hub (`Build({ atlases, skinned, reputation, ... })`) with a driven planner (`Search`, `Complete`, `Pick`, `Done`). On it: `writs_page_test.lua` (geometry: the page fills the host, controls at `PAD`, the rule, the two columns between the `PAD`s, no pinned rows), `writs_entry_test.lua` (the feature's `hub` entry, the AH button's show and hide rules, its tooltip, closing the AH leaving the hub open), `writs_hub_test.lua` (the Helpers row, `/klh writs` and the empty state without a usable API) and `writs_status_link_test.lua` (the status line link to Reputation and its tooltip).
- `writs_components_test.lua`: `OptionRow`, `LineRow`, `Controls` and `PlanPane` on stub frames (the tier chevrons, hover wash, columns). `writplan_pick_test.lua` and `planner_groups_test.lua`: option selection by level and the groups and entries of a plan. `repfinder_writlink_test.lua`: the "Plan writs" action on the Favor faction pages.
- `writs_page_guards.lua` runs the design guards over the Writs page (see [Tooling and Tests](<Tooling and Tests.md>)); `writ_files_test.lua` keeps every `Features/WritCrate/` file in the TOC at 400 lines or fewer, with `WritCrateState.lua` the one listed exception.
- `writlearner_test.lua`: `WritState.Learner` fed in the client's event orders: writ turn-ins, late reputation, Friendly zeros, crate gains before and after the bag update, the 5 second window and halving.

Live Auctionator calls and what the game really draws are not tested; the page is tested on stub frames.

## Potential Improvements

- `RepPlan` recomputes Favor tables per used-empty count with a cache, but the loop over receipts is O(target / 50) tables. It is fast now. A very large target on a slow client could be noticeable.
- Away from the AH prices use the lowest listing. Replanning with effective prices is not guaranteed optimal when several items get much dearer at once.
- Writ and item names depend on `C_Item.GetItemNameByID`, which can be empty until item data is cached. The fallback is the name from the data file.
- Unconfirmed Artisan crate Favor values stay marked "(unconfirmed)" until one is observed.
