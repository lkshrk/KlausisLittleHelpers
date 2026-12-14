addon("Core/UI.lua")
local settings = {}
ns.GetSettings = function(key) eq(key, "Prices", "the price settings are read at use time"); return settings end
local Pr = ns.Prices

local saved = { Auctionator = _G.Auctionator, TSM_API = _G.TSM_API, TSMAPI_FOUR = _G.TSMAPI_FOUR, time = _G.time }
_G.TSMAPI_FOUR = nil

local function Auctionator()
    local api = { GetAuctionPriceByItemID = function(_, id) return ({ [1] = 100, [2] = 200, [3] = 0 })[id] end,
        GetAuctionAgeByItemID = function(_, id) return ({ [1] = 0, [2] = 3 })[id] end }
    return { API = { v1 = api }, Constants = { SCAN_DAY_0 = 0 }, State = {}, Database = { GetPriceHistory = function(_, key)
        if key == "1" then
            return { { rawDay = 11, minSeen = 80, available = 7 }, { rawDay = 10, minSeen = 60 }, { rawDay = 9, minSeen = 90 },
                { rawDay = -40, minSeen = 1 } }
        end
        if key == "5" then error("boom") end
        return {}
    end } }
end
local asked = {}
local function Tsm(bad)
    return {
        GetCustomPriceValue = function(source, item)
            asked[#asked + 1] = source .. " " .. item
            local id = tonumber(item:match("^i:(%d+)$"))
            if source == "dbminbuyout" then return ({ [1] = 500, [2] = 700 })[id] end
            if source == "dbmarket" then return ({ [1] = 400 })[id] end
            if source == "mine" then return 9 end
            if source == "zero" then return 0 end
        end,
        IsCustomPriceValid = function(source) return source ~= (bad or "nope") end,
    }
end

local function Combo(auc, tsm, chosen)
    _G.Auctionator, _G.TSM_API = auc and Auctionator() or nil, tsm and Tsm() or nil
    settings.provider = chosen
    local p = Pr.Provider()
    return p and p.key or nil, select(2, Pr.Chosen())
end

eq(Combo(false, false), nil, "neither addon: no provider")
local usable, why = Pr.Usable()
eq(usable, false); eq(why, "Needs Auctionator or TradeSkillMaster."); eq(Pr.Busy(), false)
eq(Pr.UsualPrices({ [1] = 1 }), nil)
eq(Combo(true, false), "auctionator", "Automatic: only Auctionator present, it is used")
eq(Combo(false, true), "tsm", "Automatic: only TradeSkillMaster present, it is used")
eq(Combo(true, true), "auctionator", "Automatic: Auctionator first when both are loaded")
eq(Combo(true, true, "auto"), "auctionator"); eq((Pr.Chosen()), "auto")
eq(Combo(true, true, "tsm"), "tsm", "a chosen provider wins"); eq((Pr.Chosen()), "tsm")
eq(Combo(true, true, "auctionator"), "auctionator")
local key, fellBack = Combo(true, false, "tsm")
eq(key, "auctionator", "a chosen but missing provider falls back"); eq(fellBack, true)
key, fellBack = Combo(false, true, "auctionator")
eq(key, "tsm"); eq(fellBack, true)
key, fellBack = Combo(false, false, "tsm")
eq(key, nil); eq(fellBack, true)
eq(Combo(true, true, "bogus"), "auctionator", "an unknown setting is Automatic"); eq((Pr.Chosen()), "auto")
eq((Pr.Usable()), true)

Combo(true, false)
local rows = Pr.Providers()
eq(#rows, 2); eq(rows[1].key, "auctionator"); eq(rows[1].label, "Auctionator"); eq(rows[1].available, true); eq(rows[1].missing, false)
eq(rows[2].key, "tsm"); eq(rows[2].label, "TradeSkillMaster"); eq(rows[2].available, false); eq(rows[2].missing, true)
eq(rows[2].reason, "Install TradeSkillMaster.")

_G.Auctionator, _G.TSM_API = { API = { v1 = {} } }, nil
settings.provider = nil
eq(Pr.Provider(), nil, "Auctionator without its price call cannot price")
usable, why = Pr.Usable()
eq(usable, false); eq(why, "Auctionator's API changed; update Auctionator or Klausi's Little Helpers.")
rows = Pr.Providers()
eq(rows[1].available, false); eq(rows[1].missing, false, "installed but not available")
_G.TSM_API = Tsm()
eq(Pr.Provider().key, "tsm", "TradeSkillMaster covers for a broken Auctionator API")

Combo(true, true)
local auc, tsm = Pr.Get("auctionator"), Pr.Get("tsm")
local price, age = auc.price(1)
eq(price, 100); eq(age, 0, "Auctionator gives the scan age with the price")
price, age = auc.price(2); eq(price, 200); eq(age, 3)
eq(auc.price(3), nil, "a zero price is no price"); eq(auc.price(4), nil)
_G.time = function(t) return t and 1000 or 12 * 86400 + 5 end
eq(auc.today(), 12, "Auctionator's day number"); eq(auc.today(3 * 86400), 3)
local hist = auc.history({ 1, 2, 5 })
eq(hist[1][11], 80); eq(hist[1][10], 60); eq(hist[2], nil, "no rows, no entry"); eq(hist[5], nil, "an erroring item is skipped")
eq(auc.usual(1), 80, "Auctionator's usual: the median daily low of the last 14 days")
eq(auc.usual(2), nil, "no history, no usual")
eq(auc.listed(1), 7, "how many the last scan saw"); eq(auc.listed(2), nil)
_G.time = saved.time
eq(auc.busy(), false)
_G.Auctionator.State.IncrementalScanFrameRef = { doingFullScan = true }
eq(auc.busy(), true, "a running Auctionator scan is busy"); eq(Pr.Busy(), true)
settings.provider = "tsm"
eq(Pr.Busy(), false, "TradeSkillMaster is never busy"); eq(tsm.busy(), false)
ok(type(auc.history) == "function" and tsm.history == nil, "only Auctionator has a history")

asked = {}
eq(tsm.price(1), 500); eq(asked[1], "dbminbuyout i:1", "the default price source")
eq(tsm.usual(1), 400); eq(asked[2], "dbmarket i:1", "the default usual source")
eq(tsm.usual(2), nil, "nil = no verdict for that item")
settings.tsmPrice, settings.tsmUsual = "  mine ", "zero"
eq(tsm.price(1), 9, "the user's price source, trimmed"); eq(asked[#asked], "mine i:1")
eq(tsm.usual(1), nil, "a zero usual is none")
settings.tsmPrice, settings.tsmUsual = "", 5
asked = {}
eq(tsm.price(2), 700); eq(asked[1], "dbminbuyout i:2", "a blank setting is the default")
tsm.usual(1); eq(asked[2], "dbmarket i:1", "and so is a non-string one")
settings.tsmPrice, settings.tsmUsual = nil, nil
local usual = Pr.UsualPrices({ [1] = 500, [2] = 700 })
eq(usual[1], 400); eq(usual[2], 700, "an item without a usual keeps its current price")
eq(Pr.UsualPrices({ [2] = 700 }), nil, "no item with a usual: none")

local threw = not pcall(Pr.Register, { key = "x", label = "X", available = function() end })
eq(threw, true, "a provider must bring price, usual and busy")

local spec, frames, printed = nil, {}, {}
ns.RegisterFeature = function(s) spec = s end
ns.Print = function(msg) printed[#printed + 1] = msg end
local notified = 0
ns.NotifyOptionsChanged = function() notified = notified + 1 end
local savedFrame = _G.CreateFrame
_G.CreateFrame = function()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(_, fn) self.handler = fn end
    frames[#frames + 1] = f
    return f
end
addon("Features/Prices/Prices.lua")
eq(spec.key, "Prices"); eq(spec.title, "Prices"); eq(spec.alwaysOn, true); eq(spec.page, "general"); eq(spec.pageOrder, 2);
do
    local using = ns.Prices.Provider()
    eq(spec.current(), using and using.label, "feature pages name the price source in use")
end
 eq(spec.requires, nil)
eq(table.concat(spec.optional, ","), "Auctionator,TradeSkillMaster"); eq(spec.hub, nil, "no hub entry, like Waypoints")
eq(spec.defaults.provider, "auto"); eq(spec.defaults.tsmPrice, "dbminbuyout"); eq(spec.defaults.tsmUsual, "dbmarket")
ok(io.open("Core/Core.lua"):read("*a"):find('\n    Prices = "forever",\n', 1, true), "listed as a Forever feature")

local changes = {}
Pr.OnProviderChanged("test", function(old, new) changes[#changes + 1] = (old and old.key or "none") .. ">" .. (new and new.key or "none") end)
Combo(true, false)
spec.enable()
eq(#changes, 0, "the first resolution is silent")
ok(frames[1].events.ADDON_LOADED, "enable watches addons loading")
_G.TSM_API = Tsm("bad")
frames[1].handler()
eq(#changes, 0, "a second addon does not change Automatic")
_G.Auctionator = nil
frames[1].handler()
eq(changes[1], "auctionator>tsm", "owners hear a change")
_G.Auctionator = Auctionator()
frames[1].handler()
eq(changes[2], "tsm>auctionator", "an addon that loads late takes over")

local args = spec.options()
local provider = args.provider
eq(provider.type, "select"); eq(provider.name, "Take prices from"); eq(provider.get(), "auto", "Automatic by default")
local values = provider.values()
eq(values.auto, "Automatic"); eq(values.auctionator, "Auctionator"); eq(values.tsm, "TradeSkillMaster")
eq(table.concat(provider.sorting(), ","), "auto,auctionator,tsm")
ok(provider.desc():find("In use: Auctionator.", 1, true), "the description names the one in use")
provider.set(nil, "tsm")
eq(settings.provider, "tsm"); eq(changes[3], "auctionator>tsm", "a pick tells the owners"); eq(notified, 1)
provider.set(nil, "tsm"); eq(#changes, 3, "the same value does nothing")
_G.Auctionator = nil
eq(provider.values().auctionator, "Auctionator (not installed)")
provider.set(nil, "auctionator")
eq(settings.provider, "tsm", "a provider that is not installed cannot be picked"); eq(#changes, 3)
settings.provider = "auctionator"
local desc = provider.desc()
ok(desc:find("Auctionator: Install Auctionator.", 1, true), "the description gives the reason: " .. desc)
ok(desc:find("Auctionator is not available; using TradeSkillMaster.", 1, true), "and the fallback in use")
_G.Auctionator = { API = { v1 = {} } }
eq(provider.values().auctionator, "Auctionator (not available)")
settings.provider = "auto"
Pr.ProviderChanged()

for _, case in ipairs({ { "tsmPrice", "TSM price source", "dbminbuyout" }, { "tsmUsual", "TSM usual price source", "dbmarket" } }) do
    local field, name, default = case[1], case[2], case[3]
    local arg = args[field]
    eq(arg.type, "input"); eq(arg.name, name); eq(arg.get(), default, field .. ": default")
    eq(arg.disabled(), false, field .. ": editable with TradeSkillMaster loaded")
    ok(arg.desc():find("Default: " .. default, 1, true))
    local before, lines = #changes, #printed
    arg.set(nil, "  mine ")
    eq(settings[field], "mine", field .. ": a valid source is stored trimmed"); eq(#changes, before + 1, field .. ": and tells the owners")
    eq(arg.get(), "mine")
    arg.set(nil, "bad")
    eq(settings[field], "mine", field .. ": an invalid source keeps the old value"); eq(#changes, before + 1)
    eq(#printed, lines + 1, field .. ": and prints one chat line")
    ok(printed[#printed]:find(name, 1, true) and printed[#printed]:find("bad", 1, true), printed[#printed])
    arg.set(nil, "mine"); eq(#changes, before + 1, field .. ": the same value does nothing")
    arg.set(nil, "   ")
    eq(settings[field], default, field .. ": blank goes back to the default"); eq(#changes, before + 2)
end
settings.tsmPrice = "mine"
eq(tsm.price(1), 9, "the stored source prices items")

_G.TSM_API = nil
eq(args.tsmPrice.disabled(), true, "without TradeSkillMaster the sources are disabled"); eq(args.tsmUsual.disabled(), true)
eq(args.tsmPrice.desc(), "TradeSkillMaster is not loaded."); eq(args.tsmUsual.desc(), "TradeSkillMaster is not loaded.")
eq(provider.values().tsm, "TradeSkillMaster (not installed)")

for k in pairs(settings) do settings[k] = nil end
for k, v in pairs(spec.defaults) do settings[k] = v end
local before = #changes
spec.onReset()
eq(#changes, before + 1, "a profile reset tells the owners")
eq(provider.get(), "auto"); eq(args.tsmPrice.get(), "dbminbuyout"); eq(args.tsmUsual.get(), "dbmarket")

Pr.OnProviderChanged("broken", function() error("oops") end)
local errors = {}
local savedHandler = _G.geterrorhandler
_G.geterrorhandler = function() return function(e) errors[#errors + 1] = e end end
Pr.ProviderChanged(true)
eq(#errors, 1, "a failing owner reaches the error handler"); eq(#changes, before + 2, "and the others still hear it")
_G.geterrorhandler = savedHandler

_G.CreateFrame = savedFrame
_G.Auctionator, _G.TSM_API, _G.TSMAPI_FOUR = saved.Auctionator, saved.TSM_API, saved.TSMAPI_FOUR
