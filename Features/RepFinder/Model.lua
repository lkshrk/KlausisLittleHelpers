local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local travel, retime, asked = {}, true, 0
local RETIME_AFTER = 600
local timedAt

function R.Memo(on)
    R.memo = on and { state = {}, standing = {}, gates = {} } or nil
end

function R.TrackGates(...)
    local gates = R.memo and R.memo.gates
    for i = 1, select("#", ...) do
        local pair = select(i, ...)
        if gates and type(pair) == "table" and type(pair[1]) == "number" and type(pair[2]) == "number" then
            gates[pair[1]] = gates[pair[1]] or {}
            gates[pair[1]][pair[2]] = true
        end
    end
end

local function GiverKey(giver)
    return giver.mapID .. ":" .. giver.x .. ":" .. giver.y
end

function R.Retime()
    retime, asked = true, asked + 1
end

local function Where()
    local api = _G.C_Map
    local map = api and api.GetBestMapForUnit and ns.Plain.Number(api.GetBestMapForUnit("player"))
    return map, _G.GetTime and _G.GetTime() or 0
end

function R.RetimeIfMoved()
    local map, now = Where()
    if not timedAt or map ~= timedAt.map or now - timedAt.time > RETIME_AFTER then R.Retime() end
end

function R.TravelTime(giver)
    return giver and travel[GiverKey(giver)] or math.huge
end

function R.UpdateTravel(givers)
    local since, fresh, full = asked, {}, retime
    if not retime then
        for key, time in pairs(travel) do fresh[key] = time end
    end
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
        local ok, times = ns.Async.Try(ns.RoutePlanner.TravelTimes, points, { hearth = settings.useHearth, teleports = settings.useTeleports })
        if ok and times == nil then return end
        if not ok then
            geterrorhandler()(times)
            times = nil
        end
        for i, key in ipairs(keys) do fresh[key] = times and tonumber(times[i]) or math.huge end
    end
    travel = fresh
    if asked == since then retime = false end
    if full then
        local map, now = Where()
        timedAt = { map = map, time = now }
    end
end

function R.ChainContext(faction)
    local set = {}
    for _, id in ipairs(R.index and faction and R.index[faction.id] or {}) do set[id] = true end
    local factionId = faction and faction.id
    local prevs, nexts, names, reps = {}, {}, {}, {}
    local function Once(cache, fn)
        return function(id)
            if cache[id] == nil then cache[id] = fn(id) or false end
            return cache[id] or nil
        end
    end
    return { prev = Once(prevs, function(id) return R.PrevQuest(id, set) end), next = Once(nexts, R.NextQuest), name = Once(names, R.QuestName),
        completed = R.Completed, steps = {}, rep = function(id)
            if not reps[id] then reps[id] = { R.StepRepFor(id, faction, factionId) } end
            return reps[id][1], reps[id][2]
        end }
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
        ns.Async.Yield(true)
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

local function Snapshot(gates)
    local out = {}
    for factionId, at in pairs(gates or {}) do out[factionId] = { value = R.Standing(factionId), at = at } end
    return out
end

function R.StandingCrossed(model)
    for factionId, gate in pairs(model.gates or {}) do
        local now = R.Standing(factionId)
        for value in pairs(now ~= gate.value and gate.at or {}) do
            if (now >= value) ~= (gate.value >= value) then return true end
        end
    end
    for _, fm in ipairs(model.factions or {}) do
        local data = not fm.currency and C_Reputation.GetFactionDataByID(fm.faction.id)
        if data and fm.standing and data.reaction ~= nil and data.reaction ~= fm.standing.reaction then return true end
    end
    return false
end

function R.UpdateStandings(model)
    local L = ns.RepFinderLogic
    for _, fm in ipairs(model.factions or {}) do
        if not fm.currency then
            fm.standing = L.Standing(C_Reputation.GetFactionDataByID(fm.faction.id), fm.faction.start)
            fm.discovered = Discovered(fm.faction.id)
        end
    end
