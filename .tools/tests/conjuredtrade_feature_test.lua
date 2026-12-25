local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
_G.UISpecialFrames = {}
_G.UIParent.GetEffectiveScale = function() return 1 end
_G.GetBuildInfo = function() return "1.60.1", "71542", "", 16001 end
local fakeDB = { char = {}, profile = { features = {} } }
_G.LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return fakeDB end } end end
addon("Core/Core.lua")
ns.ID = "KlausisLittleHelpers"

local reads, notified = 0, 0
local realGet = ns.GetSettings
ns.GetSettings = function(key)
    if key == "ConjuredTrade" then reads = reads + 1 end
    return realGet(key)
end
ns.NotifyOptionsChanged = function() notified = notified + 1 end
local function Amounts(water, food) fakeDB.profile.features.ConjuredTrade = { water = water, food = food } end
local function Stored() local s = fakeDB.profile.features.ConjuredTrade; return rawget(s, "water"), rawget(s, "food") end

addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "Data", "Logic", "Game", "Pick", "Trade", "Button", "" }) do
    addon("Features/ConjuredTrade/ConjuredTrade" .. f .. ".lua")
end

local T = ns.ConjuredTradeTrade
local spec = ns.features.ConjuredTrade
ok(T ~= nil and type(T.Fill) == "function", "trade module loaded")
ok(spec ~= nil, "registers")
eq(spec.key, "ConjuredTrade"); eq(spec.title, "Conjured Trade"); eq(spec.page, "qol"); eq(spec.alwaysOn, true)
eq(spec.description, "One key to conjure, trade and accept healthstones or mage water and food.")
eq(spec.help, "Bind \"Trade Conjured Items\" in the game's Key Bindings (or /click KLHConjuredTradeButton). Each press does the next step: conjure, open a trade with your mouseover or target (or click a player), fill it, accept.")
eq(spec.defaults.water, 1); eq(spec.defaults.food, 1)
ok(spec.defaults == ns.ConjuredTradeData.DEFAULTS, "one defaults table")

