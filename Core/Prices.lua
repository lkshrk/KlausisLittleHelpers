local _, ns = ...

local Pr = {}
ns.Prices = Pr

local KEY = "Prices"

Pr.DEFAULT_PRICE, Pr.DEFAULT_USUAL = "dbminbuyout", "dbmarket"
Pr.NONE = "Needs Auctionator or TradeSkillMaster."

local providers, owners, ownerOrder = {}, {}, {}
local lastProvider, seeded = nil, false

function Pr.Register(spec)
    assert(spec and spec.key and spec.label, "Prices.Register needs key and label")
    for _, name in ipairs({ "available", "price", "usual", "busy" }) do
        assert(type(spec[name]) == "function", "Prices.Register needs " .. name)
    end
    providers[spec.key] = spec
end

function Pr.Get(key)
    return providers[key]
end

function Pr.Settings()
    return ns.GetSettings and ns.GetSettings(KEY) or {}
end

--- A TSM source setting, trimmed; blank or not a string gives the default.
function Pr.Source(field, default)
    local text = Pr.Settings()[field]
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    return text ~= "" and text or default
end

function Pr.Positive(n)
    return type(n) == "number" and n == n and n > 0 and n or nil
end

local function Sorted()
    local list = {}
    for _, spec in pairs(providers) do list[#list + 1] = spec end
    table.sort(list, function(a, b)
        local oa, ob = a.order or 99, b.order or 99
        if oa ~= ob then return oa < ob end
        return a.key < b.key
    end)
    return list
end

function Pr.Providers()
    local rows = {}
    for _, spec in ipairs(Sorted()) do
        local ok, reason, missing = spec.available()
        rows[#rows + 1] = { key = spec.key, label = spec.label, available = ok and true or false, reason = reason,
            missing = not ok and missing == true }
    end
    return rows
end

local function Setting()
    local key = Pr.Settings().provider
    return providers[key] and key or "auto"
end

function Pr.Provider()
    local chosen = providers[Setting()]
    if chosen and chosen.available() then return chosen end
    for _, spec in ipairs(Sorted()) do
        if spec.available() then return spec end
    end
    return nil
end

function Pr.Chosen()
    local key = Setting()
    if key == "auto" then return key, false end
    local spec = Pr.Provider()
    return key, not (spec and spec.key == key)
end

function Pr.Usable()
    if Pr.Provider() then return true end
    for _, spec in ipairs(Sorted()) do
        local _, reason, missing = spec.available()
        if reason and not missing then return false, reason end
    end
    return false, Pr.NONE
end

function Pr.Busy()
    local spec = Pr.Provider()
    return spec ~= nil and spec.busy() == true
end

--- Usual prices by item; an item without one keeps its current price. Nil when no item has one.
function Pr.UsualPrices(prices, provider)
    provider = provider or Pr.Provider()
    if not provider then return nil end
    local out, any = {}, false
    for itemID, price in pairs(prices) do
        local usual = provider.usual(itemID)
        if usual then any = true end
        out[itemID] = usual or price
    end
    return any and out or nil
end

function Pr.OnProviderChanged(owner, fn)
    if not owners[owner] then ownerOrder[#ownerOrder + 1] = owner end
    owners[owner] = fn
end

local function Notify(old, new)
    for _, owner in ipairs(ownerOrder) do
        local fn = owners[owner]
        if fn then
            local ok, err = pcall(fn, old, new)
            if not ok then geterrorhandler()(err) end
        end
    end
end

--- Re-resolves the provider and tells the owners when it changed (`force`: also when a price setting did). The first call is silent.
function Pr.ProviderChanged(force)
    local new = Pr.Provider()
    local old = lastProvider
    lastProvider = new
    if not seeded then
        seeded = true
        return
    end
    if force or old ~= new then Notify(old, new) end
end
