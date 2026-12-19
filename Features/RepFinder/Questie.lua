local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local INDEX_STEP = 500
local FIELDS = { "name", "preQuestSingle", "preQuestGroup", "reputationReward", "specialFlags", "objectives", "requiredMinRep",
    "requiredLevel", "questLevel", "objectivesText", "nextQuestInChain", "requiredMaxRep" }
local F_NAME, F_PRE_SINGLE, F_PRE_GROUP, F_REP, F_FLAGS, F_OBJECTIVES, F_MIN_REP = 1, 2, 3, 4, 5, 6, 7
local F_LEVEL, F_QUEST_LEVEL, F_OBJECTIVES_TEXT, F_NEXT = 8, 9, 10, 11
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
local API = {
    { "QuestieDB", "QuestPointers", "table" }, { "QuestieDB", "DoableStates", "table" }, { "QuestieDB", "QueryQuest" }, { "QuestieDB", "IsDoableVerbose" },
    { "QuestieDB", "GetQuest" }, { "QuestieDB", "GetNPC" }, { "ZoneDB", "GetUiMapIdByAreaId" },
    { "DistanceUtils", "GetNearestFinisherOrStarter" },
}

local QuestieDB, ZoneDB, DistanceUtils
local static = {}

function R.MissingApi(modules)
    for _, api in ipairs(API) do
        local module = modules[api[1]]
        if type(module) ~= "table" or type(module[api[2]]) ~= (api[3] or "function") then return api[1] .. "." .. api[2] end
    end
    local keys = modules.QuestieDB.questKeys
    if keys ~= nil and (type(keys) ~= "table" or keys.reputationReward == nil) then return "QuestieDB.questKeys.reputationReward" end
end

