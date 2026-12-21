local _, ns = ...

local L = {}
ns.ConjuredTradeLogic = L

local SLOTS = 6
local MAX_STACKS = 6
local UNITS = { "mouseover", "target" }

local function ItemsOf(rank)
    local set = rank.set
    if not set then
        set = {}
        for _, id in ipairs(rank.items) do set[id] = true end
        rank.set = set
    end
    return set
end

local function Has(rank, itemID)
    return ItemsOf(rank)[itemID] == true
end

local function Whole(v)
    if type(v) ~= "number" or v ~= v then return 0 end
    v = math.floor(v)
    if v < 0 then return 0 end
    if v > MAX_STACKS then return MAX_STACKS end
    return v
end

function L.Rank(kind, known)
    for i = #kind.ranks, 1, -1 do
        if known(kind.ranks[i].spell) then return kind.ranks[i] end
    end
    return nil
end

function L.Clamp(water, food)
    water, food = Whole(water), Whole(food)
    if water + food > MAX_STACKS then food = MAX_STACKS - water end
    return water, food
end

function L.Wants(class, settings, known)
    local data = ns.ConjuredTradeData
    if class == "WARLOCK" then
        local rank = L.Rank(data.WARLOCK.healthstone, known)
        if not rank then return nil, "spell" end
        return { { rank = rank, stacks = 1 } }
    end
    if class ~= "MAGE" then return nil, "class" end
    local water, food = L.Clamp(settings.water, settings.food)
    if water + food == 0 then return nil, "empty" end
    local waterRank = water > 0 and L.Rank(data.MAGE.water, known)
    local foodRank = food > 0 and L.Rank(data.MAGE.food, known)
    local wants, missing = {}, nil
    if waterRank then wants[#wants + 1] = { rank = waterRank, stacks = water } elseif water > 0 then missing = "water" end
    if foodRank then wants[#wants + 1] = { rank = foodRank, stacks = food } elseif food > 0 then missing = "food" end
    if #wants == 0 then return nil, "spell" end
    return wants, nil, missing
end

local function IsFull(e)
    return type(e.count) == "number" and type(e.max) == "number" and e.count == e.max
end

local function FullStacks(want, bag)
    local n = 0
    for _, e in ipairs(bag) do
        if IsFull(e) and Has(want.rank, e.itemID) then n = n + 1 end
    end
    return n
end

function L.Short(wants, bag)
    for _, want in ipairs(wants) do
        if FullStacks(want, bag) < want.stacks then return want.rank end
    end
    return nil
end

function L.Unit(probe)
    local far = false
    for _, unit in ipairs(UNITS) do
        local ok, reason = probe(unit)
        if ok then return unit, false end
        if reason == "range" then far = true end
    end
    return nil, far
end

function L.Placements(wants, bag, trade)
    local free = {}
    for i = 1, SLOTS do
        if trade[i] == nil then free[#free + 1] = i end
    end
    local used, out, complete = {}, {}, true
    for _, want in ipairs(wants) do
        local inTrade, locked = 0, 0
        for i = 1, SLOTS do
            if trade[i] ~= nil and Has(want.rank, trade[i]) then inTrade = inTrade + 1 end
        end
        for _, e in ipairs(bag) do
            if e.locked and IsFull(e) and Has(want.rank, e.itemID) then locked = locked + 1 end
        end
        if inTrade < want.stacks then complete = false end
        -- A stack just placed is locked before the trade slot reports it; counting it prevents a second copy.
        local need = want.stacks - math.max(inTrade, locked)
        for index, e in ipairs(bag) do
            if need <= 0 then break end
            if not used[index] and not e.locked and IsFull(e) and Has(want.rank, e.itemID) then
                if #out >= #free then return nil, false end
                used[index] = true
                out[#out + 1] = { bag = e.bag, slot = e.slot, tradeSlot = free[#out + 1] }
                need = need - 1
            end
        end
    end
    return out, complete
end

local function ItemSet(wants)
    local set = {}
    for _, want in ipairs(wants) do
        for id in pairs(ItemsOf(want.rank)) do set[id] = true end
    end
    return set
end

function L.Snapshot(G, settings)
    local s = {}
    s.wants, s.reason, s.missing = L.Wants(G.Class(), settings, G.Known)
    s.tradeOpen = G.TradeOpen()
    s.holding = G.CursorHolds()
    if not s.wants then return s end
    local bag = G.Bag(ItemSet(s.wants))
    s.short = L.Short(s.wants, bag)
    if s.tradeOpen then
        s.placements, s.complete = L.Placements(s.wants, bag, G.Trade())
    elseif not s.short then
        s.unit, s.far = L.Unit(G.Tradable)
    end
    return s
end

function L.Step(s)
    if not s.wants then return "none" end
    if s.short then return "conjure" end
    if s.tradeOpen then
        if s.holding then return "holding" end
        if s.placements == nil then return "nospace" end
        if #s.placements > 0 then return "fill" end
        if s.complete then return "accept" end
        return "wait"
    end
    if s.unit then return "trade" end
    if s.far then return "far" end
    return "pick"
end
