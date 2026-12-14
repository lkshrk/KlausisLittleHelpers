local _, ns = ...

local Pr = ns.Prices

local CALLER = "KlausisLittleHelpers"
local SECONDS_PER_DAY = 86400
local NO_API = "Auctionator's API changed; update Auctionator or Klausi's Little Helpers."

local function Addon()
    local A = _G.Auctionator
    return type(A) == "table" and A or nil
end

local function Api()
    local A = Addon()
    return A and type(A.API) == "table" and A.API.v1 or nil
end

local function Finite(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local provider = {
    key = "auctionator", label = "Auctionator", order = 1,
    empty = "Scan the AH with Auctionator first.",
    usualFrom = "your Auctionator history",
}

function provider.available()
    local api = Api()
    if type(api) == "table" and api.GetAuctionPriceByItemID then return true end
    if _G.Auctionator ~= nil then return false, NO_API, false end
    return false, "Install Auctionator.", true
end

function provider.price(itemID)
    local api = Api()
    local price = type(api) == "table" and api.GetAuctionPriceByItemID and Pr.Positive(api.GetAuctionPriceByItemID(CALLER, itemID))
    if not price then return nil end
    return price, api.GetAuctionAgeByItemID and api.GetAuctionAgeByItemID(CALLER, itemID) or nil
end

function provider.today(now)
    local A = Addon()
    local constants = A and type(A.Constants) == "table" and A.Constants
    local day0 = constants and tonumber(constants.SCAN_DAY_0) or time({ year = 2020, month = 1, day = 1, hour = 0 })
    return math.floor(((now or time()) - day0) / SECONDS_PER_DAY)
end

local function Rows(itemID)
    local A = Addon()
    local db = A and A.Database
    if type(db) ~= "table" or type(db.GetPriceHistory) ~= "function" then return nil end
    local good, rows = pcall(db.GetPriceHistory, db, tostring(itemID))
    return good and type(rows) == "table" and rows or nil
end

--- Daily lows by item, `{ [itemID] = { [day] = low } }`, from Auctionator's saved history (internal, guarded).
function provider.history(itemIDs)
    local out = {}
    for _, id in ipairs(itemIDs) do
        local days = {}
        for _, row in ipairs(Rows(id) or {}) do
            local day = type(row) == "table" and tonumber(row.rawDay)
            local low = day and tonumber(row.minSeen)
            if Finite(day) and Pr.Positive(low) and Finite(low) then days[day] = low end
        end
        if next(days) then out[id] = days end
    end
    return out
end

--- How many of an item the last scan saw, or nil.
function provider.listed(itemID)
    local rows = Rows(itemID)
    local latest = rows and rows[1]
    return type(latest) == "table" and type(latest.available) == "number" and latest.available or nil
end

--- The median daily low of the last 14 days; the planner's own check weighs the history itself.
function provider.usual(itemID)
    local days = provider.history({ itemID })[itemID]
    if not days then return nil end
    local first, lows = provider.today() - 14, {}
    for day, low in pairs(days) do
        if day >= first then lows[#lows + 1] = low end
    end
    table.sort(lows)
    local n = #lows
    if n == 0 then return nil end
    return n % 2 == 1 and lows[(n + 1) / 2] or (lows[n / 2] + lows[n / 2 + 1]) / 2
end

function provider.busy()
    local good, ref = pcall(function() return _G.Auctionator.State.IncrementalScanFrameRef end)
    return good and type(ref) == "table" and ref.doingFullScan == true
end

Pr.Register(provider)