local printed, pickups, clicks, clears = {}, {}, {}, 0
ns.Print = function(msg) printed[#printed + 1] = msg end
local class, held, trade, inGroup, tradeShown, cursor, stuck = "WARLOCK", {}, {}, false, false, false, false
local HS, WATER, FOOD, OTHER = 9421, 8079, 22895, 4540

_G.UnitClass = function() return "x", class end
_G.C_SpellBook = { IsSpellKnown = function(id) return id == 11730 or id == 10140 or id == 28612 end }
_G.C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and #held or 0 end,
    GetContainerItemInfo = function(bag, slot) return bag == 0 and held[slot] or nil end,
    PickupContainerItem = function(bag, slot) pickups[#pickups + 1] = { bag, slot }; cursor = true end,
}
_G.C_Item = {
    GetItemMaxStackSizeByID = function(id) return id == HS and 1 or 20 end,
    GetItemNameByID = function(id) return id == HS and "Major Healthstone" or nil end,
}
_G.ClickTradeButton = function(slot) clicks[#clicks + 1] = slot; if not stuck then cursor = false end end
_G.CursorHasItem = function() return cursor end
_G.ClearCursor = function() clears = clears + 1; cursor = false end
_G.UnitInParty = function(u) return u == "NPC" and inGroup end
_G.UnitInRaid = function() return nil end
_G.UnitExists = function() return false end
_G.GetTradePlayerItemInfo = function(i) return nil, nil, 0, 0, nil, false, false, trade[i] or 0 end
_G.TradeFrame = { IsShown = function() return tradeShown end }
local partner = "Partner"
_G.UnitName = function(u) if u == "NPC" then return partner, nil end end
_G.GetTime = function() return env.clock end
local function Mine() T.Request("NPC") end
local function Snap() return ns.ConjuredTradeLogic.Snapshot(ns.ConjuredTradeGame, ns.GetSettings("ConjuredTrade")) end

spec.enable(ns.GetSettings("ConjuredTrade"))
spec.enable(ns.GetSettings("ConjuredTrade"))
local tradeFrames = 0
for _, f in ipairs(env.frames) do if f.events.TRADE_SHOW then tradeFrames = tradeFrames + 1 end end
eq(tradeFrames, 1, "one trade event frame after enable twice")
ok(_G.KLHConjuredTradeButton ~= nil, "enable builds the button")

local function Reset()
    printed, pickups, clicks, clears = {}, {}, {}, 0
    class, held, trade, inGroup, tradeShown, cursor, stuck = "WARLOCK", {}, {}, false, true, false, false
    Amounts(1, 1)
    partner = "Partner"
    env.FireEvent("TRADE_CLOSED")
end
local function Stone() held = { { itemID = HS, stackCount = 1 } } end
local function Show() env.FireEvent("TRADE_SHOW"); env.RunTimers(1) end

Reset(); Stone()
Show()
eq(#pickups, 0, "stranger trade untouched")
eq(#printed, 0)

Reset(); Stone(); inGroup = true
Show()
eq(#pickups, 1, "group trade filled")
eq(pickups[1] and pickups[1][2], 1, "the stone's slot")
eq(clicks[1], 1, "first free trade slot")
eq(clears, 0, "placed item leaves no cursor")

Reset(); Stone(); Mine()
Show()
eq(#pickups, 1, "key trade filled")
pickups = {}
Mine()
env.FireEvent("TRADE_CLOSED")
Show()
eq(#pickups, 0, "a closed trade clears the request")
Mine()
env.FireEvent("TRADE_REQUEST_CANCEL")
Show()
eq(#pickups, 0, "a cancelled request clears the request")

Reset(); inGroup = true
Show()
eq(#pickups, 0, "short: nothing placed")
eq(#printed, 0, "short: a group member's own trade gets no out-of line")

Reset(); Mine()
Show()
eq(#printed, 1, "short: one line")
eq(printed[1], "Out of Major Healthstone: press the key to conjure.")

Reset(); class = "MAGE"; Mine()
Show()
eq(printed[1], "Out of items: press the key to conjure.", "unknown item name falls back")

Reset(); class = "MAGE"; Mine()
Amounts(2, 1)
held = { { itemID = WATER, stackCount = 20 }, { itemID = FOOD, stackCount = 20 }, { itemID = WATER, stackCount = 20 } }
trade = { [1] = OTHER }
Show()
eq(#pickups, 3, "mage trade carries water and food")
eq(table.concat(clicks, ","), "2,3,4", "free slots in order")

Reset(); Stone(); Mine()
trade = { OTHER, OTHER, OTHER, OTHER, OTHER, OTHER }
Show()
eq(#pickups, 0, "slots short: no pickup")
eq(#printed, 0, "slots short: the automatic fill stays silent")

Reset(); Stone()
T.Fill(Snap())
eq(#pickups, 1, "Fill places the snapshot's placements")
eq(#printed, 0)

Reset(); Stone(); stuck = true
T.Fill(Snap())
eq(clicks[1], 1)
eq(clears, 1, "a failed placement clears the cursor")

Reset(); Stone(); inGroup = true; tradeShown = false
Show()
eq(#pickups, 0, "trade gone by the next frame: nothing placed")
eq(#printed, 0)

Reset(); Stone(); class = "PRIEST"; Mine()
Show()
eq(#pickups, 0, "no kind: nothing")
eq(#printed, 0)

local args = spec.options(ns.GetSettings("ConjuredTrade"))
for _, key in ipairs({ "water", "food" }) do
    local a = args[key]
    eq(a.type, "range", key .. " is a range")
    eq(a.min, 0); eq(a.max, 6); eq(a.step, 1)
    ok(type(a.desc) == "string" and a.desc:find("mage", 1, true), key .. " says it is for mages")
end
ok(args.water.order < args.food.order, "water first")

Amounts(1, 3)
reads = 0
args.water.set(nil, 5)
local w, f = Stored()
eq(w, 5, "amounts: water stored"); eq(f, 1, "amounts: food lowered to fit 6")
eq(notified, 1, "options notified")
ok(reads > 0, "set reads through ns.GetSettings")
eq(args.water.get(), 5); eq(args.food.get(), 1)
args.food.set(nil, 4)
w, f = Stored()
eq(f, 4); eq(w, 2, "raising food lowers water")
args.water.set(nil, 9)
w, f = Stored()
eq(w, 6); eq(f, 0)

fakeDB.profile = { features = {} }
eq(args.water.get(), 1, "a profile reset restores water from the registered defaults")
eq(args.food.get(), 1, "a profile reset restores food from the registered defaults")
args.food.set(nil, 2)
w, f = Stored()
eq(w, 1, "a set after the reset stores the default water too"); eq(f, 2)

Reset(); Stone(); Mine()
inGroup = false
Show()
eq(#pickups, 1, "a key-opened trade is filled once")
pickups = {}
Show()
eq(#pickups, 0, "the next stranger trade is untouched although no close event came")

Reset(); Stone(); Mine()
partner = "Stranger"
Show()
eq(#pickups, 0, "a declined request: the stranger's trade is untouched")
partner = "Partner"
Show()
eq(#pickups, 0, "cleared after any TRADE_SHOW")

Reset(); Stone(); Mine()
env.RunTimers(59)
Show()
eq(#pickups, 1, "same partner within 60 s is filled")

Reset(); Stone(); Mine()
env.RunTimers(61)
Show()
eq(#pickups, 0, "same partner after 60 s is not")

Reset(); Stone()
_G.GetTime = function() return nil end
Mine()
_G.GetTime = function() return env.clock end
Show()
eq(#pickups, 0, "no request time: not mine")

Reset(); Stone(); cursor = true; inGroup = true
Show()
eq(#pickups, 0); eq(#printed, 0, "the automatic fill stays silent")
