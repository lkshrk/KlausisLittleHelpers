local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local INDEX_JOB = "KLH_RepFinderIndex"
local REP_FIELD = { "reputationReward" }
local FIELDS = { "name", "preQuestSingle", "preQuestGroup", "reputationReward", "specialFlags", "objectives", "requiredMinRep",
    "requiredLevel", "questLevel", "objectivesText", "nextQuestInChain", "requiredMaxRep", "startedBy" }
local F_NAME, F_PRE_SINGLE, F_PRE_GROUP, F_REP, F_FLAGS, F_OBJECTIVES, F_MIN_REP = 1, 2, 3, 4, 5, 6, 7
local F_LEVEL, F_QUEST_LEVEL, F_OBJECTIVES_TEXT, F_NEXT, F_STARTED_BY = 8, 9, 10, 11, 13
R.F_MAX_REP = 12
local DROPPED = {
    "COMPLETED", "BLACKLISTED", "EXCLUSIVE_COMPLETED", "DISABLING_QUEST_COMPLETED", "BREADCRUMB_FOLLOWUP",
    "EXCEED_REPUTATION", "LEVEL_TOO_HIGH", "NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED",
}
local EXCLUDED = { "WRONG_RACE", "WRONG_CLASS" }
local OPEN = { "AVAILABLE", "NO_PREQUESTSINGLE", "NO_PREQUESTGROUP" }
local IN_PROGRESS = { "QUEST_LOG", "PARENT_ACTIVE" }
local EMPTY_NOTICE = "Rep Finder: Questie has no reputation quests for these factions. Update Questie or KLH."
local NO_LOADER = "Rep Finder: can't read Questie. Update Questie or KLH."
local NOT_INSTALLED = "Rep Finder: install Questie to see which quests give reputation."
local API = {
    { "QuestieDB", "QuestPointers", "table" }, { "QuestieDB", "DoableStates", "table" }, { "QuestieDB", "QueryQuest" }, { "QuestieDB", "IsDoableVerbose" },
    { "QuestieDB", "GetQuest" }, { "QuestieDB", "GetNPC" }, { "ZoneDB", "GetUiMapIdByAreaId" },
    { "DistanceUtils", "GetNearestFinisherOrStarter" },
}

local QuestieDB, ZoneDB, DistanceUtils
local static = {}

local function Gates(entry, fix)
    if R.memo then R.TrackGates(entry and entry.data[F_MIN_REP], entry and entry.data[R.F_MAX_REP], fix and fix.maxRep) end
end

function R.MissingApi(modules)
    for _, api in ipairs(API) do
        local module = modules[api[1]]
        if type(module) ~= "table" or type(module[api[2]]) ~= (api[3] or "function") then return api[1] .. "." .. api[2] end
    end
    local keys = modules.QuestieDB.questKeys
    if keys ~= nil and (type(keys) ~= "table" or keys.reputationReward == nil) then return "QuestieDB.questKeys.reputationReward" end
end

