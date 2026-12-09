local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local P = ns.Plain

local function Info(id)
    local api = _G.C_CurrencyInfo
    local info = api and api.GetCurrencyInfo and P.Value(api.GetCurrencyInfo(id))
    if type(info) ~= "table" then return {} end
    local held, max = P.Number(info.quantity), P.Number(info.maxQuantity)
    return { held = held, max = max and max > 0 and max or nil, discovered = P.Flag(info.discovered) or (held or 0) > 0 }
end

local function Rewards(entry)
    local groups, costs = {}, {}
    for i, group in ipairs(entry.rewards or {}) do
        local ids = {}
        for k, item in ipairs(group.items) do
            ids[k] = item[1]
            costs[item[1]] = { { kind = "currency", id = entry.currency, amount = item[2] } }
        end
        groups[i] = { reaction = i, standing = group.name, items = ids }
    end
    return groups, costs
end

function R.CurrencyModel(entry)
    local info = Info(entry.currency)
    local groups, costs = Rewards(entry)
    return {
        faction = entry, currency = { id = entry.currency, held = info.held, max = info.max, groups = groups, costs = costs },
        recs = {}, extra = {}, entries = {}, memberOf = {}, groups = { zones = {}, repeatable = {}, later = {} },
        total = 0, done = 0, available = 0, repeatableNow = 0, open = 0, inProgress = 0, repNow = 0,
        allDone = false, exalted = false, discovered = info.discovered == true,
    }
end

function R.AddCurrencies(model, list)
    for _, entry in ipairs(ns.Data.RepCurrencies or {}) do
        local fm = R.CurrencyModel(entry)
        list[#list + 1] = fm
        model.byId[entry.id] = fm
    end
end
