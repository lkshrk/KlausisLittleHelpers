local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local F_REP, F_FLAGS, F_OBJECTIVES, F_MIN_REP = 4, 5, 6, 7

local RepQuests = {}
ns.RepQuests = RepQuests

local function Bound(pair, factionID)
    if type(pair) == "table" and pair[1] == factionID and type(pair[2]) == "number" then return pair[2] end
end

local function Items(objectives)
    local items, seen = {}, {}
    for _, item in ipairs(type(objectives) == "table" and objectives[3] or {}) do
        if item[1] and not seen[item[1]] then
            seen[item[1]] = true
            items[#items + 1] = item[1]
        end
    end
    return items
end

function RepQuests.Ensure(onDone, quiet)
    if R.index then
        onDone()
        return true
    end
    R.StartIndex(onDone, quiet)
    return R.building == true
end

function RepQuests.HasIndex()
    return R.index ~= nil
end

function RepQuests.HandIn(questId)
    if not R.index then return nil end
    local entry = R.Static(questId)
    return entry and (R.Finisher(questId, entry) or entry.giver) or nil
end

function RepQuests.Repeatables(factionID)
    local out = {}
    local faction = ns.RepFinderLogic.FactionById(factionID)
    if not faction or faction.noQuests or not R.index then return out end
    local fixes = ns.Data.RepQuestFixes
    for _, id in ipairs(R.index[factionID] or {}) do
        ns.Async.Yield()
        local rep = R.StepRep(id, factionID)
        local entry = rep and rep > 0 and R.Static(id)
        local shared = entry and ns.RepFinderLogic.SharedFrom(factionID, entry.data[F_REP])
        if entry and not shared and (tonumber(entry.data[F_FLAGS]) or 0) % 2 == 1 and R.State(id) ~= "excluded" then
            local fix = fixes[id]
            out[#out + 1] = {
                id = id, rep = rep, items = Items(entry.data[F_OBJECTIVES]),
                minRep = Bound(entry.data[F_MIN_REP], factionID),
                maxRep = Bound(fix and fix.maxRep, factionID) or Bound(entry.data[R.F_MAX_REP], factionID),
            }
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end