local function Scan(questIds, query, wanted)
    local idx = {}
    for _, id in ipairs(type(questIds) == "function" and questIds() or questIds) do
        ns.Async.Yield()
        local good, rewards = pcall(query, id)
        if good and type(rewards) == "table" then
            for _, reward in ipairs(rewards) do
                local faction, amount = type(reward) == "table" and reward[1], type(reward) == "table" and reward[2]
                if faction and wanted[faction] and type(amount) == "number" and amount > 0 then
                    local list = idx[faction] or {}
                    idx[faction], list[#list + 1] = list, id
                end
            end
        end
    end
    return idx
end

function R.BuildIndex(questIds, query, wanted, done)
    C_Timer.After(0, function()
        ns.Async.Run(INDEX_JOB, function() return Scan(questIds, query, wanted) end, function(ok, idx) done(ok and idx or {}) end)
    end)
end

R.Prereqs = ns.RepFinderLogic.Prereqs

function R.ApplyFix(data, fix)
    if not fix then return data end
    local out = {}
    for i = 1, #FIELDS do out[i] = data[i] end
    if fix.minRep then out[F_MIN_REP] = fix.minRep end
    if fix.rep then out[F_REP] = fix.rep end
    if fix.repeatable then out[F_FLAGS] = math.floor((tonumber(out[F_FLAGS]) or 0) / 2) * 2 + 1 end
    return out
end

function R.Connect(loader)
    if not (loader and loader.ImportModule) then return ns.QuestieLoaded() and NO_LOADER or NOT_INSTALLED end
    QuestieDB = loader:ImportModule("QuestieDB")
    ZoneDB = loader:ImportModule("ZoneDB")
    DistanceUtils = loader:ImportModule("DistanceUtils")
    R.modules = { QuestieDB = QuestieDB, QuestieProfessions = loader:ImportModule("QuestieProfessions") }
end

function R.Completed(id) return C_QuestLog.IsQuestFlaggedCompleted(id) == true end

local itemNames, itemIcons = {}, {}
local function ItemName(id)
    itemNames[id] = itemNames[id] or C_Item.GetItemNameByID(id)
    return itemNames[id] or ("Item " .. id)
end
local function ItemIcon(id)
    itemIcons[id] = itemIcons[id] or C_Item.GetItemIconByID(id)
    return itemIcons[id]
end

local function NpcLookup(of, quest)
    return of(quest, function(id) return QuestieDB:GetNPC(id) end,
        DistanceUtils.GetNearestFinisherOrStarter, function(area) return ZoneDB:GetUiMapIdByAreaId(area) end)
end

function R.Finisher(id, entry)
    if not entry.inQuestie then return nil end
    if entry.finisher == nil then entry.finisher = NpcLookup(R.FinisherOf, QuestieDB.GetQuest(id)) or false end
    return entry.finisher or nil
end

function R.Static(id)
    local entry = static[id]
    if entry == nil then
        local fix = ns.Data.RepQuestFixes[id]
        local extra = fix and fix.quest
        local data = QuestieDB.QueryQuest(id, FIELDS)
        local inQuestie = data ~= nil
        entry = false
        if not data and extra then data = { extra.name } end
        if data then
            local by = data[F_STARTED_BY]
            local quest = type(by) == "table" and { Starts = { NPC = by[1], GameObject = by[2], Item = by[3] } } or inQuestie and QuestieDB.GetQuest(id)
            local starts = quest and quest.Starts
            if extra and extra.npc and not (starts and starts.NPC and starts.NPC[1]) then
                quest, starts = { Starts = { NPC = { extra.npc } } }, nil
            end
            entry = { data = R.ApplyFix(data, fix), giver = NpcLookup(R.GiverOf, quest), extra = extra, inQuestie = inQuestie }
            if starts and starts.Item and starts.Item[1] and not ((starts.NPC and starts.NPC[1]) or (starts.GameObject and starts.GameObject[1])) then
                entry.startItem = starts.Item[1]
            end
            if fix and fix.startItem and not (entry.giver or entry.startItem) then entry.startItem = fix.startItem end
            if entry.startItem then entry.dropFrom = NpcLookup(R.DropOf, fix and fix.dropFrom or R.ItemDrop(entry.startItem, QuestieDB)) end
        end
        static[id] = entry
    end
    return entry or nil
end

function R.QuestName(id)
    local entry = R.Static(id)
    return entry and entry.data[F_NAME]
end

local function StateIn(states, names, state)
    for _, name in ipairs(names) do
        if states[name] == state then return true end
    end
    return false
end

local function StateOf(id)
    local fix = ns.Data.RepQuestFixes[id]
    Gates(R.Static(id), fix)
    local race = fix and fix.notRaces and select(2, _G.UnitRace("player"))
    local inLog = fix and fix.maxRep and C_QuestLog.IsOnQuest(id)
    local gate = ns.RepFinderLogic.FixGate(fix, { race = race, standing = R.Standing, inLog = inLog })
    if gate then return gate end
    local entry = R.Static(id)
    if entry and entry.extra and not entry.inQuestie then
        if C_QuestLog.IsOnQuest(id) then return "log" end
        if UnitLevel("player") < (entry.extra.level or 1) then return "blocked", "Unavailable: Requires level " .. (entry.extra.level or 1) end
        return "open"
    end
    local states = QuestieDB.DoableStates
    local text, unavailable, state = QuestieDB.IsDoableVerbose(id, true, true)
    if type(state) ~= "number" then return unavailable == true and "dropped" or "open", text end
    if StateIn(states, DROPPED, state) then return "dropped", text end
    if state == states.WRONG_RACE then
        if fix and fix.side and (fix.side == "both" or fix.side == UnitFactionGroup("player")) then return R.AfterRace(id) end
    end
    if StateIn(states, EXCLUDED, state) then return "excluded", text end
    if state == states.QUEST_LOG then return "log", text end
    if StateIn(states, IN_PROGRESS, state) then return "progress", text end
    if StateIn(states, OPEN, state) then return "open", text end
    return "blocked", text
end

function R.State(id)
    local memo = R.memo
    local hit = memo and memo.state[id]
    if hit then return hit[1], hit[2] end
    local kind, text = StateOf(id)
    if memo then memo.state[id] = { kind, text } end
    return kind, text
end

function R.Gone(kind)
    return kind == "dropped" or kind == "excluded"
end

local function Dropped(id)
    return R.Gone(R.State(id))
end

function R.Standing(factionId)
    local memo = R.memo
    local hit = memo and memo.standing[factionId]
    if hit then return hit end
    local data = C_Reputation.GetFactionDataByID(factionId)
    local faction = not (data and data.currentStanding) and ns.RepFinderLogic.FactionById(factionId)
    local standing = data and data.currentStanding or faction and faction.start or 0
    if memo then memo.standing[factionId] = standing end
    return standing
end

local function Item(id)
    return { id = id, name = ItemName(id), have = ns.Bags.Count(id) }
end

local function AddItem(q, listed, id)
    if not id then return end
    local it = Item(id)
    it.icon = ItemIcon(id)
    q.items[#q.items + 1] = it
    listed[id] = true
end

local function Objective(lines)
    if type(lines) ~= "table" or not lines[1] then return nil end
    return table.concat(lines, " ")
end

local function NextId(data)
    local nextId = data[F_NEXT]
    return type(nextId) == "number" and nextId ~= 0 and nextId or nil
end

local function SumRep(rewards, factionId, base)
    local rep, losses = 0, nil
    for _, reward in ipairs(rewards or {}) do
        if reward[1] == factionId then
            rep = rep + (base and reward[2] or ns.Reputation.WithBonus(reward[2]))
        elseif type(reward[2]) == "number" and reward[2] < 0 then
            losses = losses or {}
            losses[#losses + 1] = { id = reward[1], amount = -reward[2] }
        end
    end
    return rep, losses
end

local function StepRepFor(id, faction, factionId, base)
    if faction and not ns.RepFinderLogic.IsLive(faction, id) then return nil end
    local entry = R.Static(id)
    if not entry or (not entry.inQuestie and entry.data[F_REP] == nil) then return nil end
    return SumRep(entry.data[F_REP], factionId, base)
end

R.StepRepFor = StepRepFor

function R.BaseRep(id, factionId)
    return StepRepFor(id, ns.RepFinderLogic.FactionById(factionId), factionId, true)
end

function R.Record(id, factionId, inSet, kind, text)
    local done = R.Completed(id)
    local entry = R.Static(id)
    if not entry then return nil end
    Gates(entry)
    local data = entry.data
    if done then kind = "done" elseif not kind then kind, text = R.State(id) end
    if not done and R.Gone(kind) then return nil end
    local prereqs = R.Prereqs(data[F_PRE_SINGLE], data[F_PRE_GROUP], R.Completed, Dropped, inSet)
    if not prereqs and not done then return nil end
    prereqs = prereqs or {}
    local rep, losses = SumRep(data[F_REP], factionId)
    if rep < 0 then
        losses = losses or {}
        table.insert(losses, 1, { id = factionId, amount = -rep })
        rep = 0
    end
    local flags = tonumber(data[F_FLAGS]) or 0
    local q = {
        id = id, name = data[F_NAME] or ("Quest " .. id), rep = rep, repeatable = flags % 2 == 1,
        prereqs = prereqs, items = {}, giver = entry.giver, state = kind, minRep = data[F_MIN_REP],
        level = data[F_LEVEL] or (not entry.inQuestie and entry.extra and entry.extra.level) or nil,
        questLevel = data[F_QUEST_LEVEL], objective = Objective(data[F_OBJECTIVES_TEXT]),
        nextInChain = NextId(data), losses = losses, sharedFrom = ns.RepFinderLogic.SharedFrom(factionId, data[F_REP]),
    }
    if entry.startItem then
        q.startItem, q.dropFrom = Item(entry.startItem), entry.dropFrom
        q.startItem.icon = ItemIcon(entry.startItem)
    end
    if kind == "log" or kind == "progress" then
        q.finisher = R.Finisher(id, entry)
        q.complete = C_QuestLog.IsComplete ~= nil and C_QuestLog.IsComplete(id) == true
    end
    if kind == "blocked" then q.blockedText, q.profession = text, R.QuestProfession(id) end
    local objectives, listed = data[F_OBJECTIVES], {}
    for _, item in ipairs(type(objectives) == "table" and objectives[3] or {}) do AddItem(q, listed, item[1]) end
    for _, extra in ipairs(ns.QuestItemCounts and ns.QuestItemCounts.Extra(id) or {}) do
        if not listed[extra.id] then AddItem(q, listed, extra.id) end
    end
    local inLog = q.items[1] and ns.QuestItemCounts.Objectives(id)
    for _, it in ipairs(q.items) do it.need = ns.QuestItemCounts.Need(id, it.id, it.name, #q.items, inLog) end
    return q
end

function R.FactionQuests(faction)
    local recs, total, done, completed = {}, 0, 0, {}
    if faction.noQuests then return recs, total, done, completed end
    local ids = R.index and R.index[faction.id] or {}
    local inSet = {}
    for _, id in ipairs(ids) do inSet[id] = true end
    for _, id in ipairs(ids) do
        ns.Async.Yield(true)
        if ns.RepFinderLogic.IsLive(faction, id) then
            if R.Completed(id) then
                local rec = R.Record(id, faction.id, inSet)
                completed[id] = rec
                if not (rec and rec.sharedFrom) then total, done = total + 1, done + 1 end
            else
                local kind, text = R.State(id)
                local rec = R.Record(id, faction.id, inSet, kind, text)
                if rec then
                    if not rec.sharedFrom then total = total + 1 end
                    recs[id] = rec
                end
            end
        end
    end
    return recs, total, done, completed
end

function R.PrevQuest(id, set)
    local entry = R.Static(id)
    if not entry then return nil end
    local single, group = entry.data[F_PRE_SINGLE], entry.data[F_PRE_GROUP]
    if type(single) == "table" and single[1] then
        for _, pre in ipairs(single) do
            if R.Completed(pre) or set[pre] then return pre end
        end
        return single[1]
    end
    return type(group) == "table" and group[1] or nil
end

function R.NextQuest(id)
    local entry = R.Static(id)
    return entry and NextId(entry.data)
end

local indexWaiters, quietBuild = {}, false

local function Notice(text, quiet)
    if quiet then return end
    R.notice = text
    ns.Print(text)
end

function R.StartIndex(onDone, quiet)
    if R.building then
        if onDone then indexWaiters[#indexWaiters + 1] = onDone end
        if not quiet then quietBuild = false end
        return
    end
    if not QuestieDB then return end
    local modules = { QuestieDB = QuestieDB, ZoneDB = ZoneDB, DistanceUtils = DistanceUtils }
    local missing = R.MissingApi(modules)
    if missing == "QuestieDB.QuestPointers" or (ns.QuestieLoaded() and not ns.QuestieReady()) then
        Notice("Rep Finder: Questie is still loading. Try again in a moment.", quiet)
        return
    elseif missing then
        Notice(("Rep Finder: this Questie version isn't supported (%s missing)."):format(missing), quiet)
        return
    end
    R.notice = nil
    local wanted = {}
    local fixes = ns.Data.RepQuestFixes
    local function Ids()
        local ids = {}
        for id in pairs(QuestieDB.QuestPointers) do ids[#ids + 1] = id end
        for id, fix in pairs(fixes) do
            if fix.quest and not QuestieDB.QuestPointers[id] then ids[#ids + 1] = id end
        end
        table.sort(ids)
        return ids
    end
    local single = type(QuestieDB.QueryQuestSingle) == "function" and QuestieDB.QueryQuestSingle
    for _, faction in ipairs(ns.Data.RepFactions) do wanted[faction.id] = true end
    R.building, quietBuild = true, quiet == true
    if onDone then indexWaiters[#indexWaiters + 1] = onDone end
    local key = R.IndexCache.Key(wanted, fixes)
    local function Finish(idx, fresh)
        R.building = false
        if next(idx) then
            R.index = idx
            if fresh then R.IndexCache.Save(key, idx) end
        else
            Notice(EMPTY_NOTICE, quietBuild)
        end
        local waiters = indexWaiters
        indexWaiters = {}
        for _, callback in ipairs(waiters) do local ok, err = pcall(callback); if not ok then geterrorhandler()(err) end end
    end
    local saved = R.IndexCache.Load(key, wanted)
    if saved then
        C_Timer.After(0, function() Finish(saved, false) end)
        return
    end
    R.BuildIndex(Ids, function(id)
        if fixes[id] and fixes[id].rep then return fixes[id].rep end
        if single then return single(id, REP_FIELD[1]) end
        local data = QuestieDB.QueryQuest(id, REP_FIELD)
        return data and data[1]
    end, wanted, function(idx) Finish(idx, true) end)
end
