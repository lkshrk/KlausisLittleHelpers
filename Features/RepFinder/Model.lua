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

local function Outside(id, set)
    if set[id] then return nil end
    local kind = R.State(id)
    local entry = R.Static(id)
    local state = "unavailable"
    if kind == "open" then state = "available" elseif kind == "log" or kind == "progress" then state = "progress" end
    return { state = state, giver = entry and entry.giver }
end

local function ChainSum(chain, completed)
    if #chain < 2 then return nil end
    local remaining, total, done, count, unknown = ns.RepFinderLogic.ChainRep(chain, completed)
    return { remaining = remaining, total = total, done = done, count = count, unknown = unknown }
end

local function Decorate(rec, ctx, chainCtx, chain)
    local L = ns.RepFinderLogic
    rec.requirements = L.Requirements(rec, ctx)
    rec.inProgress = rec.state == "log" or rec.state == "progress"
    rec.canStart = rec.state ~= "done" and not rec.inProgress and (rec.giver ~= nil or rec.startItem ~= nil) and not L.HasUnmet(rec.requirements)
    rec.reason = rec.state == "done" and "Completed" or not rec.inProgress and L.Reason(rec.requirements, rec) or nil
    rec.awaitsItem = rec.state ~= "done" and not rec.inProgress and rec.startItem ~= nil and L.OnlyItemUnmet(rec.requirements)
    rec.chain = chain or L.Chain(rec.id, chainCtx)
    rec.chainRep = ChainSum(rec.chain, chainCtx.completed)
    rec.hint = R.HintFor(rec.giver)
    if rec.dropFrom and rec.dropFrom.place then rec.dropFrom.title = rec.startItem and rec.startItem.name end
    for _, loss in ipairs(rec.losses or {}) do
        loss.name = ctx.factionName(loss.id) or ("Faction " .. loss.id)
    end
end

local function DropPoint(rec)
    local d = rec.awaitsItem and rec.dropFrom
    return d and d.mapID and d or nil
end

