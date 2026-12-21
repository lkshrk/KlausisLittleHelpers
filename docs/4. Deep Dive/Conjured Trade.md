# Deep Dive: Conjured Trade

## Overview

Conjured Trade (feature key `ConjuredTrade`, Forever only, `alwaysOn`, a block on the QoL settings page) gives warlocks and mages one key, "Trade Conjured Items", that hands out conjured items. The player's class picks the kind: a warlock gives one healthstone, a mage the configured stacks of water and food in one trade; other classes get one chat line. Each press does whichever step comes next: conjure, open a trade, fill it, accept. `enable` builds the secure button and the trade event frame once; a second `enable` reuses both.

The binding is `CLICK KLHConjuredTradeButton:LeftButton` in `Bindings.xml` under `BINDING_HEADER_KLH` (label in `Core/Bindings.lua`); it shows on every client and class. A macro can use `/click KLHConjuredTradeButton`: the plain form, which sends one up click. The button acts on the up half only, so a key binding (down and up) and the plain `/click` each do one step; `/click KLHConjuredTradeButton LeftButton true` sends only a down click and does nothing.

## Files

- **`ConjuredTradeData.lua`** (`ns.ConjuredTradeData`): `DEFAULTS` (the one defaults table, used by the registration), `MESSAGES` (every chat line the feature prints: `none` by reason, `far`, `holding`, `nospace`, `combat`, `outOf`, `missing` by kind), the kinds by class, each a list of ranks `{ spell, items }`, lowest first. Healthstone ranks list the plain item and its two Improved Healthstone variants.
- **`ConjuredTradeLogic.lua`** (`ns.ConjuredTradeLogic`, `L`): pure; game reads come in through the `G` it is given. `Rank` (highest known rank; a rank's item ids are looked up in a set built once and kept as `rank.set`), `Clamp(first, second)` (each 0 to 6 whole stacks, the second lowered so the sum is at most 6), `Wants(class, settings, known)` (`{ rank, stacks }` per item, or `nil` and a reason `class`, `spell` or `empty`; a third return names a mage kind set above 0 whose spell is not known), `Short` (the first rank with fewer full stacks in the bags than wanted), `Unit` (mouseover, then target; returns `unit, far`, `far` true when no unit is tradable and either is a friendly player only out of trade distance), `Placements(wants, bag, trade) -> list, complete` (bag slot to free trade slot pairs, `nil` when the free slots are too few; locked bag slots are skipped, and a want is lowered by its stacks in the trade or, when more, its locked full stacks, so a press before the trade slot updates places nothing twice; `complete` only when the trade slots hold every wanted stack, so a stack locked for another reason never counts as traded), `Snapshot(G, settings)` (`{ wants, reason, missing, tradeOpen, holding, short, placements, complete, unit, far }`; `placements` only with a trade open, `unit` and `far` only without one and when not short), `Step(snapshot)`.
- **`ConjuredTradeGame.lua`** (`ns.ConjuredTradeGame`, `G`): every game read, each value through `ns.Plain`: `Class`, `Known` (`C_SpellBook.IsSpellKnown`), `Bag(itemSet)` (with `locked` from `isLocked`; the max stack size is read once per item id), `Trade()` (the six player trade slots by the item id `GetTradePlayerItemInfo` returns), `TradeOpen()` (`TradeFrame` shown), `CursorHolds()` (`CursorHasItem`), `Tradable(unit)` (a friendly player, not you, within trade distance; `false, "range"` when only the distance fails), `Name(unit)` (`UnitName`, without realm), `Now()` (`GetTime`), `InGroup(unit)` (`UnitInParty`, or `UnitInRaid` returning a raid index), `Combat`.
- **`ConjuredTradePick.lua`** (`ns.ConjuredTradePick`, `P`): picking mode, the "Click a player to trade" label that follows the cursor.
- **`ConjuredTradeTrade.lua`** (`ns.ConjuredTradeTrade`, `T`): `T.Request(unit)` (remembers the name of the player the key or a pick asks to trade and the `GetTime()` of the request; nothing else reads them), `T.Fill(snapshot)` and the trade events.
- **`ConjuredTradeButton.lua`** (`ns.ConjuredTradeButton`, `B`): the hidden `SecureActionButtonTemplate` button `KLHConjuredTradeButton` and the step actions.
- **`ConjuredTrade.lua`**: registration and the two options.

## Flow

`PreClick` takes a snapshot and picks the step with `L.Step`:

1. No kind (wrong class, spell not learned, both mage amounts 0): one chat line.
2. Too few full stacks of the highest known rank: `conjure`, also with a trade open, so a short trade is never accepted. Items placed in the trade stay in their bag slot (locked), so they still count. `PreClick` sets `type = "spell"` and the rank's spell; `PostClick` clears it. Only full stacks of the highest known rank count and are placed; lower-rank leftovers and partial stacks are never traded.
3. Trade open: `holding` while the cursor holds an item ("Put down the item on your cursor first."; filling would swap it into the bags, accepting would trade without it), `nospace` when the free trade slots are too few ("Not enough free trade slots."), `fill` while items can be placed, `accept` once the trade slots hold every wanted stack (`AcceptTrade`, from the click, which is the hardware event it needs), else `wait`, which does nothing (a placed stack the trade slot does not report yet).
4. A tradable mouseover, else target: `T.Request` with it, then `InitiateTrade`. A mage whose food or water spell is not learned yet gets one line saying which kind the trade leaves out.
5. A mouseover or target that is a friendly player only out of trade distance: "Too far away to trade." and no picking.
6. Otherwise picking mode starts; a second press while it runs ends it.

Picking mode: the label shows above everything and ignores the mouse. Clicking a player targets them; `PLAYER_TARGET_CHANGED` with a tradable target ends the mode and calls `T.Request("target")` and `InitiateTrade("target")` as the key does (nothing when a trade is already open). A friendly player out of trade distance prints "Too far away to trade." and the mode keeps running. Clicks on anything else leave the mode running. Esc (the label is in `UISpecialFrames`), the second press, any other step or 10 seconds without a pick end it.

## When items are placed

- `TRADE_SHOW`: only when the partner (`UnitName("NPC")`) is the player `T.Request` named and the request is at most 60 seconds old, or the partner is in your party or raid; a stranger's trade is left alone. The initiator gets no event when a request is declined or times out, so the name and the time keep a later stranger's trade from being filled. Each `TRADE_SHOW` clears the request. On the next frame (`C_Timer.After(0)`), once the trade frame is shown, one fresh snapshot decides: when short, nothing is placed, and only for a trade the key asked for one line says "Out of <item name>: press the key to conjure." (or "items" while the name is not cached); a group member's own trade stays silent; with nothing on the cursor and items to place, `T.Fill` places them; otherwise (cursor busy, too few free slots, all in) it stays silent.
- A key press with the trade open and items missing runs `T.Fill` with the click's snapshot.
- `T.Fill(snapshot)` only places: each placement is `C_Container.PickupContainerItem(bag, slot)` then `ClickTradeButton(tradeSlot)`; an item left on the cursor after a placement is cleared.
- `TRADE_CLOSED` and `TRADE_REQUEST_CANCEL` clear the request.

## Combat

Attributes cannot change in combat, so `PreClick` writes none: a conjure in combat prints "Can't conjure in combat." and does nothing. Opening a trade, picking, filling and accepting need no attribute and work as out of combat.

## Settings

`water` and `food` (defaults 1 and 1), range controls 0 to 6, read through `ns.GetSettings("ConjuredTrade")` each time. Setting one stores both through `L.Clamp` with the changed value first, so the other is lowered when the sum would pass 6; then `ns.NotifyOptionsChanged()`. Both are shown on every class; their descriptions say they are for mages.

## Checked in game

- Opening a trade, filling it and accepting with the key. On Forever an empty trade slot reports `GetTradePlayerItemInfo` itemID `0` (and `GetTradePlayerItemLink` nil), so only an id above 0 counts as an item; Blizzard's `TradeFrame` reads the item id the same way.
- Picking mode: `InitiateTrade` called from `PLAYER_TARGET_CHANGED` opens the trade.
- The healthstone rank order (the highest known rank conjures and trades the right stone).

## Not checked in game

- A mage trade (water and food together, conjuring up to the configured stacks).
- `UnitInParty` and `UnitInRaid` on the `NPC` token during a trade.
- `UnitName("NPC")` at `TRADE_SHOW` returning the same name as `UnitName` on the mouseover or target the request went to.

## Game data

From wago.tools, Forever build 1.60.1.71542 (SpellName, SpellEffect, ItemSparse); the ids and their source are in the header of `ConjuredTradeData.lua`.

## Tests

`conjuredtrade_data_test.lua` (kind data), `conjuredtrade_logic_test.lua` (ranks, clamp, wants, short, unit order and range, placements with locked slots, steps including short with a trade open, holding and nospace, the snapshot and when it skips the unit probes), `conjuredtrade_game_test.lua` (game reads, secret values, the max stack size memo), `conjuredtrade_button_test.lua` (conjure arming, combat including trade, fill and accept without attribute writes, unit order, out of range, picking start, pick, cancel, timeout, fill with the click's snapshot, holding and nospace lines, accept, no accept while short), `conjuredtrade_feature_test.lua` (registration, one defaults table, trade events: stranger, group, key-opened, declined request and the 60-second window, short, silent slot shortage and cursor, mage water and food in one trade, `T.Fill` placing and clearing the cursor; the amounts, and a profile reset through Core's `ns.GetSettings` and the registered defaults), `bindings_test.lua` (the click binding, by name, self-closing), `options_test.lua` (coverage inventory, QoL order).
