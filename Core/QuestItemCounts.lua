local _, ns = ...

local Q = {}
ns.QuestItemCounts = Q

local P = ns.Plain
local listeners, frame = {}, nil

local function Valid(value)
    value = P.Number(value)
    if value and value >= 1 then return value end
end
Q.Valid = Valid

function Q.Store()
    local global = ns.GetDB().global
    if type(global.RepTracker) ~= "table" then global.RepTracker = {} end
    if type(global.RepTracker.counts) ~= "table" then global.RepTracker.counts = {} end
    return global.RepTracker.counts
end

local function RawExtra(entry)
    return type(entry) == "table" and type(entry.extra) == "table" and entry.extra or nil
end

function Q.Pick(learnedFor, entry, itemID)
    if type(itemID) ~= "number" then return nil end
    local extra = RawExtra(entry)
    return Valid(type(learnedFor) == "table" and learnedFor[itemID]) or Valid(type(entry) == "table" and entry[itemID])
        or Valid(extra and extra[itemID])
end

function Q.ExtraOf(entry)
    local raw, out = RawExtra(entry), {}
    if not raw then return out end
    for itemID, count in pairs(raw) do
        count = Valid(count)
        if type(itemID) == "number" and count then out[#out + 1] = { id = itemID, count = count } end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

function Q.Extra(questID)
    questID = P.Number(questID)
    local data = ns.Data and ns.Data.RepTurnInCounts
    return Q.ExtraOf(questID and data and data[questID])
end

function Q.Objectives(questID)
    local api = _G.C_QuestLog
    questID = P.Number(questID)
    if not (questID and api and api.GetLogIndexForQuestID and api.GetQuestObjectives) then return {} end
    local index = P.Number(api.GetLogIndexForQuestID(questID))
    if not (index and index > 0) then return {} end
    local list = P.Value(api.GetQuestObjectives(questID))
    local items = {}
    for _, o in ipairs(type(list) == "table" and list or {}) do
        if type(o) == "table" and P.Text(o.type) == "item" then items[#items + 1] = o end
    end
    return items
end

local function NameOf(text)
    return text and (text:match("^(.-)%s*:%s*%d+%s*/%s*%d+%s*$") or text)
end

local function FromLog(items, itemName, requested)
    itemName = P.Text(itemName)
    if itemName then
        for _, o in ipairs(items) do
            if NameOf(P.Text(o.text)) == itemName then return Valid(o.numRequired) end
        end
    end
    if #items == 1 and requested == 1 then return Valid(items[1].numRequired) end
end

function Q.Need(questID, itemID, itemName, requested, objectives)
    questID, itemID = P.Number(questID), P.Number(itemID)
    if not (questID and itemID) then return nil end
    local fromLog = FromLog(objectives or Q.Objectives(questID), itemName, requested)
    if fromLog then return fromLog end
    local data = ns.Data and ns.Data.RepTurnInCounts
    return Q.Pick(Q.Store()[questID], data and data[questID], itemID)
end

function Q.Learn(questID, itemID, count)
    questID, itemID, count = P.Number(questID), P.Number(itemID), Valid(count)
    if not (questID and itemID and count) then return false end
    local store = Q.Store()
    store[questID] = store[questID] or {}
    if store[questID][itemID] == count then return false end
    store[questID][itemID] = count
    return true
end

function Q.ReadProgress()
    local questID = P.Number(_G.GetQuestID and _G.GetQuestID())
    if not questID then return nil end
    local items, changed = {}, false
    for i = 1, P.Number(_G.GetNumQuestItems and _G.GetNumQuestItems()) or 0 do
        local _, _, count, _, _, itemID = _G.GetQuestItemInfo("required", i)
        count, itemID = Valid(count), P.Number(itemID)
        if count and itemID then
            items[#items + 1] = { itemID, count }
            if Q.Learn(questID, itemID, count) then changed = true end
        end
    end
    return questID, items, changed
end

local function OnProgress()
    local questID, items, changed = Q.ReadProgress()
    if not questID then return end
    for _, fn in ipairs(listeners) do fn(questID, items, changed) end
end

function Q.OnProgress(fn)
    listeners[#listeners + 1] = fn
    if frame then return end
    frame = _G.CreateFrame("Frame")
    frame:RegisterEvent("QUEST_PROGRESS")
    frame:SetScript("OnEvent", OnProgress)
end
