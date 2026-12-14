local _, ns = ...

ns.Tsm = {}
local Tsm = ns.Tsm

local SAVED_SOURCES = "g@ @userData@customPriceSources"

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return result end
end
Tsm.Call = Call

local function Api()
    local api = _G.TSM_API or _G.TSMAPI_FOUR
    return type(api) == "table" and api or nil
end

function Tsm.Available()
    local api = Api()
    return api ~= nil and type(api.GetCustomPriceValue) == "function"
end

function Tsm.Value(source, itemID)
    local api = Api()
    return api and ns.Plain.Number(Call(api.GetCustomPriceValue, source, "i:" .. itemID)) or nil
end

function Tsm.Valid(source)
    local api = Api()
    return api ~= nil and Call(api.IsCustomPriceValid, source) == true
end

function Tsm.AuctionVisible()
    local api = Api()
    return api ~= nil and Call(api.IsUIVisible, "AUCTION") == true
end

function Tsm.Texts()
    local db = _G.TradeSkillMasterDB
    local texts = type(db) == "table" and rawget(db, SAVED_SOURCES)
    return type(texts) == "table" and texts or nil
end
