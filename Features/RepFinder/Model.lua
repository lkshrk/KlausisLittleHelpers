local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local travel, retime = {}, true

local function GiverKey(giver)
    return giver.mapID .. ":" .. giver.x .. ":" .. giver.y
end

function R.Retime()
    retime = true
end

function R.TravelTime(giver)
    return giver and travel[GiverKey(giver)] or math.huge
end

function R.UpdateTravel(givers)
    local fresh = retime and {} or travel
    local byKey, keys = {}, {}
    for _, giver in pairs(givers) do
        local key = GiverKey(giver)
        if fresh[key] == nil and not byKey[key] then
            byKey[key] = giver
            keys[#keys + 1] = key
        end
    end
    if keys[1] then
        table.sort(keys)
        local points = {}
        for i, key in ipairs(keys) do
            local giver = byKey[key]
            points[i] = { mapID = giver.mapID, x = giver.x, y = giver.y }
        end
        local settings = ns.GetSettings("TurnInRoute")
        local ok, times = pcall(ns.RoutePlanner.TravelTimes, points, { hearth = settings.useHearth, teleports = settings.useTeleports })
        if ok and times == nil then return end
        if not ok then
            geterrorhandler()(times)
            times = nil
        end
        for i, key in ipairs(keys) do fresh[key] = times and tonumber(times[i]) or math.huge end
    end
    travel, retime = fresh, false
end

local function FactionName(id)
    local data = C_Reputation.GetFactionDataByID(id)
    if data and data.name then return data.name end
    local faction = ns.RepFinderLogic.FactionById(id)
    return faction and faction.name
end

local function Outside(id, set)
    if set[id] then return nil end
    local kind = R.State(id)
    local entry = R.Static(id)
    local state = "unavailable"
    if kind == "open" then state = "available" elseif kind == "log" or kind == "progress" then state = "progress" end
    return { state = state, giver = entry and entry.giver }
end

local function Decorate(rec, ctx, chainCtx)
    local L = ns.RepFinderLogic
    rec.requirements = L.Requirements(rec, ctx)
    rec.inProgress = rec.state == "log" or rec.state == "progress"
    rec.canStart = not rec.inProgress and (rec.giver ~= nil or rec.startItem ~= nil) and not L.HasUnmet(rec.requirements)
    rec.reason = not rec.inProgress and L.Reason(rec.requirements, rec) or nil
    rec.chain = L.Chain(rec.id, chainCtx)
    rec.hint = R.HintFor(rec.giver)
end

function R.Today()
    local api = _G.C_DateAndTime
    local now = api and api.GetCurrentCalendarTime and api.GetCurrentCalendarTime()
    if now and now.year then return { year = now.year, month = now.month, day = now.monthDay } end
    local d = _G.date and _G.date("*t")
    if d then return { year = d.year, month = d.month, day = d.day } end
end

local function FallbackModel(message)
    local L = ns.RepFinderLogic
    local model = { factions = {}, byId = {}, available = 0, questsUnavailable = message }
    for _, faction in ipairs(L.FactionsFor(UnitFactionGroup("player"))) do
        local standing = L.Standing(C_Reputation.GetFactionDataByID(faction.id), faction.start)
        local fm = { faction = faction, standing = standing, rewards = ns.Data.RepRewards and ns.Data.RepRewards[faction.id],
            recs = {}, groups = { zones = {}, repeatable = {}, later = {} }, total = 0, done = 0, available = 0, open = 0,
            questsUnavailable = message, exalted = standing.reaction == 8 }
        model.factions[#model.factions + 1] = fm
        model.byId[faction.id] = fm
    end
    return model
end
function R.BuildModel()
    if R.notice then return FallbackModel(R.notice) end
    if R.building or not R.index then return FallbackModel("Loading quests from Questie...") end
    local L = ns.RepFinderLogic
    local ctx = { level = UnitLevel("player"), standing = R.Standing, factionName = FactionName, questName = R.QuestName }
    local list, givers = {}, {}
    for _, faction in ipairs(L.FactionsFor(UnitFactionGroup("player"))) do
        local recs, total, done = R.FactionQuests(faction)
        local chainCtx = R.ChainContext(faction)
        local set = {}
        for _, id in ipairs(R.index[faction.id] or {}) do set[id] = true end
        ctx.outside = function(id) return Outside(id, set) end
        local array = {}
        for _, rec in pairs(recs) do
            Decorate(rec, ctx, chainCtx)
            array[#array + 1] = rec
            if rec.giver then givers[#givers + 1] = rec.giver end
        end
        list[#list + 1] = { faction = faction, recs = recs, array = array, total = total, done = done }
    end
    R.UpdateTravel(givers)
    local model = { loading = false, factions = {}, byId = {}, available = 0 }
    local fms, today = {}, R.Today()
    for _, f in ipairs(list) do
        for _, rec in ipairs(f.array) do rec.time = R.TravelTime(rec.giver) end
        local standing = L.Standing(C_Reputation.GetFactionDataByID(f.faction.id), f.faction.start)
        local groups = L.Group(f.array)
        local fm = {
            faction = f.faction, standing = standing, rewards = ns.Data.RepRewards and ns.Data.RepRewards[f.faction.id],
            recs = f.recs, groups = groups, total = f.total, done = f.done, available = groups.available, open = groups.open,
        }
        local nextGroup = L.NextCatalogReward(fm.rewards, standing.reaction)
        if nextGroup then
            local names = {}
            for i, id in ipairs(nextGroup.items) do names[i] = R.RewardItems.Get(id) end
            fm.next = { standing = nextGroup.standing, items = names }
        end
        fm.upcoming = L.Upcoming(f.faction, today)
        fm.allDone = fm.total > 0 and fm.open == 0
        fm.exalted = standing.reaction == L.STANDINGS[#L.STANDINGS][2]
        fms[#fms + 1] = fm
        model.byId[f.faction.id] = fm
        model.available = model.available + fm.available
    end
    model.factions = L.OrderFactions(fms)
    return model
end