function R.BuildIndex(questIds, query, wanted, step, done)
    local idx, nextId = {}, 1
    local function run()
        local last = math.min(nextId + step - 1, #questIds)
        for n = nextId, last do
            local good, rewards = pcall(query, questIds[n])
            local id = questIds[n]
            for _, reward in ipairs(good and type(rewards) == "table" and rewards or {}) do
                local faction, amount = type(reward) == "table" and reward[1], type(reward) == "table" and reward[2]
                if faction and wanted[faction] and type(amount) == "number" and amount > 0 then
                    idx[faction] = idx[faction] or {}
                    idx[faction][#idx[faction] + 1] = id
                end
            end
        end
        nextId = last + 1
        if nextId > #questIds then done(idx) else C_Timer.After(0, run) end
    end
    C_Timer.After(0, run)
end

function R.Prereqs(single, group, completed, dropped, inSet)
    dropped, inSet = dropped or function() return false end, inSet or {}
    local out = {}
    for _, id in ipairs(group or {}) do
        if not completed(id) then out[#out + 1] = id end
    end
    if single and single[1] then
        for _, id in ipairs(single) do
            if completed(id) then return out end
        end
        local first, inside
        for _, id in ipairs(single) do
            if not dropped(id) then
                first = first or id
                if inSet[id] then inside = id; break end
            end
        end
        if not first then return nil end
        out[#out + 1] = inside or first
    end
    return out
end

function R.ApplyFix(data, fix)
    if not fix then return data end
    local out = {}
    for i = 1, #FIELDS do out[i] = data[i] end
    if fix.minRep then out[F_MIN_REP] = fix.minRep end
    if fix.rep then out[F_REP] = fix.rep end
    if fix.repeatable then out[F_FLAGS] = math.floor((tonumber(out[F_FLAGS]) or 0) / 2) * 2 + 1 end
    return out
end

function R.ShortError(err)
    if type(err) ~= "string" then return "unknown error" end
    return (err:gsub("^[^\n]-:%d+: ", "")):sub(1, 80)
end

function R.Connect(loader)
    if not (loader and loader.ImportModule) then return NO_LOADER end
    QuestieDB = loader:ImportModule("QuestieDB")
    ZoneDB = loader:ImportModule("ZoneDB")
    DistanceUtils = loader:ImportModule("DistanceUtils")
    R.modules = { QuestieDB = QuestieDB, QuestieProfessions = loader:ImportModule("QuestieProfessions") }
end

function R.Completed(id)
    return C_QuestLog.IsQuestFlaggedCompleted(id) == true
end

local function ItemName(id)
    return C_Item.GetItemNameByID(id) or ("Item " .. id)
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
            local quest = inQuestie and QuestieDB.GetQuest(id)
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

function R.State(id)
    local fix = ns.Data.RepQuestFixes[id]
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

function R.Gone(kind)
    return kind == "dropped" or kind == "excluded"
end

local function Dropped(id)
    return R.Gone(R.State(id))
end

function R.Standing(factionId)
    local data = C_Reputation.GetFactionDataByID(factionId)
    if data and data.currentStanding then return data.currentStanding end
    local faction = ns.RepFinderLogic.FactionById(factionId)
    return faction and faction.start or 0
end

local function Item(id)
    return { id = id, name = ItemName(id), have = C_Item.GetItemCount(id) or 0 }
end

local function Objective(lines)
    if type(lines) ~= "table" or not lines[1] then return nil end
    return table.concat(lines, " ")
end

local function NextId(data)
    local nextId = data[F_NEXT]
    return type(nextId) == "number" and nextId ~= 0 and nextId or nil
end

local function SumRep(rewards, factionId)
    local rep, losses = 0, nil
    for _, reward in ipairs(rewards or {}) do
        if reward[1] == factionId then
            rep = rep + reward[2]
        elseif type(reward[2]) == "number" and reward[2] < 0 then
            losses = losses or {}
            losses[#losses + 1] = { id = reward[1], amount = -reward[2] }
        end
    end
    return rep, losses
end

local function StepRepFor(id, faction, factionId)
    if faction and not ns.RepFinderLogic.IsLive(faction, id) then return nil end
    local entry = R.Static(id)
    if not entry or (not entry.inQuestie and entry.data[F_REP] == nil) then return nil end
    return SumRep(entry.data[F_REP], factionId)
end

function R.StepRep(id, factionId)
    return StepRepFor(id, ns.RepFinderLogic.FactionById(factionId), factionId)
end

function R.Record(id, factionId, inSet, kind, text)
    local done = R.Completed(id)
    local entry = R.Static(id)
    if not entry then return nil end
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
        q.startItem.icon = C_Item.GetItemIconByID(entry.startItem)
    end
    if kind == "log" or kind == "progress" then
        q.finisher = R.Finisher(id, entry)
        q.complete = C_QuestLog.IsComplete ~= nil and C_QuestLog.IsComplete(id) == true
    end
    if kind == "blocked" then q.blockedText, q.profession = text, R.QuestProfession(id) end
    local objectives = data[F_OBJECTIVES]
    for _, item in ipairs(type(objectives) == "table" and objectives[3] or {}) do
        local itemId = item[1]
        if itemId then
            local it = Item(itemId)
            it.icon = C_Item.GetItemIconByID(itemId)
            q.items[#q.items + 1] = it
        end
    end
    local listed = {}
    for _, it in ipairs(q.items) do listed[it.id] = true end
    for _, extra in ipairs(ns.QuestItemCounts and ns.QuestItemCounts.Extra(id) or {}) do
        if not listed[extra.id] then
            local it = Item(extra.id)
            it.icon = C_Item.GetItemIconByID(extra.id)
            q.items[#q.items + 1] = it
        end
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

local function Prev(id, set)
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

local function Next(id)
    local entry = R.Static(id)
    return entry and NextId(entry.data)
end

function R.ChainContext(faction)
    local set = {}
    for _, id in ipairs(R.index and faction and R.index[faction.id] or {}) do set[id] = true end
    local factionId = faction and faction.id
    return { prev = function(id) return Prev(id, set) end, next = Next, name = R.QuestName, completed = R.Completed,
        rep = function(id) return StepRepFor(id, faction, factionId) end }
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
    local ids, wanted = {}, {}
    local fixes = ns.Data.RepQuestFixes
    for id in pairs(QuestieDB.QuestPointers) do ids[#ids + 1] = id end
    for id, fix in pairs(fixes) do
        if fix.quest and not QuestieDB.QuestPointers[id] then ids[#ids + 1] = id end
    end
    table.sort(ids)
    for _, faction in ipairs(ns.Data.RepFactions) do wanted[faction.id] = true end
    R.building, quietBuild = true, quiet == true
    if onDone then indexWaiters[#indexWaiters + 1] = onDone end
    R.BuildIndex(ids, function(id)
        if fixes[id] and fixes[id].rep then return fixes[id].rep end
        local data = QuestieDB.QueryQuest(id, { "reputationReward" })
        return data and data[1]
    end, wanted, INDEX_STEP, function(idx)
        R.building = false
        if next(idx) then
            R.index = idx
        else
            Notice(EMPTY_NOTICE, quietBuild)
        end
        local waiters = indexWaiters
        indexWaiters = {}
        for _, callback in ipairs(waiters) do local ok, err = pcall(callback); if not ok then geterrorhandler()(err) end end
    end)
end
