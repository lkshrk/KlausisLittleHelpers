local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
_G.UISpecialFrames = {}
_G.UIParent.GetEffectiveScale = function() return 1 end
ns.ID = "KlausisLittleHelpers"
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "Data", "Logic", "Game", "Pick", "Button" }) do addon("Features/ConjuredTrade/ConjuredTrade" .. f .. ".lua") end

local P, B = ns.ConjuredTradePick, ns.ConjuredTradeButton
ok(P ~= nil and B ~= nil, "modules loaded")

local printed, trades, accepts, fills, filled, requested = {}, {}, 0, 0, nil, nil
ns.Print = function(msg) printed[#printed + 1] = msg end
local class, held, units = "WARLOCK", {}, {}
local tradeShown, cursor, inTrade = false, false, {}
local HS = 9421
local settings = ns.ConjuredTradeData.DEFAULTS
ns.GetSettings = function(key) eq(key, "ConjuredTrade"); return settings end

_G.UnitClass = function() return "x", class end
_G.C_SpellBook = { IsSpellKnown = function(id) return id == 11730 or id == 6201 or id == 10140 or id == 28612 end }
_G.C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and #held or 0 end,
    GetContainerItemInfo = function(bag, slot) return bag == 0 and held[slot] or nil end,
}
_G.C_Item = { GetItemMaxStackSizeByID = function(id) return id == HS and 1 or 20 end }
_G.UnitExists = function(u) return units[u] ~= nil end
_G.UnitIsPlayer = function(u) return units[u] ~= nil end
_G.UnitIsUnit = function() return false end
_G.UnitCanCooperate = function(_, u) return units[u] == "friend" or units[u] == "far" end
_G.CheckInteractDistance = function(u) return units[u] ~= "far" end
_G.UnitName = function(u) return units[u] and ("P-" .. u) or nil end
_G.GetTime = function() return env.clock end
_G.InitiateTrade = function(u) trades[#trades + 1] = u end
_G.AcceptTrade = function() accepts = accepts + 1 end
_G.GetCursorPosition = function() return 100, 200 end
_G.GetTradePlayerItemInfo = function(i) return nil, nil, 0, 0, nil, false, false, inTrade[i] or 0 end
_G.TradeFrame = { IsShown = function() return tradeShown end }
_G.CursorHasItem = function() return cursor end
ns.ConjuredTradeTrade = {
    Fill = function(s) fills = fills + 1; filled = s end,
    Request = function(u) requested = ns.ConjuredTradeGame.Name(u) end,
}

B.Build()
local button = _G.KLHConjuredTradeButton
ok(button ~= nil, "named button")
eq(button.template, "SecureActionButtonTemplate", "secure template")
eq(button:GetAttribute("useOnKeyDown"), false, "acts on key up")

local sets = 0
local realSet = button.SetAttribute
button.SetAttribute = function(self, k, v) sets = sets + 1; return realSet(self, k, v) end

local function Reset()
    printed, trades, accepts, fills, sets, filled, requested = {}, {}, 0, 0, 0, nil, nil
    units, held, tradeShown, class, env.combat, cursor, inTrade = {}, {}, false, "WARLOCK", false, false, {}
    settings = ns.ConjuredTradeData.DEFAULTS
    button.attributes.type, button.attributes.spell = nil, nil
    if P.Active() then P.Stop() end
end

local function Press()
    env.Fire(button, "PreClick", "LeftButton", true)
    env.Fire(button, "PostClick", "LeftButton", true)
    env.Fire(button, "PreClick", "LeftButton", false)
    local armed = { type = button:GetAttribute("type"), spell = button:GetAttribute("spell") }
    env.Fire(button, "PostClick", "LeftButton", false)
    return armed
end

local function Stone() held = { { itemID = HS, stackCount = 1 } } end

Reset()
local armed = Press()
eq(armed.type, "spell", "conjure arms spell")
eq(armed.spell, 11730, "highest known rank")
eq(button:GetAttribute("type"), nil, "type cleared after the click")
eq(#printed, 0)

Reset()
env.combat = true
armed = Press()
eq(sets, 0, "combat: no attribute writes")
eq(armed.type, nil)
eq(#printed, 1, "combat conjure refused")
eq(printed[1], "Can't conjure in combat.")

Reset(); Stone()
units = { mouseover = "friend", target = "friend" }
Press()
eq(#trades, 1, "one trade")
eq(trades[1], "mouseover", "trade mouseover first")
eq(requested, "P-mouseover", "the request names the partner")

Reset(); Stone()
units = { mouseover = "enemy", target = "friend" }
Press()
eq(trades[1], "target", "trade target fallback")

Reset(); Stone()
Press()
eq(P.Active(), true, "pick start")
local label = _G.KLHConjuredTradePick
ok(label ~= nil and label:IsShown(), "label shown")
eq(label.mouse, false, "label ignores the mouse")
eq(label.strata, "TOOLTIP")
eq(#_G.UISpecialFrames, 1, "Esc closes the label")
eq(#trades, 0)
Press()
eq(P.Active(), false, "pick cancel on second press")
ok(not label:IsShown(), "label hidden")
Press(); Press(); Press()
eq(#_G.UISpecialFrames, 1, "listed once")
eq(P.Active(), true)
label:Hide()
eq(P.Active(), false, "Esc ends picking")

Reset(); Stone()
Press()
units = { target = "enemy" }
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(P.Active(), true, "enemy target ignored")
eq(#trades, 0)
units = { target = "friend" }
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(P.Active(), false, "pick ends on a player")
eq(#trades, 1)
eq(trades[1], "target", "pick target")
eq(requested, "P-target", "pick names the partner")
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(#trades, 1, "no trade after the pick")

Reset(); Stone()
Press()
eq(P.Active(), true)
units = { mouseover = "friend" }
Press()
eq(P.Active(), false, "a trade press ends picking")
eq(#trades, 1)
units = { mouseover = "friend", target = "friend" }
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(#trades, 1, "no second trade from the ended pick")

Reset(); Stone()
Press()
eq(P.Active(), true)
tradeShown = true
units = { target = "friend" }
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(P.Active(), false, "pick ends while a trade is open")
eq(#trades, 0, "no trade over an open one")
eq(requested, nil)

Reset(); Stone()
Press()
eq(P.Active(), true)
env.RunTimers(P.PICK_TIMEOUT)
eq(P.Active(), false, "pick timeout")
Reset(); Stone()
Press()
env.RunTimers(P.PICK_TIMEOUT - 2)
Press(); Press()
eq(P.Active(), true, "second pick")
env.RunTimers(3)
eq(P.Active(), true, "a stale timer leaves a newer pick")
env.RunTimers(P.PICK_TIMEOUT)
eq(P.Active(), false, "the newer pick times out")

Reset(); Stone()
tradeShown = true
inTrade = { [1] = HS }
Press()
eq(accepts, 1, "accept on click")
Press()
eq(accepts, 2, "once per click")
env.FireEvent("TRADE_ACCEPT_UPDATE", 0, 1)
env.FireEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
env.RunTimers(30)
eq(accepts, 2, "accept only on click")

Reset(); Stone()
tradeShown = true
Press()
eq(fills, 1, "fill step")
eq(accepts, 0)
ok(filled and #filled.placements == 1 and filled.placements[1].tradeSlot == 1, "fill gets the click's snapshot")

Reset(); Stone()
tradeShown = true
cursor = true
Press()
eq(fills, 0, "an item on the cursor is never swapped in")
eq(printed[1], "Put down the item on your cursor first.")

Reset(); Stone()
tradeShown = true
inTrade = { 1, 2, 3, 4, 5, 6 }
Press()
eq(fills, 0, "slots short: nothing placed"); eq(accepts, 0)
eq(printed[1], "Not enough free trade slots.")

Reset()
class = "PRIEST"
armed = Press()
eq(armed.type, nil, "other class: no attribute")
eq(#printed, 1, "other class")
eq(printed[1], "Conjured Trade is for warlocks and mages.")

Reset()
_G.C_SpellBook = { IsSpellKnown = function() return false end }
Press()
eq(printed[1], "You don't know the conjure spell yet.")

Reset()
class = "MAGE"
_G.C_SpellBook = { IsSpellKnown = function() return true end }
settings = { water = 0, food = 0 }
Press()
eq(printed[1], "Set water or food above 0 in the Conjured Trade options.")

Reset()
class = "MAGE"
held = { { itemID = 8079, stackCount = 20 } }
armed = Press()
eq(armed.spell, 28612, "mage default settings conjure food")

Reset()
class = "MAGE"
_G.C_SpellBook = { IsSpellKnown = function(id) return id == 10140 end }
held = { { itemID = 8079, stackCount = 20 } }
units = { target = "friend" }
Press()
eq(trades[1], "target", "water-only mage still trades")
eq(printed[1], "You don't know Conjure Food yet, so trades carry water only.")
_G.C_SpellBook = { IsSpellKnown = function(id) return id == 11730 or id == 6201 or id == 10140 or id == 28612 end }

Reset()
tradeShown = true
armed = Press()
eq(accepts, 0, "trade open, bag empty: no accept")
eq(fills, 0)
eq(armed.spell, 11730, "trade open, bag empty: conjure")

Reset()
held = { { itemID = HS, stackCount = 1, isLocked = true } }
tradeShown = true
inTrade = { [1] = HS }
Press()
eq(accepts, 1, "the stone in the trade still counts, so accept")

Reset()
held = { { itemID = HS, stackCount = 1, isLocked = true } }
tradeShown = true
cursor = true
Press()
eq(accepts, 0, "a stone held on the cursor is not in the trade: no accept")
eq(printed[#printed], "Put down the item on your cursor first.")

Reset(); Stone()
units = { mouseover = "far" }
Press()
eq(P.Active(), false, "far mouseover: no pick")
eq(#trades, 0)
eq(printed[1], "Too far away to trade.")
Reset(); Stone()
units = { target = "far" }
Press()
eq(P.Active(), false, "far target: no pick")
eq(printed[1], "Too far away to trade.")
Reset(); Stone()
units = { mouseover = "far", target = "friend" }
Press()
eq(trades[1], "target", "far mouseover, near target: trade target")

Reset(); Stone()
Press()
eq(P.Active(), true)
units = { target = "far" }
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(P.Active(), true, "far pick keeps picking")
eq(#trades, 0)
eq(#printed, 1); eq(printed[1], "Too far away to trade.")
units = { target = "friend" }
env.FireEvent("PLAYER_TARGET_CHANGED")
eq(#trades, 1, "a near pick trades")

Reset(); Stone(); env.combat = true
units = { target = "friend" }
Press()
eq(trades[1], "target", "combat: trade still opens")
eq(sets, 0, "combat trade: no attribute writes")
Reset(); Stone(); env.combat = true
tradeShown = true
Press()
eq(fills, 1, "combat: fill still runs")
eq(sets, 0, "combat fill: no attribute writes")
Reset(); Stone(); env.combat = true
tradeShown = true
inTrade = { [1] = HS }
Press()
eq(accepts, 1, "combat: accept still runs")
eq(sets, 0, "combat accept: no attribute writes")
