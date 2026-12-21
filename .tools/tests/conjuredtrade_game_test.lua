local names = { "UnitClass", "UnitExists", "UnitIsPlayer", "UnitIsUnit", "UnitCanCooperate", "CheckInteractDistance",
    "UnitInParty", "UnitInRaid", "InCombatLockdown", "C_SpellBook", "C_Container", "C_Item",
    "GetTradePlayerItemInfo", "issecretvalue", "UnitName", "GetTime", "CursorHasItem", "TradeFrame" }
local saved = {}
for _, k in ipairs(names) do saved[k] = rawget(_G, k) end

addon("Features/ConjuredTrade/ConjuredTradeGame.lua")
local G = ns.ConjuredTradeGame
ok(G ~= nil, "module loaded")

local secret = {}
_G.issecretvalue = function(v) return v == secret end

_G.UnitClass = function() return "Magier", "MAGE" end
eq(G.Class(), "MAGE")
_G.UnitClass = function() return secret, secret end
eq(G.Class(), nil, "secret class")

_G.C_SpellBook = { IsSpellKnown = function(id) return id == 1 end }
eq(G.Known(1), true)
eq(G.Known(2), false)
_G.C_SpellBook = { IsSpellKnown = function() return secret end }
eq(G.Known(1), false, "secret known")

local items = {
    [0] = { [1] = { itemID = 100, stackCount = 20, isLocked = true }, [2] = { itemID = 999, stackCount = 5 }, [3] = { itemID = 100, stackCount = 4 } },
    [1] = { [1] = { itemID = secret, stackCount = 20 }, [2] = { itemID = 101, stackCount = secret }, [3] = { itemID = 101, stackCount = 1 } },
    [4] = { [1] = { itemID = 100, stackCount = 20, isLocked = secret } },
}
local sizes = { [0] = 3, [1] = 3, [2] = 0, [3] = 0, [4] = 1 }
_G.C_Container = {
    GetContainerNumSlots = function(bag) return sizes[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot) return items[bag] and items[bag][slot] end,
}
local maxReads = 0
_G.C_Item = { GetItemMaxStackSizeByID = function(id) maxReads = maxReads + 1; if id == 100 then return 20 end return 5 end }
local bag = G.Bag({ [100] = true, [101] = true })
eq(#bag, 4)
local e1 = bag[1]; eq(e1.bag, 0); eq(e1.slot, 1); eq(e1.itemID, 100); eq(e1.count, 20); eq(e1.max, 20)
eq(e1.locked, true, "locked slot")
eq(bag[2].locked, false, "unlocked slot")
eq(bag[4].locked, true, "an unreadable lock counts as locked, so the stack is never placed twice")
local e2 = bag[2]; eq(e2.bag, 0); eq(e2.slot, 3); eq(e2.itemID, 100); eq(e2.count, 4); eq(e2.max, 20)
local e3 = bag[3]; eq(e3.bag, 1); eq(e3.slot, 3); eq(e3.itemID, 101); eq(e3.count, 1); eq(e3.max, 5)
local e4 = bag[4]; eq(e4.bag, 4); eq(e4.slot, 1); eq(e4.itemID, 100); eq(e4.count, 20); eq(e4.max, 20)
eq(maxReads, 2, "max stack size read once per item id")
G.Bag({ [100] = true, [101] = true })
eq(maxReads, 2, "and remembered")

eq(#G.Bag(nil), 0, "nil set")
do
    local real = _G.C_Container.GetContainerNumSlots
    _G.C_Container.GetContainerNumSlots = function() return secret end
    eq(#G.Bag({ [100] = true }), 0, "secret slot count")
    _G.C_Container.GetContainerNumSlots = real
    local realMax = _G.C_Item.GetItemMaxStackSizeByID
    _G.C_Item.GetItemMaxStackSizeByID = function() return secret end
    items[2] = { [1] = { itemID = 102, stackCount = 20 } }
    sizes[2] = 1
    eq(#G.Bag({ [102] = true }), 0, "secret max")
    _G.C_Item.GetItemMaxStackSizeByID = function() return 20 end
    eq(#G.Bag({ [102] = true }), 1, "a secret max is not remembered")
    _G.C_Item.GetItemMaxStackSizeByID = realMax
end

local tradeIds = { [1] = 5350, [3] = 5232, [4] = secret }
_G.GetTradePlayerItemInfo = function(i)
    if tradeIds[i] then return "n", 1, 1, 1, 0, false, false, tradeIds[i] end
    return nil, nil, 0, 0, nil, false, false, 0
end
local t = G.Trade()
eq(t[1], 5350)
eq(t[2], nil, "Forever reports itemID 0 for an empty slot")
eq(t[3], 5232)
eq(t[4], nil, "secret item id")
eq(t[6], nil, "every empty slot is free")

local shown, holds = true, true
_G.TradeFrame = { IsShown = function() return shown end }
_G.CursorHasItem = function() return holds end
eq(G.TradeOpen(), true); eq(G.CursorHolds(), true)
shown, holds = secret, nil
eq(G.TradeOpen(), false, "secret shown"); eq(G.CursorHolds(), false)

local u = { exists = true, player = true, self = false, coop = true, near = true }
_G.UnitExists = function() return u.exists end
_G.UnitIsPlayer = function() return u.player end
_G.UnitIsUnit = function() return u.self end
_G.UnitCanCooperate = function() return u.coop end
_G.CheckInteractDistance = function(unit, d) eq(d, 2); return u.near end
eq(G.Tradable("target"), true)
for _, k in ipairs({ "exists", "player", "coop", "near" }) do
    u[k] = false; eq(G.Tradable("target"), false, k); u[k] = true
end
do
    u.near = false
    local okFar, why = G.Tradable("target")
    eq(okFar, false); eq(why, "range", "only distance fails")
    u.coop = false
    okFar, why = G.Tradable("target")
    eq(okFar, false); eq(why, nil, "a hostile player out of range is no range case")
    u.coop, u.near = true, true
end
u.self = true; eq(G.Tradable("target"), false, "self"); u.self = false
_G.UnitIsUnit = function() return secret end
eq(G.Tradable("target"), false, "secret IsUnit")
_G.UnitIsUnit = function() return nil end
eq(G.Tradable("target"), true, "nil IsUnit")
_G.UnitIsUnit = function() return false end
_G.UnitCanCooperate = function() return secret end
eq(G.Tradable("target"), false, "secret cooperate")
_G.UnitCanCooperate = function() return true end
_G.CheckInteractDistance = function() return secret end
do
    local okSecret, why = G.Tradable("target")
    eq(okSecret, false, "secret distance"); eq(why, nil, "secret distance is no range case")
end

_G.UnitInParty = function() return false end
_G.UnitInRaid = function() return 5 end
eq(G.InGroup("target"), true)
_G.UnitInRaid = function() return nil end
eq(G.InGroup("target"), false)

_G.UnitName = function(unit) if unit == "NPC" then return "Partner", "Realm" end return secret end
eq(G.Name("NPC"), "Partner", "name without realm")
eq(G.Name("target"), nil, "secret name")
_G.GetTime = function() return 12.5 end
eq(G.Now(), 12.5)
_G.GetTime = function() return secret end
eq(G.Now(), nil, "secret time")

_G.InCombatLockdown = function() return true end
eq(G.Combat(), true)
_G.InCombatLockdown = function() return false end
eq(G.Combat(), false)

for _, k in ipairs(names) do _G[k] = saved[k] end
