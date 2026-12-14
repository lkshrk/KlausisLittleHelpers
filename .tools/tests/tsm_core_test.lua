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

_G.TSM_API, _G.TSMAPI_FOUR, _G.TradeSkillMasterDB = saved.TSM_API, saved.TSMAPI_FOUR, saved.TradeSkillMasterDB
