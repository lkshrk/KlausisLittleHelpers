local _, ns = ...

local I = {}
ns.RepTrackerItems = I

local S, T, E = ns.RepTrackerState, ns.RepTrackerTurnIns, ns.RepTrackerEvents

local LOOT_SLOT_ITEM = 1
local RETRY_DELAYS = { 5, 10, 15 }
local POLL_SECONDS = 30

local turnIns, repeatables, bags, seenSources, reported = {}, {}, {}, {}, {}
local looting, bankOpen, allBuilt, retry, lastPoll

local function Secret(v)
    return _G.issecretvalue ~= nil and _G.issecretvalue(v)
end

local function Number(v)
    if not Secret(v) and type(v) == "number" then return v end
end

local function Text(v)
    if not Secret(v) and type(v) == "string" then return v end
end

function I.Learned()
    local global = ns.GetDB().global
    if type(global.RepTracker) ~= "table" then global.RepTracker = {} end
    if type(global.RepTracker.counts) ~= "table" then global.RepTracker.counts = {} end
    return global.RepTracker.counts
end

function I.TurnIns(id)
    return id and turnIns[id]
end

local function ItemIDs()
    local ids = {}
    for _, list in pairs(turnIns) do
        for itemID in pairs(T.ItemIDs(list)) do ids[itemID] = true end
    end
    for _, entry in pairs(ns.Data.RepTurnInCounts or {}) do
        for key in pairs(entry) do
            if type(key) == "number" then ids[key] = true end
        end
    end
    return ids
end

local function Count(itemID, bank)
    local get = _G.C_Item and _G.C_Item.GetItemCount
    return get and Number(get(itemID, bank)) or 0
end

function I.RefreshBags()
    bags = {}
    for itemID in pairs(ItemIDs()) do bags[itemID] = Count(itemID, false) end
end

local function TakeBank()
    local counts = {}
    for itemID in pairs(ItemIDs()) do counts[itemID] = math.max(0, Count(itemID, true) - Count(itemID, false)) end
    S.Bank(E.Store(), E.Runtime(), counts, _G.time())
end

function I.Held(itemID)
    local bank = E.Store().bank
    return (bags[itemID] or 0) + (bank and bank.counts and bank.counts[itemID] or 0)
end

local function Build(id)
    repeatables[id] = ns.RepQuests.Repeatables(id)
    turnIns[id] = T.Build(repeatables[id], ns.Data.RepTurnInCounts, I.Learned(), ns.Data.RepTurnInSkip)
end

local function Ready(id)
    if not allBuilt then
        for _, faction in ipairs(ns.Data.RepFactions or {}) do Build(faction.id) end
        allBuilt = ns.RepQuests.HasIndex()
    end
    if id and not turnIns[id] then Build(id) end
    I.RefreshBags()
    E.Redraw()
end

local function Retry(step)
    local delay = RETRY_DELAYS[step]
    if not delay then
        retry = nil
        return
    end
    _G.C_Timer.After(delay, function()
        local session = E.Store().session
        local id = session and session.faction
        if ns.RepQuests.Ensure(function() Ready(id) end, true) then
            retry = nil
        else
            Retry(step + 1)
        end
    end)
end

function I.Poll(now)
    if allBuilt or retry or not ns.RepQuests or (lastPoll and now - lastPoll < POLL_SECONDS) then return end
    lastPoll = now
    local session = E.Store().session
    local id = session and session.faction
    ns.RepQuests.Ensure(function() Ready(id) end, true)
end

function I.EnsureTurnIns(id)
    if not ns.RepQuests then return end
    if ns.RepQuests.Ensure(function() Ready(id) end, true) or retry then return end
    retry = true
    Retry(1)
end

local function RebuildTurnIns()
    for id in pairs(turnIns) do Build(id) end
    I.RefreshBags()
end

local function TurnInOf(questID)
    for factionID, list in pairs(turnIns) do
        for _, t in ipairs(list) do
            for _, id in ipairs(t.quests) do
                if id == questID then return t, factionID end
            end
        end
    end
