addon("Core/Tsm.lua")
local Tsm = ns.Tsm

local saved = { TSM_API = _G.TSM_API, TSMAPI_FOUR = _G.TSMAPI_FOUR, TradeSkillMasterDB = _G.TradeSkillMasterDB }
_G.TSM_API, _G.TSMAPI_FOUR, _G.TradeSkillMasterDB = nil, nil, nil

eq(Tsm.Available(), false, "no TSM, not available")
eq(Tsm.Value("dbmarket", 1), nil); eq(Tsm.Valid("dbmarket"), false); eq(Tsm.Texts(), nil)

local asked = {}
_G.TSM_API = {
    GetCustomPriceValue = function(source, item)
        asked[#asked + 1] = source .. " " .. item
        if source == "boom" then error("bad source") end
        if source == "text" then return "12" end
        return 1234
    end,
    IsCustomPriceValid = function(source) return source ~= "nope", "why" end,
}
eq(Tsm.Available(), true)
eq(Tsm.Value("dbmarket", 2589), 1234); eq(asked[1], "dbmarket i:2589", "the item goes in as an item string")
eq(Tsm.Value("boom", 1), nil, "an erroring source gives nil")
eq(Tsm.Value("text", 1), nil, "only a plain number counts")
eq(Tsm.Valid("dbmarket"), true); eq(Tsm.Valid("nope"), false)

_G.TSM_API = { IsCustomPriceValid = function() return true end }
eq(Tsm.Available(), false, "an API without GetCustomPriceValue is not available")
eq(Tsm.Value("dbmarket", 1), nil)

_G.TSM_API = nil
_G.TSMAPI_FOUR = { GetCustomPriceValue = function() return 7 end }
eq(Tsm.Available(), true, "the old global name counts"); eq(Tsm.Value("x", 1), 7)

_G.TradeSkillMasterDB = { ["g@ @userData@customPriceSources"] = { mine = "dbmarket" } }
eq(Tsm.Texts().mine, "dbmarket")
_G.TradeSkillMasterDB = { ["g@ @userData@customPriceSources"] = "broken" }
eq(Tsm.Texts(), nil)
eq(Tsm.MatCost(), nil, "no default material cost saved")
_G.TradeSkillMasterDB = { ["g@ @craftingOptions@defaultMatCostMethod"] = "min(vendorbuy, max(dbminbuyout, dbmarket))" }
eq(Tsm.MatCost(), "min(vendorbuy, max(dbminbuyout, dbmarket))")
_G.TradeSkillMasterDB = { ["g@ @craftingOptions@defaultMatCostMethod"] = "" }
eq(Tsm.MatCost(), nil, "an empty text is none")
_G.TradeSkillMasterDB = { ["g@ @craftingOptions@defaultMatCostMethod"] = 5 }
eq(Tsm.MatCost(), nil)
_G.TradeSkillMasterDB = nil
eq(Tsm.MatCost(), nil)

_G.TSM_API, _G.TSMAPI_FOUR, _G.TradeSkillMasterDB = saved.TSM_API, saved.TSMAPI_FOUR, saved.TradeSkillMasterDB

addon("Core/Tsm.lua")
Tsm = ns.Tsm
eq(select("#", Tsm.DataTimes()), 2); eq(Tsm.DataTimes(), nil, "nothing heard: no data time")
local restoreRealm = { GetRealmName = _G.GetRealmName, UnitFactionGroup = _G.UnitFactionGroup }
_G.GetRealmName, _G.UnitFactionGroup = function() return "Normal" end, function() return "Alliance" end
Tsm.Heard("AUCTIONDB_NON_COMMODITY_DATA", "Normal-Alliance", "return {downloadTime=1797739352,fields={}}")
Tsm.Heard("AUCTIONDB_NON_COMMODITY_HISTORICAL", "Normal-Alliance", "return {downloadTime=1797799999,fields={}}")
Tsm.Heard("AUCTIONDB_NON_COMMODITY_SCAN_STAT", "Other-Horde", "return {downloadTime=1797800000,fields={}}")
Tsm.Heard("AUCTIONDB_REGION_SALE", "Forever-EU", "return {downloadTime=1797727963,fields={}}")
Tsm.Heard("AUCTIONDB_REGION_STAT", "Forever-EU", "return {downloadTime=1797726652,fields={}}")
Tsm.Heard("APP_INFO", "Global", "return {version=\"1\",lastSync=1797800001}")
Tsm.Heard("AUCTIONDB_REGION_STAT", "Forever-EU", "return {fields={}}"); Tsm.Heard(nil, "x", "y"); Tsm.Heard("AUCTIONDB_REGION_STAT", "x", 5)
local realm, region = Tsm.DataTimes()
eq(realm, 1797739352, "the own realm's newest price data; history and other realms do not count")
eq(region, 1797727963, "the newest regional sales data")
_G.UnitFactionGroup = function() return "Horde" end
eq(Tsm.DataTimes(), 1797800000, "another realm's data when none matches the own realm")
_G.GetRealmName, _G.UnitFactionGroup = restoreRealm.GetRealmName, restoreRealm.UnitFactionGroup

local hooked
local savedHook = { load = _G.TSM_APPHELPER_LOAD_DATA, hook = _G.hooksecurefunc }
_G.TSM_APPHELPER_LOAD_DATA = function() end
_G.hooksecurefunc = function(name, fn) hooked = { name = name, fn = fn } end
addon("Core/Tsm.lua")
eq(hooked and hooked.name, "TSM_APPHELPER_LOAD_DATA", "KLH listens to the data AppHelper hands TSM")
hooked.fn("AUCTIONDB_REGION_SALE", "Forever-EU", "return {downloadTime=1797727963,fields={}}")
eq(select(2, ns.Tsm.DataTimes()), 1797727963)
hooked.fn(); ok(true, "a broken call does not raise")
_G.TSM_APPHELPER_LOAD_DATA, _G.hooksecurefunc = savedHook.load, savedHook.hook
