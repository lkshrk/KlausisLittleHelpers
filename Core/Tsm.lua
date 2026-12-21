local _, ns = ...

ns.Tsm = {}
local Tsm = ns.Tsm

local SAVED_SOURCES = "g@ @userData@customPriceSources"
local SAVED_MAT_COST = "g@ @craftingOptions@defaultMatCostMethod"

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

local function Saved(key)
    local db = _G.TradeSkillMasterDB
    return type(db) == "table" and rawget(db, key) or nil
end

function Tsm.Texts()
    local texts = Saved(SAVED_SOURCES)
    return type(texts) == "table" and texts or nil
end

function Tsm.MatCost()
    local text = Saved(SAVED_MAT_COST)
    return type(text) == "string" and text ~= "" and text or nil
end

local REALM_TAGS = { AUCTIONDB_NON_COMMODITY_DATA = true, AUCTIONDB_NON_COMMODITY_SCAN_STAT = true }
local REGION_TAGS = { AUCTIONDB_REGION_STAT = true, AUCTIONDB_REGION_HISTORICAL = true, AUCTIONDB_REGION_SALE = true }
local heard = {}

function Tsm.Heard(tag, where, data)
    if type(tag) ~= "string" or type(where) ~= "string" or type(data) ~= "string" then return end
    if not (REALM_TAGS[tag] or REGION_TAGS[tag]) then return end
    local at = tonumber(data:sub(1, 64):match("^return {downloadTime=(%d+)"))
    if at then heard[#heard + 1] = { realm = REALM_TAGS[tag] == true, where = where, at = at } end
end

local function OwnRealm()
    local realm = ns.Plain.Text(Call(_G.GetRealmName))
    local faction = ns.Plain.Text(Call(_G.UnitFactionGroup, "player"))
    return realm and faction and realm .. "-" .. faction or nil
end

function Tsm.DataTimes()
    local own, mine, any, region = OwnRealm(), nil, nil, nil
    for _, h in ipairs(heard) do
        if not h.realm then
            region = math.max(region or 0, h.at)
        elseif h.where == own then
            mine = math.max(mine or 0, h.at)
        else
            any = math.max(any or 0, h.at)
        end
    end
    return mine or any, region
end

-- AppHelper hands TSM its AuctionDB data with the download time at the start; TSM keeps that time private.
if type(_G.TSM_APPHELPER_LOAD_DATA) == "function" and type(_G.hooksecurefunc) == "function" then
    pcall(_G.hooksecurefunc, "TSM_APPHELPER_LOAD_DATA", function(...) pcall(Tsm.Heard, ...) end)
end
