local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local Plain = ns.Plain
local C = {}
R.IndexCache = C

local function Hash(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 2 ^ 32 end
    return ("%08x"):format(h)
end

local function Sorted(set)
    local out = {}
    for k in pairs(set) do out[#out + 1] = k end
    table.sort(out)
    return out
end

local function Rewards(rep)
    local parts = {}
    for _, r in ipairs(type(rep) == "table" and rep or {}) do
        if type(r) == "table" then parts[#parts + 1] = tostring(r[1]) .. "=" .. tostring(r[2]) end
    end
    return table.concat(parts, ",")
end

function C.Digest(wanted, fixes)
    local parts = { table.concat(Sorted(wanted), ",") }
    local ids = {}
    for id, fix in pairs(fixes or {}) do
        if type(fix) == "table" and (fix.rep or fix.quest) then ids[id] = true end
    end
    for _, id in ipairs(Sorted(ids)) do
        local fix = fixes[id]
        parts[#parts + 1] = id .. ":" .. Rewards(fix.rep) .. (fix.quest and ":q" or "")
    end
    return Hash(table.concat(parts, ";"))
end

local function Meta(addon)
    local get = _G.C_AddOns and _G.C_AddOns.GetAddOnMetadata
    if not get then return "" end
    local good, value = pcall(get, addon, "Version")
    return good and Plain.Text(value) or ""
end

function C.Key(wanted, fixes)
    if not (_G.GetBuildInfo and ns.GetDB) then return nil end
    local _, build = _G.GetBuildInfo()
    return table.concat({ tostring(Plain.Value(build)), Meta("KlausisLittleHelpers"), Meta("Questie"), Meta("QuestieDB"),
        C.Digest(wanted, fixes) }, "|")
end

local function Store()
    local global = ns.GetDB().global
    if type(global.RepFinder) ~= "table" then global.RepFinder = {} end
    return global.RepFinder
end

function C.Load(key, wanted)
    if not key then return nil end
    local saved = Store().index
    if type(saved) ~= "table" or saved.key ~= key or type(saved.factions) ~= "table" then return nil end
    local idx = {}
    for faction, list in pairs(saved.factions) do
        if not wanted[faction] or type(list) ~= "table" then return nil end
        local ids = {}
        for i, id in ipairs(list) do
            if type(id) ~= "number" then return nil end
            ids[i] = id
        end
        idx[faction] = ids
    end
    return next(idx) and idx or nil
end

function C.Save(key, idx)
    if not key then return end
    Store().index = { key = key, factions = idx }
end