end

function I.OnTurnedIn(questID)
    local id, now, rt = Number(questID), E.Now(), E.Runtime()
    local t, factionID = TurnInOf(id)
    if not t then
        S.QuestDone(rt, now)
        return
    end
    local data = E.FactionData(factionID)
    S.TurnedIn(E.Store(), rt, id, factionID, t.rep, data and data.currentStanding, now)
end

local function Known(questID)
    if (ns.Data.RepTurnInCounts or {})[questID] then return true end
    for _, list in pairs(repeatables) do
        for _, quest in ipairs(list) do
            if quest.id == questID then return true end
        end
    end
end

local function Report(questID, itemID, count)
    local entry = (ns.Data.RepTurnInCounts or {})[questID]
    local listed = entry and entry[itemID]
    local key = questID .. ":" .. itemID
    if type(listed) ~= "number" or listed == count or reported[key] then return end
    reported[key] = true
    ns.Print("Rep Tracker: quest " .. questID .. " asks for " .. count .. " of item " .. itemID
        .. "; the turn-in table says " .. listed .. ".")
end

function I.OnProgress()
    local questID = Number(_G.GetQuestID and _G.GetQuestID())
    if not questID or not Known(questID) then return end
    local learned = false
    for i = 1, Number(_G.GetNumQuestItems()) or 0 do
        local _, _, count, _, _, itemID = _G.GetQuestItemInfo("required", i)
        count, itemID = Number(count), Number(itemID)
        if count and itemID and count >= 1 then
            local counts = I.Learned()
            counts[questID] = counts[questID] or {}
            if counts[questID][itemID] ~= count then
                counts[questID][itemID] = count
                learned = true
            end
            Report(questID, itemID, count)
        end
    end
    if learned then
        RebuildTurnIns()
        E.Redraw()
    end
end

local function FactionOf(itemID)
    local session = E.Store().session
    local tracked = session and session.faction
    if tracked and turnIns[tracked] and T.ItemIDs(turnIns[tracked])[itemID] then return tracked end
    for id, list in pairs(turnIns) do
        if T.ItemIDs(list)[itemID] then return id end
    end
end

local function SlotIsFresh(i, fresh)
    if type(_G.GetLootSourceInfo) ~= "function" then return true end
    local info, any, isNew = { _G.GetLootSourceInfo(i) }, false, false
    for j = 1, #info, 2 do
        local guid = Text(info[j])
        if guid then
            any = true
            if guid:sub(1, 5) == "Item-" then
                isNew = true
            elseif not seenSources[guid] then
                fresh[guid], isNew = true, true
            end
        end
    end
    return isNew or not any
end

function I.OnLootReady()
    if looting then return end
    looting = true
    local store = E.Store()
    if not store.session or store.session.paused then return end
    local ids, fresh, now = ItemIDs(), {}, E.Now()
    for i = 1, Number(_G.GetNumLootItems()) or 0 do
        local link = Text(_G.GetLootSlotLink(i))
        local itemID = link and tonumber(link:match("item:(%d+)"))
        local isItem = not _G.GetLootSlotType or Number(_G.GetLootSlotType(i)) == LOOT_SLOT_ITEM
        if itemID and ids[itemID] and isItem and SlotIsFresh(i, fresh) then
            local _, _, qty = _G.GetLootSlotInfo(i)
            S.Loot(store, itemID, Number(qty) or 1, FactionOf, now)
        end
    end
    for guid in pairs(fresh) do seenSources[guid] = true end
    E.Redraw()
end

function I.OnLootClosed()
    looting = nil
end

function I.SessionStarted()
    seenSources, lastPoll = {}, nil
end

function I.OnBags()
    I.RefreshBags()
    if bankOpen then TakeBank() end
    E.Redraw()
end

function I.OnBankOpened()
    bankOpen = true
    TakeBank()
    E.Redraw()
end

function I.OnBankClosed()
    bankOpen = nil
end

function I.OnBankSlots()
    if not bankOpen then return end
    TakeBank()
    E.Redraw()
end
