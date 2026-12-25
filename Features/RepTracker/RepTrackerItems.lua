local _, ns = ...

local I = {}
ns.RepTrackerItems = I

local S, T, E = ns.RepTrackerState, ns.RepTrackerTurnIns, ns.RepTrackerEvents

local LOOT_SLOT_ITEM = 1
local RETRY_DELAYS = { 5, 10, 15 }
local POLL_SECONDS = 30

local turnIns, repeatables, bags, seenSources, reported = {}, {}, {}, {}, {}
local looting, bankOpen, allBuilt, retry, lastPoll
local itemSets, itemIDs, factionOfItem, questIndex

local Number, Text = ns.Plain.Number, ns.Plain.Text

function I.Learned()
    return ns.QuestItemCounts.Store()
end

function I.Built()
    return allBuilt == true
end

function I.TurnIns(id)
    return id and turnIns[id]
end

local function Invalidate()
    itemSets, itemIDs, factionOfItem, questIndex = {}, nil, nil, nil
end
Invalidate()

local function ItemSet(id)
    local set = itemSets[id]
    if not set and turnIns[id] then
        set = T.ItemIDs(turnIns[id])
        itemSets[id] = set
    end
    return set
end

local function ItemIDs()
    if itemIDs then return itemIDs end
    local ids, owners = {}, {}
    for id in pairs(turnIns) do
        for itemID in pairs(ItemSet(id)) do
            ids[itemID] = true
            owners[itemID] = owners[itemID] or id
        end
    end
    for _, entry in pairs(ns.Data.RepTurnInCounts or {}) do
        for key in pairs(entry) do
            if type(key) == "number" then ids[key] = true end
        end
        for _, extra in ipairs(ns.QuestItemCounts.ExtraOf(entry)) do ids[extra.id] = true end
    end
    itemIDs, factionOfItem = ids, owners
    return ids
end

function I.RefreshBags()
    bags = {}
    for itemID in pairs(ItemIDs()) do bags[itemID] = ns.Bags.Count(itemID) end
end

local function TakeBank()
    local counts = {}
    for itemID in pairs(ItemIDs()) do counts[itemID] = math.max(0, ns.Bags.Count(itemID, "bank") - ns.Bags.Count(itemID)) end
    S.Bank(E.Store(), E.Runtime(), counts, _G.time())
end

function I.Held(itemID)
    local bank = E.Store().bank
    return (bags[itemID] or 0) + (bank and bank.counts and bank.counts[itemID] or 0)
end

local function Assemble(id)
    turnIns[id] = T.Build(repeatables[id], ns.Data.RepTurnInCounts, I.Learned(), ns.Data.RepTurnInSkip)
    Invalidate()
end

local function Build(id)
    repeatables[id] = ns.RepQuests.Repeatables(id)
    Assemble(id)
end

local JOB = "KLH_RepTurnIns"
local wanted, queued, failedOn = {}, {}, nil

local function IndexRef() return ns.RepFinder and ns.RepFinder.index or false end

function I.Failed() return failedOn ~= nil and failedOn == IndexRef() end

local function Finish(id)
    if id and not turnIns[id] then Build(id) end
    I.RefreshBags()
    E.Redraw()
end

local function BuildAll()
    local side = _G.UnitFactionGroup and ns.Plain.Text(_G.UnitFactionGroup("player"))
    for _, faction in ipairs(ns.Data.RepFactions or {}) do
        ns.Async.Yield(true)
        if faction.side == nil or faction.side == side then Build(faction.id) end
    end
    return ns.RepQuests.HasIndex()
end

local function Ready(id)
    if allBuilt then return Finish(id) end
    if I.Failed() then return end
    local key = id or false
    if not queued[key] then queued[key], wanted[#wanted + 1] = true, key end
    if ns.Async.Running(JOB) then return end
    ns.Async.Run(JOB, BuildAll, function(ok, built)
        allBuilt = ok and built == true
        failedOn = nil
        if not ok then failedOn = IndexRef() end
        local ids = wanted
        wanted, queued = {}, {}
        if ok then
            for _, want in ipairs(ids) do Finish(want or nil) end
        end
        if ns.Hub then ns.Hub.Refresh() end
    end)
end

function I.BuildNow()
    if allBuilt then return true end
    if I.Failed() or not (ns.RepQuests and ns.RepQuests.HasIndex()) then return false end
    Ready(nil)
    return allBuilt == true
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
    for id in pairs(turnIns) do Assemble(id) end
    I.RefreshBags()
end

function I.OnBonus()
    if not next(turnIns) then return end
    RebuildTurnIns()
    E.Redraw()
    if ns.Hub then ns.Hub.Refresh() end
end

local function TurnInOf(questID)
    if not questIndex then
        questIndex = {}
        for factionID, list in pairs(turnIns) do
            for _, t in ipairs(list) do
                for _, id in ipairs(t.quests) do
                    questIndex[id] = questIndex[id] or { t, factionID }
                end
            end
        end
    end
    local entry = questIndex[questID]
    if entry then return entry[1], entry[2] end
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
    local listed = ns.QuestItemCounts.Pick(nil, entry, itemID)
    local key = questID .. ":" .. itemID
    if type(listed) ~= "number" or listed == count or reported[key] then return end
    reported[key] = true
    ns.Print("Rep Tracker: quest " .. questID .. " asks for " .. ns.Numbers.Format(count) .. " of item " .. itemID
        .. "; the turn-in table says " .. ns.Numbers.Format(listed) .. ".")
end

function I.OnProgress(questID, items, changed)
    if not Known(questID) then return end
    for _, item in ipairs(items) do Report(questID, item[1], item[2]) end
    if changed then
        RebuildTurnIns()
        E.Redraw()
    end
end

local function FactionOf(itemID)
    local session = E.Store().session
    local tracked = session and session.faction
    local set = tracked and ItemSet(tracked)
    if set and set[itemID] then return tracked end
    ItemIDs()
    return factionOfItem[itemID]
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
    seenSources, lastPoll, failedOn = {}, nil, nil
    I.RefreshBags()
end

function I.OnBags()
    if not E.Store().session then
        if bankOpen then TakeBank() end
        return
    end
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