end

local function RaceFields(fm)
    local races = ns.Data.RepRewardRaces and ns.Data.RepRewardRaces[fm.faction.id]
    if not races then return end
    local race, raceName = ns.Reputation.PlayerRace()
    fm.raceFree = ns.Reputation.RaceFree(races, race)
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

function R.LoadingModel()
    return FallbackModel("Loading quests from Questie...", true)
end

local function AllShared(rec, lookup)
    local any
    for id in pairs(rec.entry and rec.entry.members or { [rec.id] = true }) do
        local member = lookup(id)
        if member and member.sharedFrom then any = true elseif member and not member.outside then return nil end
    end
    return any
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
    R.Memo(true)
    local names = {}
    local function FactionName(id)
        if names[id] == nil then names[id] = ns.Reputation.FactionName(id) or false end
        return names[id] or nil
    end
    local ctx = { level = UnitLevel("player"), standing = R.Standing, factionName = FactionName, questName = R.QuestName }
    local list, givers = {}, {}
    local Yield = ns.Async.Yield
    for _, faction in ipairs(L.FactionsFor(UnitFactionGroup("player"))) do
        Yield(true)
        local recs, total, done, completed = R.FactionQuests(faction)
        completed = completed or {}
        local chainCtx = R.ChainContext(faction)
        local set = {}
        for _, id in ipairs(R.index[faction.id] or {}) do set[id] = true end
        ctx.outside = function(id) return Outside(id, set) end
        local lacking = L.InheritProfessions(recs)
        local array = {}
        for _, rec in pairs(recs) do
            Yield(true)
            Decorate(rec, ctx, chainCtx)
            array[#array + 1] = rec
            if rec.giver then givers[#givers + 1] = rec.giver end
            givers[#givers + 1] = DropPoint(rec)
        end
        for _, rec in pairs(completed) do
            Yield(true)
            Decorate(rec, ctx, chainCtx)
        end
        local extra, completedExtra = Extras(faction, recs, set, ctx, chainCtx)
        local _, finishedExtra = Extras(faction, completed, set, ctx, chainCtx, true)
        for id, rec in pairs(finishedExtra) do completed[id] = rec end
        for id, rec in pairs(completedExtra) do completed[id] = rec end
        for _, x in pairs(extra) do
            if x.giver then givers[#givers + 1] = x.giver end
            givers[#givers + 1] = DropPoint(x)
        end
        local function lookup(id) return recs[id] or extra[id] end
        local entries, memberOf = L.FoldChains(array, lookup)
        local shared = 0
        for _, rec in ipairs(array) do
            if rec.sharedFrom then shared = shared + 1 end
        end
        for _, rec in ipairs(entries) do
            rec.shared = AllShared(rec, lookup)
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
    local fms, starts, today, seen = {}, {}, R.Today(), { available = {}, repeatableNow = {} }
    for _, f in ipairs(list) do
        Yield(true)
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
        if nextGroup then fm.next = { standing = nextGroup.standing, items = nextGroup.items } end
        fm.repNow = L.RepNow(fm)
        fm.discovered = Discovered(f.faction.id)
        fm.upcoming = L.Upcoming(f.faction, today)
        fm.allDone = fm.total > 0 and fm.open == 0
        fm.exalted = standing.reaction == L.STANDINGS[#L.STANDINGS][2]
        fms[#fms + 1] = fm
        model.byId[f.faction.id] = fm
        for id, rec in pairs(fm.recs or {}) do
            if rec.startItem and rec.canStart and not rec.inProgress then starts[#starts + 1] = { fm = fm, id = id } end
        end
        Distinct(model, "available", groups.availableIds, seen)
        Distinct(model, "repeatableNow", groups.repeatableIds, seen)
    end
    R.AddCurrencies(model, fms)
    model.factions = L.OrderFactions(fms)
    model.starts = starts
    model.gates = Snapshot(R.memo and R.memo.gates)
    R.Memo(false)
    return model
end