local function ParentChains(recs, set)
    local best, bestParent = {}, {}
    for parentId, rec in pairs(recs) do
        local chain = rec.chain or {}
        for _, step in ipairs(chain) do
            local id, held = step.id, best[step.id]
            if not set[id] and (not held or #chain > #held or (#chain == #held and parentId < bestParent[id])) then
                best[id], bestParent[id] = chain, parentId
            end
        end
    end
    return best
end

local function Extras(faction, recs, set, ctx, chainCtx, onlyCompleted)
    local L = ns.RepFinderLogic
    local extra, completed = {}, {}
    for id, chain in pairs(ParentChains(recs, set)) do
        local x = (not onlyCompleted or chainCtx.completed(id)) and L.IsLive(faction, id) and R.Record(id, faction.id, set)
        if x then
            x.outside = true
            Decorate(x, ctx, chainCtx, L.ChainAt(chain, id, chainCtx.completed))
            if x.state == "done" then completed[id] = x else extra[id] = x end
        end
    end
    return extra, completed
end

function R.Today()
    local api = _G.C_DateAndTime
    local now = api and api.GetCurrentCalendarTime and api.GetCurrentCalendarTime()
    if now and now.year then return { year = now.year, month = now.month, day = now.monthDay } end
    local d = _G.date and _G.date("*t")
    if d then return { year = d.year, month = d.month, day = d.day } end
end

local function Discovered(id)
    local api = _G.C_Reputation
    local data = api and api.GetFactionDataByID and api.GetFactionDataByID(id)
    return type(data) == "table" and type(data.name) == "string" and data.name ~= ""
end

function R.PlayerRace()
    if not _G.UnitRace then return nil end
    local name, file = _G.UnitRace("player")
    return ns.Plain.Text(file), ns.Plain.Text(name)
end

local function RaceFields(fm)
    local races = ns.Data.RepRewardRaces and ns.Data.RepRewardRaces[fm.faction.id]
    if not races then return end
    local race, raceName = R.PlayerRace()
    fm.raceFree = ns.RepFinderLogic.RaceFree(races, race)
    fm.raceName = fm.raceFree and raceName or nil
end

local function FallbackModel(message, indexing)
    local L = ns.RepFinderLogic
    local model = { factions = {}, byId = {}, available = 0, questsUnavailable = message, indexing = indexing }
    for _, faction in ipairs(L.FactionsFor(UnitFactionGroup("player"))) do
        local standing = L.Standing(C_Reputation.GetFactionDataByID(faction.id), faction.start)
        local fm = { faction = faction, standing = standing, rewards = ns.Data.RepRewards and ns.Data.RepRewards[faction.id],
            recs = {}, extra = {}, entries = {}, memberOf = {}, groups = { zones = {}, repeatable = {}, later = {}, professions = {} }, total = 0, done = 0, available = 0, repeatableNow = 0, open = 0,
            questsUnavailable = message, exalted = standing.reaction == 8, repNow = 0, discovered = Discovered(faction.id) }
        RaceFields(fm)
        model.factions[#model.factions + 1] = fm
        model.byId[faction.id] = fm
    end
    R.AddCurrencies(model, model.factions)
    return model
end

local function AllShared(rec, recs)
    for id in pairs(rec.entry and rec.entry.members or { [rec.id] = true }) do
        local member = recs[id]
        if member and not member.sharedFrom then return nil end
    end
    return rec.sharedFrom ~= nil or nil
end

local function Distinct(model, key, ids, seen)
    for _, id in ipairs(ids) do
        if not seen[key][id] then
            seen[key][id] = true
            model[key] = model[key] + 1
        end
    end
end

local function InProgress(array)
    local n = 0
    for _, rec in ipairs(array) do
        if rec.inProgress and not rec.sharedFrom then n = n + 1 end
    end
    return n
end

function R.BuildModel()
    if R.notice then return FallbackModel(R.notice) end
    if R.building or not R.index then return FallbackModel("Loading quests from Questie...", R.building and true or nil) end
    local L = ns.RepFinderLogic
    local ctx = { level = UnitLevel("player"), standing = R.Standing, factionName = ns.Reputation.FactionName, questName = R.QuestName }
    local list, givers = {}, {}
    for _, faction in ipairs(L.FactionsFor(UnitFactionGroup("player"))) do
        local recs, total, done, completed = R.FactionQuests(faction)
        completed = completed or {}
        local chainCtx = R.ChainContext(faction)
        local set = {}
        for _, id in ipairs(R.index[faction.id] or {}) do set[id] = true end
        ctx.outside = function(id) return Outside(id, set) end
        local lacking = L.InheritProfessions(recs)
        local array = {}
        for _, rec in pairs(recs) do
            Decorate(rec, ctx, chainCtx)
            array[#array + 1] = rec
            if rec.giver then givers[#givers + 1] = rec.giver end
            givers[#givers + 1] = DropPoint(rec)
        end
        for _, rec in pairs(completed) do Decorate(rec, ctx, chainCtx) end
        local extra, completedExtra = Extras(faction, recs, set, ctx, chainCtx)
        local _, finishedExtra = Extras(faction, completed, set, ctx, chainCtx, true)
        for id, rec in pairs(finishedExtra) do completed[id] = rec end
        for id, rec in pairs(completedExtra) do completed[id] = rec end
        for _, x in pairs(extra) do
            if x.giver then givers[#givers + 1] = x.giver end
            givers[#givers + 1] = DropPoint(x)
        end
        local entries, memberOf = L.FoldChains(array, function(id) return recs[id] or extra[id] end)
        local shared = 0
        for _, rec in ipairs(array) do
            if rec.sharedFrom then shared = shared + 1 end
        end
        for _, rec in ipairs(entries) do
            rec.shared = AllShared(rec, recs)
            if #rec.entry.chain >= 2 then rec.chainRep = ChainSum(rec.entry.chain, chainCtx.completed) end
            if rec.outside and rec.giver then givers[#givers + 1] = rec.giver end
        end
        local finished, candidates = {}, {}
        for id, rec in pairs(completed) do
            if set[id] and not memberOf[id] and not rec.sharedFrom then
                candidates[id] = rec
                finished[#finished + 1] = rec
            end
        end
        local completedRows, finishedMembers = L.FoldChains(finished, function(id) return candidates[id] end, true)
        for id, rep in pairs(finishedMembers) do
            if not memberOf[id] and completed[id] then memberOf[id] = rep end
        end
        for _, rec in ipairs(completedRows) do
            if #rec.entry.chain >= 2 then rec.chainRep = ChainSum(rec.entry.chain, chainCtx.completed) end
        end
        R.NameChains(completedRows)
        table.sort(completedRows, function(a, b) return a.name < b.name end)
        R.NameChains(entries)
        list[#list + 1] = { faction = faction, recs = recs, extra = extra, completed = completed, completedRows = completedRows, array = array, entries = entries, memberOf = memberOf, total = total - lacking, done = done, lacking = lacking, shared = shared }
    end
    R.UpdateTravel(givers)
    local model = { loading = false, factions = {}, byId = {}, available = 0, repeatableNow = 0 }
    local fms, today, seen = {}, R.Today(), { available = {}, repeatableNow = {} }
    for _, f in ipairs(list) do
        for _, rec in ipairs(f.array) do
            rec.time = R.TravelTime(rec.giver)
            rec.dropTime = DropPoint(rec) and R.TravelTime(rec.dropFrom) or nil
        end
        for _, x in pairs(f.extra) do
            x.time = R.TravelTime(x.giver)
            x.dropTime = DropPoint(x) and R.TravelTime(x.dropFrom) or nil
        end
        for _, rec in ipairs(f.entries) do rec.time = R.TravelTime(rec.giver) end
        local standing = L.Standing(C_Reputation.GetFactionDataByID(f.faction.id), f.faction.start)
        local groups = L.Group(f.entries)
        local fm = {
            faction = f.faction, standing = standing, rewards = ns.Data.RepRewards and ns.Data.RepRewards[f.faction.id],
            recs = f.recs, extra = f.extra, completed = f.completed, completedRows = f.completedRows, groups = groups, entries = f.entries, memberOf = f.memberOf,
            total = f.total, done = f.done, available = groups.available, repeatableNow = groups.repeatableNow, open = #f.array - f.lacking - f.shared, inProgress = InProgress(f.array),
        }
        RaceFields(fm)
        local nextGroup = L.NextCatalogReward(fm.rewards, standing.reaction, fm.raceFree)
        if nextGroup then
            local names = {}
            for i, id in ipairs(nextGroup.items) do names[i] = R.RewardItems.Get(id) end
            fm.next = { standing = nextGroup.standing, items = names }
        end
        fm.repNow = L.RepNow(fm)
        fm.discovered = Discovered(f.faction.id)
        fm.upcoming = L.Upcoming(f.faction, today)
        fm.allDone = fm.total > 0 and fm.open == 0
        fm.exalted = standing.reaction == L.STANDINGS[#L.STANDINGS][2]
        fms[#fms + 1] = fm
        model.byId[f.faction.id] = fm
        Distinct(model, "available", groups.availableIds, seen)
        Distinct(model, "repeatableNow", groups.repeatableIds, seen)
    end
    R.AddCurrencies(model, fms)
    model.factions = L.OrderFactions(fms)
    return model
end
